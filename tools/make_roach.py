"""Generates the swarm's roach: assets/roach/roach.gltf (+ .bin) and a placeholder texture atlas.

Run: python tools/make_roach.py [--texture]   (--texture also repaints assets/roach/roach_atlas.png, needs Pillow)
Facing +Z, up +Y, meters, feet on y=0, body about 0.21 m long.

Vertex data the shader (roach.gdshader) relies on:
  UV  : atlas lookup. Dorsal panel, ventral panel, and a plain swatch for legs and antennae. See ATLAS below.
  UV2 : x = how far a vertex swings (0 at the hip, 1 at the foot), y = leg group (0 or 0.5 for the tripod gait),
        or 2.x for antennae, which sway instead of stepping.
"""
import json, math, struct, sys, os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "roach")

# Atlas, as fractions of the image: dorsal panel (top-down, head up) at u 0 to 0.39, ventral panel (seen from
# below, head up) at u 0.39 to 0.78, and a plain swatch for legs and antennae at u 0.78 to 1.
PANEL_W = 100 / 256
SWATCH_UV = (0.89, 0.5)
HALF_W = 0.045  # a panel covers x in -HALF_W..HALF_W and z in -HALF_L..HALF_L
HALF_L = 0.11

# (z, half width, half height, center height)
RINGS = [
    (-0.108, 0.0, 0.0, 0.012),
    (-0.100, 0.014, 0.004, 0.012),
    (-0.085, 0.030, 0.009, 0.015),
    (-0.060, 0.041, 0.012, 0.017),
    (-0.020, 0.043, 0.013, 0.018),
    (0.015, 0.038, 0.014, 0.019),
    (0.035, 0.034, 0.016, 0.020),  # the pronotum, a raised shield behind the head
    (0.060, 0.030, 0.016, 0.020),
    (0.075, 0.022, 0.012, 0.018),
    (0.083, 0.013, 0.009, 0.015),
    (0.095, 0.015, 0.010, 0.014),  # head
    (0.108, 0.007, 0.006, 0.012),
    (0.113, 0.0, 0.0, 0.012),
]
SEGMENTS = 8  # around the body, so 4 per half

pos, nor, uv, uv2, idx = [], [], [], [], []


def add(p, n, t, t2):
    pos.append(p); nor.append(n); uv.append(t); uv2.append(t2)
    return len(pos) - 1


def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def norm(a):
    l = math.sqrt(a[0] ** 2 + a[1] ** 2 + a[2] ** 2) or 1.0
    return (a[0] / l, a[1] / l, a[2] / l)


def dorsal_uv(x, z):
    return ((0.5 + x / (2 * HALF_W)) * PANEL_W, (HALF_L - z) / (2 * HALF_L))


def ventral_uv(x, z):
    return (PANEL_W + (0.5 - x / (2 * HALF_W)) * PANEL_W, (HALF_L - z) / (2 * HALF_L))


def body():
    half = SEGMENTS // 2
    grid = {}  # (ring, k) -> vertex index, for both halves. k runs 0..SEGMENTS, k = 0 and half and SEGMENTS are the seams
    keys = {}
    for r, (z, hw, hh, yc) in enumerate(RINGS):
        for k in range(SEGMENTS + 1):
            a = math.tau * k / SEGMENTS
            s = math.sin(a)
            p = (hw * math.cos(a), yc + hh * s * (1.0 if s > 0 else 0.6), z)
            top = k <= half
            # the seams at k = half need a dorsal and a ventral copy, so k = half is made twice
            for part in ((0, 1) if k == half else (0,) if k < half else (1,)):
                dorsal = part == 0
                t = dorsal_uv(p[0], p[2]) if dorsal else ventral_uv(p[0], p[2])
                grid[(r, k, part)] = add(p, (0, 1, 0), t, (0.0, 0.0))
                keys[grid[(r, k, part)]] = (r, k % SEGMENTS)
            if k == 0:  # k = 0 is also the ventral end of the circle
                grid[(r, 0, 1)] = add(p, (0, 1, 0), ventral_uv(p[0], p[2]), (0.0, 0.0))
                keys[grid[(r, 0, 1)]] = (r, 0)
    # Quads between neighbouring rings. Dorsal: k 0..half-1, ventral: k half..SEGMENTS-1 (with k = SEGMENTS meaning 0).
    acc = {}
    tris = []
    for r in range(len(RINGS) - 1):
        for k in range(SEGMENTS):
            part = 0 if k < half else 1
            k2 = k + 1
            def v(rr, kk):
                if kk == SEGMENTS: return grid[(rr, 0, 1)]
                if kk == half and part == 0: return grid[(rr, kk, 0)]
                return grid[(rr, kk, part)]
            a, b, c, d = v(r, k), v(r, k2), v(r + 1, k2), v(r + 1, k)
            for t in ((a, b, c), (a, c, d)):
                n = cross(sub(pos[t[1]], pos[t[0]]), sub(pos[t[2]], pos[t[0]]))
                if n == (0, 0, 0) or math.sqrt(sum(q * q for q in n)) < 1e-12:
                    continue
                cen = tuple(sum(pos[i][j] for i in t) / 3 for j in range(3))
                ring_c = (0.0, RINGS[r][3], cen[2])
                if sum(n[j] * (cen[j] - ring_c[j]) for j in range(3)) < 0:
                    t = (t[0], t[2], t[1]); n = tuple(-q for q in n)
                tris.append((t, norm(n)))
    # Flat shading: every triangle gets its own vertices and its face normal, so the facets show.
    for t, n in tris:
        for i in t:
            idx.append(add(pos[i], n, uv[i], uv2[i]))


def ribbon(points, widths, weights, group):
    """A flat strip along points (x, y, z), lying mostly in the floor plane so it reads from above."""
    left, right = [], []
    for i, p in enumerate(points):
        d = sub(points[min(i + 1, len(points) - 1)], points[max(i - 1, 0)])
        w = norm(cross((0, 1, 0), d))
        if w == (0, 0, 0):
            w = (1, 0, 0)
        h = widths[i] / 2
        left.append(tuple(p[j] + w[j] * h for j in range(3)))
        right.append(tuple(p[j] - w[j] * h for j in range(3)))
    base = []
    for i in range(len(points)):
        for q in (left[i], right[i]):
            base.append(add(q, (0, 1, 0), SWATCH_UV, (weights[i], group)))
    for i in range(len(points) - 1):
        a, b, c, d = base[i * 2], base[i * 2 + 1], base[i * 2 + 2], base[i * 2 + 3]
        # facing up: counter-clockwise seen from above
        idx.extend((a, c, b) if cross(sub(pos[c], pos[a]), sub(pos[b], pos[a]))[1] > 0 else (a, b, c))
        if widths[i + 1] > 0:
            idx.extend((b, c, d) if cross(sub(pos[c], pos[b]), sub(pos[d], pos[b]))[1] > 0 else (b, d, c))


def legs():
    # (hip z, knee dz, knee out, foot dz, foot out), mirrored left and right
    pairs = [(0.050, 0.010, 0.048, 0.026, 0.064), (0.000, 0.002, 0.052, -0.009, 0.070), (-0.045, -0.014, 0.050, -0.042, 0.068)]
    for row, (hz, kdz, kout, fdz, fout) in enumerate(pairs):
        for side in (-1, 1):
            group = 0.0 if (row + (side > 0)) % 2 == 0 else 0.5  # tripod gait
            hip = (side * 0.030, 0.016, hz)
            knee = (side * kout, 0.022, hz + kdz)
            foot = (side * fout, 0.0, hz + fdz)
            ribbon([hip, knee, foot], [0.012, 0.012, 0.009], [0.0, 0.45, 1.0], group)


def antennae():
    for side in (-1, 1):
        base = (side * 0.008, 0.015, 0.108)
        mid = (side * 0.026, 0.050, 0.170)
        tip = (side * 0.056, 0.090, 0.262)
        ribbon([base, mid, tip], [0.005, 0.0035, 0.0], [0.0, 0.5, 1.0], 2.0 + (0.0 if side < 0 else 0.3))


def write_gltf():
    global pos, nor, uv, uv2, idx
    # Drop the vertices flat shading left unused.
    used = sorted(set(idx))
    remap = {old: new for new, old in enumerate(used)}
    pos, nor, uv, uv2 = [[a[i] for i in used] for a in (pos, nor, uv, uv2)]
    idx = [remap[i] for i in idx]
    blob = bytearray()
    views = []
    def push(data, target):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), "target": target})
        blob.extend(data)
        return len(views) - 1
    n = len(pos)
    accessors = []
    def acc_(view, ctype, count, typ, extra=None):
        a = {"bufferView": view, "componentType": ctype, "count": count, "type": typ}
        if extra: a.update(extra)
        accessors.append(a)
        return len(accessors) - 1
    flat = lambda lst: [c for v in lst for c in v]
    lo = [min(p[j] for p in pos) for j in range(3)]
    hi = [max(p[j] for p in pos) for j in range(3)]
    a_pos = acc_(push(struct.pack("<%df" % (3 * n), *flat(pos)), 34962), 5126, n, "VEC3", {"min": lo, "max": hi})
    a_nor = acc_(push(struct.pack("<%df" % (3 * n), *flat(nor)), 34962), 5126, n, "VEC3")
    a_uv = acc_(push(struct.pack("<%df" % (2 * n), *flat(uv)), 34962), 5126, n, "VEC2")
    a_uv2 = acc_(push(struct.pack("<%df" % (2 * n), *flat(uv2)), 34962), 5126, n, "VEC2")
    a_idx = acc_(push(struct.pack("<%dH" % len(idx), *idx), 34963), 5123, len(idx), "SCALAR")
    gltf = {
        "asset": {"version": "2.0", "generator": "tools/make_roach.py"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": "roach"}],
        "meshes": [{"name": "roach", "primitives": [{"attributes": {"POSITION": a_pos, "NORMAL": a_nor, "TEXCOORD_0": a_uv, "TEXCOORD_1": a_uv2}, "indices": a_idx, "material": 0}]}],
        "materials": [{"name": "roach", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 0.7}}],
        "textures": [{"sampler": 0, "source": 0}], "images": [{"uri": "roach_atlas.png"}],
        "samplers": [{"magFilter": 9728, "minFilter": 9986, "wrapS": 33071, "wrapT": 33071}],
        "accessors": accessors, "bufferViews": views, "buffers": [{"uri": "roach.bin", "byteLength": len(blob)}],
    }
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, "roach.bin"), "wb").write(bytes(blob))
    json.dump(gltf, open(os.path.join(OUT, "roach.gltf"), "w"), indent=1)
    print("roach.gltf: %d vertices, %d triangles" % (n, len(idx) // 3))


def paint_atlas():
    """A placeholder to be replaced by a proper texture, same layout (see ATLAS at the top)."""
    from PIL import Image, ImageDraw
    S = 256
    im = Image.new("RGB", (S, S), (62, 38, 22))
    d = ImageDraw.Draw(im)
    def to_px(u, v): return (u * S, v * S)
    def outline(uvf, panel_u0):
        pts = []
        for z, hw, hh, yc in RINGS:
            pts.append(uvf(hw, z))
        for z, hw, hh, yc in reversed(RINGS):
            pts.append(uvf(-hw, z))
        return [to_px(*p) for p in pts]
    d.polygon(outline(dorsal_uv, 0), fill=(70, 38, 20))
    d.polygon(outline(ventral_uv, 1), fill=(150, 105, 60))
    # wing covers, ridge, pronotum
    def line(uvf, a, b, col, w=1):
        d.line([to_px(*uvf(*a)), to_px(*uvf(*b))], fill=col, width=w)
    line(dorsal_uv, (0, -0.100), (0, 0.020), (38, 20, 10), 2)
    for x in (-0.02, 0.02):
        line(dorsal_uv, (x, -0.09), (x * 1.2, 0.02), (52, 28, 14), 1)
    d.polygon([to_px(*dorsal_uv(x, z)) for x, z in [(-0.030, 0.035), (0.030, 0.035), (0.026, 0.070), (0.0, 0.080), (-0.026, 0.070)]], fill=(150, 88, 36))
    d.ellipse([to_px(*dorsal_uv(-0.012, 0.100)), to_px(*dorsal_uv(0.012, 0.085))], fill=(25, 15, 10))
    for z in (-0.07, -0.05, -0.03, -0.01, 0.01):
        line(ventral_uv, (-0.035, z), (0.035, z), (110, 74, 40), 1)
    d.rectangle([int(0.78 * S), 0, S, S], fill=(34, 20, 12))
    im.save(os.path.join(OUT, "roach_atlas.png"))


if __name__ == "__main__":
    body(); legs(); antennae(); write_gltf()
    if "--texture" in sys.argv:
        paint_atlas()
