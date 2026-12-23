"""Generates the flip-flop: assets/flipflop/flipflop.gltf (+ .bin), and placeholder textures with --texture.

Run: python tools/make_flipflop.py [--texture]   (--texture repaints the three PNGs, needs Pillow and numpy.
It overwrites real textures, so leave it off once you have your own.)
Toe at -Z, top (the strap side) at +Y, meters, about 0.34 m long, origin at the center of its bounding box
(player.gd poses the flip-flop assuming that).

Atlas layout (fractions of the image, same for all three PNGs):
  u 0 to 0.39      top of the sole, seen from above, toe at the top
  u 0.39 to 0.78   bottom of the sole, seen from below, toe at the top
  u 0.78 to 1, v 0 to 0.5   the strap, running along u from the toe post to the sole
  u 0.78 to 1, v 0.5 to 1   the sole's edge, one column of color: its underside at the bottom (v = 1), its top rim at v = 0.5
The three PNGs: flipflop_atlas.png (the flip-flop as it looks clean), flipflop_blood.png (what covers it as it gets
dirty), flipflop_dirt_mask.png (in which order, see flipflop_look.gd).
"""
import json, math, struct, sys, os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "flipflop")
PANEL_W = 100 / 256
HALF_W = 0.08
HALF_L = 0.18
EDGE_U = 0.89
THICK = 0.020  # the sole
WALL = 0.014  # where the straight wall turns into the chamfer
INSET = (0.90, 0.96)  # the top face against the outline, in x and z
# Right half of the outline from toe to heel: (z, half width). Few points on purpose, a footprint made of facets.
HALF = [(-0.172, 0.022), (-0.150, 0.056), (-0.095, 0.070), (-0.020, 0.060), (0.045, 0.050), (0.120, 0.056), (0.158, 0.040), (0.172, 0.018)]

pos, nor, uv, idx = [], [], [], []


def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def norm(a):
    l = math.sqrt(dot(a, a)) or 1.0
    return (a[0] / l, a[1] / l, a[2] / l)


def top_uv(x, z): return ((0.5 + x / (2 * HALF_W)) * PANEL_W, (z + HALF_L) / (2 * HALF_L))
def bottom_uv(x, z): return (PANEL_W + (0.5 - x / (2 * HALF_W)) * PANEL_W, (z + HALF_L) / (2 * HALF_L))
def edge_uv(y): return (EDGE_U, 1.0 - 0.5 * min(max(y / THICK, 0.0), 1.0))  # v 1 at the underside, 0.5 at the top rim


def tri(points, uvs, inside):
    """One flat-shaded triangle, wound so that it faces away from the inside point."""
    n = cross(sub(points[1], points[0]), sub(points[2], points[0]))
    if math.sqrt(dot(n, n)) < 1e-12:
        return
    centroid = tuple(sum(p[j] for p in points) / 3 for j in range(3))
    if dot(n, sub(centroid, inside)) < 0:
        points, uvs, n = [points[0], points[2], points[1]], [uvs[0], uvs[2], uvs[1]], tuple(-q for q in n)
    n = norm(n)
    for p, t in zip(points, uvs):
        pos.append(p); nor.append(n); uv.append(t)
        idx.append(len(pos) - 1)


def sole():
    outline = [(x, z) for z, hw in HALF for x in (hw,)] + [(-hw, z) for z, hw in reversed(HALF)]
    n = len(outline)
    inside = (0.0, THICK / 2, 0.0)
    ring0 = [(x, 0.0, z) for x, z in outline]
    ring1 = [(x, WALL, z) for x, z in outline]
    ring2 = [(x * INSET[0], THICK, z * INSET[1]) for x, z in outline]
    for i in range(n):
        j = (i + 1) % n
        tri([(0, 0, 0), ring0[j], ring0[i]], [bottom_uv(0, 0), bottom_uv(ring0[j][0], ring0[j][2]), bottom_uv(ring0[i][0], ring0[i][2])], inside)
        tri([(0, THICK, 0), ring2[i], ring2[j]], [top_uv(0, 0), top_uv(ring2[i][0], ring2[i][2]), top_uv(ring2[j][0], ring2[j][2])], inside)
        for a, b, ya, yb in ((ring0, ring1, 0.0, WALL), (ring1, ring2, WALL, THICK)):
            quad = [a[i], a[j], b[j], b[i]]
            e = [edge_uv(ya), edge_uv(ya), edge_uv(yb), edge_uv(yb)]
            tri([quad[0], quad[1], quad[2]], [e[0], e[1], e[2]], inside)
            tri([quad[0], quad[2], quad[3]], [e[0], e[2], e[3]], inside)


def tube(points, hw, ht, u0, u1):
    """A rectangular bar along points: hw across, ht thick. Its UVs run along the strap strip."""
    corners = []
    for i, p in enumerate(points):
        d = norm(sub(points[min(i + 1, len(points) - 1)], points[max(i - 1, 0)]))
        w = norm(cross((0, 1, 0), d))
        nn = norm(cross(d, w))
        corners.append([tuple(p[k] + w[k] * sw * hw + nn[k] * sn * ht for k in range(3)) for sw, sn in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
    for i in range(len(points) - 1):
        ua = u0 + (u1 - u0) * i / (len(points) - 1)
        ub = u0 + (u1 - u0) * (i + 1) / (len(points) - 1)
        inside = tuple((points[i][k] + points[i + 1][k]) / 2 for k in range(3))
        # side 0 is the underside, 1 the right edge, 2 the top, 3 the left edge: v bands across the strip
        for s in range(4):
            t = (s + 1) % 4
            v0, v1 = (0.02 + 0.06 * s, 0.02 + 0.06 * (s + 1)) if s != 2 else (0.10, 0.44)
            quad = [corners[i][s], corners[i][t], corners[i + 1][t], corners[i + 1][s]]
            e = [(ua, v0), (ua, v1), (ub, v1), (ub, v0)]
            tri([quad[0], quad[1], quad[2]], [e[0], e[1], e[2]], inside)
            tri([quad[0], quad[2], quad[3]], [e[0], e[2], e[3]], inside)
    end = corners[-1]
    tri([end[0], end[1], end[2]], [(u1, 0.1)] * 3, points[-2])
    tri([end[0], end[2], end[3]], [(u1, 0.1)] * 3, points[-2])


def strap():
    base = 0.78
    for side in (-1, 1):
        tube([(0.0, 0.026, -0.105), (side * 0.030, 0.056, -0.052), (side * 0.056, 0.016, 0.020)], 0.012, 0.004, base + 0.01, 1.0)
    # the post between the toes
    post = [(x, y, z) for x, z in ((-0.008, -0.113), (0.008, -0.113), (0.008, -0.097), (-0.008, -0.097)) for y in (0.012, 0.042)]
    inside = (0.0, 0.027, -0.105)
    for a, b, c, d in ((0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6), (6, 7, 1, 0)):
        q = [post[a], post[b], post[d], post[c]]
        for t in (((0, 1, 2)), ((0, 2, 3))):
            tri([q[k] for k in t], [(base + 0.05, 0.1)] * 3, inside)
    tri([post[1], post[3], post[5]], [(base + 0.05, 0.1)] * 3, inside)
    tri([post[1], post[5], post[7]], [(base + 0.05, 0.1)] * 3, inside)


def write_gltf():
    global pos
    lo = [min(p[j] for p in pos) for j in range(3)]
    hi = [max(p[j] for p in pos) for j in range(3)]
    center = [(lo[j] + hi[j]) / 2 for j in range(3)]
    pos = [tuple(p[j] - center[j] for j in range(3)) for p in pos]
    lo = [lo[j] - center[j] for j in range(3)]
    hi = [hi[j] - center[j] for j in range(3)]
    blob = bytearray()
    views, accessors = [], []
    def push(data, target):
        while len(blob) % 4: blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), "target": target})
        blob.extend(data)
        return len(views) - 1
    def acc(view, ctype, count, typ, extra=None):
        a = {"bufferView": view, "componentType": ctype, "count": count, "type": typ}
        if extra: a.update(extra)
        accessors.append(a)
        return len(accessors) - 1
    n = len(pos)
    flat = lambda lst: [c for v in lst for c in v]
    a_pos = acc(push(struct.pack("<%df" % (3 * n), *flat(pos)), 34962), 5126, n, "VEC3", {"min": lo, "max": hi})
    a_nor = acc(push(struct.pack("<%df" % (3 * n), *flat(nor)), 34962), 5126, n, "VEC3")
    a_uv = acc(push(struct.pack("<%df" % (2 * n), *flat(uv)), 34962), 5126, n, "VEC2")
    a_idx = acc(push(struct.pack("<%dH" % len(idx), *idx), 34963), 5123, len(idx), "SCALAR")
    gltf = {
        "asset": {"version": "2.0", "generator": "tools/make_flipflop.py"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": "flipflop"}],
        "meshes": [{"name": "flipflop", "primitives": [{"attributes": {"POSITION": a_pos, "NORMAL": a_nor, "TEXCOORD_0": a_uv}, "indices": a_idx, "material": 0}]}],
        "materials": [{"name": "flipflop", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 0.8}}],
        "textures": [{"sampler": 0, "source": 0}], "images": [{"uri": "flipflop_atlas.png"}],
        "samplers": [{"magFilter": 9728, "minFilter": 9986, "wrapS": 33071, "wrapT": 33071}],
        "accessors": accessors, "bufferViews": views, "buffers": [{"uri": "flipflop.bin", "byteLength": len(blob)}],
    }
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, "flipflop.bin"), "wb").write(bytes(blob))
    json.dump(gltf, open(os.path.join(OUT, "flipflop.gltf"), "w"), indent=1)
    print("flipflop.gltf: %d triangles, size %.3f x %.3f x %.3f" % (len(idx) // 3, hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]))


def paint():
    """Placeholders in the right layout, to be replaced by real textures."""
    import numpy as np
    from PIL import Image, ImageDraw
    S = 256
    rng = np.random.default_rng(7)
    noise = lambda amount: rng.normal(0, amount, (S, S, 1))
    def save(arr, name): Image.fromarray(np.clip(arr, 0, 255).astype("uint8")).save(os.path.join(OUT, name))
    # atlas: worn dark rubber with faded stripes
    base = np.zeros((S, S, 3)) + np.array([44, 42, 40]) + noise(7)
    im = Image.fromarray(np.clip(base, 0, 255).astype("uint8"))
    d = ImageDraw.Draw(im)
    for k in range(-3, 4):  # faded teal stripes across the top of the sole
        x0 = 50 + k * 14
        d.line([(x0 - 40, 150), (x0 + 40, 60)], fill=(58, 96, 98), width=6)
    d.rectangle([200, 0, 256, 128], fill=(30, 30, 32))  # strap
    for y in range(128, 256):  # edge column: dark underside, a pale foam line, then dark rim
        t = (y - 128) / 128
        c = (200, 196, 180) if 0.22 < t < 0.34 else (36, 34, 32)
        d.line([(200, y), (256, y)], fill=c)
    save(np.array(im).astype(float) + noise(5), "flipflop_atlas.png")
    # blood: dark red and brown with paler gore flecks
    blood = np.zeros((S, S, 3)) + np.array([92, 14, 12]) + noise(14)
    for _ in range(420):
        x, y, r = rng.integers(0, S), rng.integers(0, S), rng.integers(1, 4)
        col = [(64, 8, 8), (118, 40, 30), (150, 96, 80), (120, 130, 40), (50, 30, 20)][rng.integers(0, 5)]
        blood[max(y - r, 0):y + r, max(x - r, 0):x + r] = col
    save(blood, "flipflop_blood.png")
    # dirt mask: blobs, low near the centers, so they start there and grow
    yy, xx = np.mgrid[0:S, 0:S]
    field = np.full((S, S), 9.0)
    for _ in range(34):
        cx, cy, r = rng.integers(0, S), rng.integers(0, S), rng.uniform(14, 46)
        field = np.minimum(field, np.hypot(xx - cx, yy - cy) / r)
    field += rng.normal(0, 0.08, (S, S))
    field = (field - field.min()) / (field.max() - field.min())
    save(np.repeat(field[:, :, None] * 255, 3, axis=2), "flipflop_dirt_mask.png")


if __name__ == "__main__":
    sole(); strap(); write_gltf()
    if "--texture" in sys.argv:
        paint()
