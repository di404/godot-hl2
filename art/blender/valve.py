"""Wall valve: a pipe flange bolted to the wall with a short stem and a gland nut
(Base), and a cast handwheel with a grooved rim and three curved spokes (Wheel).
The wheel turns about its own origin, which sits 0.15 m in front of the wall
(Blender +Y). Its rim is Paint so the node's color tints it."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

reset()
R = 0.28
iron = material('Iron', 'metal_dark', metallic=0.8, roughness=0.6)
brass = material('Brass', 'metal_polished', color=(0.85, 0.65, 0.35), metallic=1.0, roughness=0.35, use_color_map=False)
paint = material('PaintWheel', 'metal_dark', color=(0.7, 0.08, 0.06), metallic=0.2, roughness=0.45, use_color_map=False)
root = empty('Valve')

# Base: flange with bolts, a pipe body and the stem going to the wheel
bm = bmesh.new()
add_cyl(bm, 0.12, 0.03, (0, 0.015, 0), axis='Y', segs=32)
add_cyl(bm, 0.07, 0.06, (0, 0.06, 0), axis='Y', segs=24)
add_cyl(bm, 0.05, 0.03, (0, 0.105, 0), axis='Y', segs=6)   # gland nut
for i in range(6):
    a = i * math.tau / 6 + math.tau / 12
    add_cyl(bm, 0.013, 0.014, (math.cos(a) * 0.095, 0.035, math.sin(a) * 0.095), axis='Y', segs=6)
base = new_object('Base', bm, [iron], root)
bevel(base, 0.003, 2, angle=35)
smooth(base, 35)
smart_uv(base, 0.4)
bm = bmesh.new()
add_cyl(bm, 0.016, 0.07, (0, 0.135, 0), axis='Y', segs=16)
stem = new_object('Stem', bm, [brass], root)
smooth(stem, 50)
smart_uv(stem, 0.2)

# Wheel: a rim swept as a torus with finger grooves, three S-curved spokes and a hub
wheel = empty('Wheel', root, (0, 0.15, 0))
bm = bmesh.new()
segs, rs = 96, 10
rr = 0.024
rows = []
for i in range(segs):
    a = i * math.tau / segs
    # finger grooves: the tube pinches slightly 12 times around the rim
    k = 1.0 - 0.18 * max(0.0, math.cos(a * 12)) ** 6
    ring = []
    for j in range(rs):
        b = j * math.tau / rs
        r = R - rr + rr * k * math.cos(b)
        y = rr * 1.15 * k * math.sin(b)
        ring.append(bm.verts.new((math.cos(a) * r, y, math.sin(a) * r)))
    rows.append(ring)
for i in range(segs):
    for j in range(rs):
        bm.faces.new((rows[i][j], rows[(i + 1) % segs][j], rows[(i + 1) % segs][(j + 1) % rs], rows[i][(j + 1) % rs]))
rim = new_object('Rim', bm, [paint], wheel)
smooth(rim, 60)
smart_uv(rim, 0.5)

bm = bmesh.new()
for k in range(3):
    base_a = k * math.tau / 3
    pts = 10
    prof = []
    b = bmesh.new()
    layers = []
    for i in range(pts + 1):
        t = i / pts
        r = 0.045 + t * (R - rr * 1.6 - 0.045)
        a = base_a + 0.35 * math.sin(t * math.pi) * 0.6
        cx, cz = math.cos(a) * r, math.sin(a) * r
        tx, tz = -math.sin(a), math.cos(a)
        wdt = 0.036 - 0.01 * t
        hgt = 0.024 - 0.006 * t
        yoff = -0.012 * (1 - t)  # spokes dish back towards the hub
        quad = [(cx + tx * wdt / 2, yoff - hgt / 2, cz + tz * wdt / 2), (cx - tx * wdt / 2, yoff - hgt / 2, cz - tz * wdt / 2),
                (cx - tx * wdt / 2, yoff + hgt / 2, cz - tz * wdt / 2), (cx + tx * wdt / 2, yoff + hgt / 2, cz + tz * wdt / 2)]
        layers.append([b.verts.new(q) for q in quad])
    for i in range(pts):
        for j in range(4):
            b.faces.new((layers[i][j], layers[i][(j + 1) % 4], layers[i + 1][(j + 1) % 4], layers[i + 1][j]))
    b.faces.new(list(reversed(layers[0]))); b.faces.new(layers[-1])
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    join(bm, b)
add_cyl(bm, 0.055, 0.045, (0, -0.01, 0), axis='Y', segs=24)
add_cyl(bm, 0.03, 0.02, (0, 0.02, 0), axis='Y', segs=6)    # retaining nut
spokes = new_object('Spokes', bm, [iron], wheel)
bevel(spokes, 0.003, 2, angle=35)
smooth(spokes, 40)
smart_uv(spokes, 0.4)

export('valve')
preview('valve', azim=25, elev=20)
