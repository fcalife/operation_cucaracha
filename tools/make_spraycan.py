"""Generates the bug spray can: assets/spraycan/spraycan.gltf (+ .bin), and a placeholder spraycan_atlas.png with --texture.

Run: python tools/make_spraycan.py [--texture]   (--texture needs Pillow and overwrites the real texture, so leave it
off once you have your own.)
Upright along +Y, meters, about 0.21 m tall, origin at the center of its bounding box. The label's front faces +Z and the
nozzle's spout points to -Z (spraycan_look.gd and player.gd rely on both).

Atlas layout (fractions of the image):
  u 0 to 0.75, v 0.10 to 0.80   the label: wraps once around the body, its center (u 0.375) is the front. Only the middle
                                 40% or so is seen at a time, put the logo there. The ends meet behind the can.
  u 0 to 0.75, v 0 to 0.10      the shoulder, above the label (a plain band of the can's color is fine)
  u 0 to 0.75, v 0.80 to 0.90   the base rim below the label
  u 0.78 to 1, v 0 to 0.5       the plastic cap and nozzle, one flat color
  u 0.78 to 1, v 0.5 to 1       the bare metal of the top and bottom discs, one flat color
"""
import json, math, struct, sys, os

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "spraycan")
SIDES = 12
WRAP = 0.75
pos, nor, uv, idx = [], [], [], []


def sub(a, b): return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def cross(a, b): return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def dot(a, b): return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def norm(a):
    l = math.sqrt(dot(a, a)) or 1.0
    return (a[0] / l, a[1] / l, a[2] / l)


def tri(points, uvs, inside):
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


def quad(q, uvs, inside):
    tri([q[0], q[1], q[2]], [uvs[0], uvs[1], uvs[2]], inside)
    tri([q[0], q[2], q[3]], [uvs[0], uvs[2], uvs[3]], inside)


def ring_point(y, r, i):
    # i = 0 is the front (+Z). Going around, the label's u runs from 0 to WRAP with the front at its center.
    a = 2 * math.pi * i / SIDES
    return (math.sin(a) * r, y, math.cos(a) * r)



# Body profile from the bottom: (y, radius, v)
PROFILE = [(0.000, 0.026, 0.90), (0.008, 0.032, 0.80), (0.150, 0.032, 0.10), (0.172, 0.020, 0.0)]
CAP_UV = (0.89, 0.25)
METAL_UV = (0.89, 0.75)


def body():
    inside = (0.0, 0.09, 0.0)
    for k in range(len(PROFILE) - 1):
        (y0, r0, v0), (y1, r1, v1) = PROFILE[k], PROFILE[k + 1]
        for i in range(SIDES):
            j = i + 1
            # u goes 0 to WRAP around, with the seam behind the can (i = SIDES / 2)
            ua = ((i + SIDES / 2) % SIDES) / SIDES * WRAP
            ub = ua + WRAP / SIDES
            q = [ring_point(y0, r0, i), ring_point(y0, r0, j), ring_point(y1, r1, j), ring_point(y1, r1, i)]
            quad(q, [(ua, v0), (ub, v0), (ub, v1), (ua, v1)], inside)
    # bottom disc
    for i in range(SIDES):
        tri([(0.0, 0.0, 0.0), ring_point(0.0, 0.026, i + 1), ring_point(0.0, 0.026, i)], [METAL_UV] * 3, inside)
    # neck and the plastic cap
    for i in range(SIDES):
        j = i + 1
        quad([ring_point(0.172, 0.020, i), ring_point(0.172, 0.020, j), ring_point(0.180, 0.022, j), ring_point(0.180, 0.022, i)], [CAP_UV] * 4, inside)
        quad([ring_point(0.180, 0.022, i), ring_point(0.180, 0.022, j), ring_point(0.200, 0.022, j), ring_point(0.200, 0.022, i)], [CAP_UV] * 4, inside)
        tri([(0.0, 0.200, 0.0), ring_point(0.200, 0.022, i), ring_point(0.200, 0.022, j)], [CAP_UV] * 3, inside)
    # the nozzle: a button on top, and a spout reaching forward (-Z)
    box(-0.010, 0.010, 0.200, 0.209, -0.010, 0.010)
    box(-0.0045, 0.0045, 0.201, 0.208, -0.046, -0.004)


def box(x0, x1, y0, y1, z0, z1):
    c = [(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
    inside = ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
    for a, b, d, e in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        quad([c[a], c[b], c[d], c[e]], [CAP_UV] * 4, inside)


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
        "asset": {"version": "2.0", "generator": "tools/make_spraycan.py"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": "spraycan"}],
        "meshes": [{"name": "spraycan", "primitives": [{"attributes": {"POSITION": a_pos, "NORMAL": a_nor, "TEXCOORD_0": a_uv}, "indices": a_idx, "material": 0}]}],
        "materials": [{"name": "spraycan", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 0.8}}],
        "textures": [{"sampler": 0, "source": 0}], "images": [{"uri": "spraycan_atlas.png"}],
        "samplers": [{"magFilter": 9728, "minFilter": 9986, "wrapS": 33071, "wrapT": 33071}],
        "accessors": accessors, "bufferViews": views, "buffers": [{"uri": "spraycan.bin", "byteLength": len(blob)}],
    }
    os.makedirs(OUT, exist_ok=True)
    open(os.path.join(OUT, "spraycan.bin"), "wb").write(bytes(blob))
    json.dump(gltf, open(os.path.join(OUT, "spraycan.gltf"), "w"), indent=1)
    print("spraycan.gltf: %d triangles, size %.3f x %.3f x %.3f, spout tip at (0, %.4f, %.4f)" % (
        len(idx) // 3, hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], 0.2045 - center[1], -0.046 - center[2]))


def paint():
    """A placeholder in the right layout: a yellow label with a red band and a crude roach logo."""
    from PIL import Image, ImageDraw
    S = 256
    im = Image.new("RGB", (S, S), (150, 150, 146))
    d = ImageDraw.Draw(im)
    u = lambda f: int(f * S)
    d.rectangle([0, u(0.10), u(WRAP), u(0.80)], fill=(222, 190, 40))
    d.rectangle([0, u(0.10), u(WRAP), u(0.22)], fill=(170, 28, 24))
    d.rectangle([0, u(0.68), u(WRAP), u(0.80)], fill=(170, 28, 24))
    d.rectangle([0, 0, u(WRAP), u(0.10)], fill=(70, 70, 66))
    d.rectangle([0, u(0.80), u(WRAP), u(0.90)], fill=(90, 90, 86))
    cx = u(0.375)
    d.ellipse([cx - 22, u(0.34), cx + 22, u(0.58)], fill=(60, 30, 14))  # the roach
    d.ellipse([cx - 9, u(0.28), cx + 9, u(0.40)], fill=(60, 30, 14))
    d.rectangle([u(WRAP) + 8, 0, S, u(0.5)], fill=(180, 28, 24))
    d.rectangle([u(WRAP) + 8, u(0.5), S, S], fill=(150, 150, 146))
    im.save(os.path.join(OUT, "spraycan_atlas.png"))


if __name__ == "__main__":
    body(); write_gltf()
    if "--texture" in sys.argv:
        paint()
