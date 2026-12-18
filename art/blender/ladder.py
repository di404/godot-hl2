"""Steel wall ladders, one complete model per height: two C-channel rails 0.6 m
apart, a grip rung every 0.3 m, rubber feet and a wall clamp near the top.
The origin is the middle of the bottom; the wall is at Blender Y = 0 and the
climbing side faces Blender +Y, which is Godot -Z. Run with the heights to export, in metres:
    blender -b --factory-startup --python art/blender/ladder.py -- 2 3 4
Each height becomes kit/models/ladder_<height>m.gltf."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

HEIGHTS = [float(a) for a in sys.argv[sys.argv.index('--') + 1:]] if '--' in sys.argv else [2.0, 3.0, 4.0]
WIDTH = 0.6


def build(height):
    reset()
    steel = material('PaintSteel', 'metal_dark', color=(0.62, 0.6, 0.55), metallic=0.3, roughness=0.55, use_color_map=False)
    grip = material('Grip', 'metal_brushed', metallic=1.0, roughness=0.4)
    rubber = material('Rubber', None, color=(0.04, 0.04, 0.04), roughness=0.85)
    root = empty('Ladder')

    # Rails: C-channel with the open side facing inwards
    w, d, t = 0.05, 0.05, 0.005
    pts = [(-d / 2, 0), (d / 2, 0), (d / 2, w), (d / 2 - t, w), (d / 2 - t, t), (-d / 2 + t, t), (-d / 2 + t, w), (-d / 2, w)]
    bm = bmesh.new()
    for side in (-1, 1):
        b = bmesh.new()
        x0 = side * WIDTH / 2
        a = [b.verts.new((x0 + side * (-w / 2 + x), 0.04 + y, 0.0)) for y, x in pts]
        c = [b.verts.new((x0 + side * (-w / 2 + x), 0.04 + y, height)) for y, x in pts]
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            b.faces.new((a[i], a[j], c[j], c[i]))
        b.faces.new(list(reversed(a))); b.faces.new(c)
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        join(bm, b)
    rails = new_object('Rails', bm, [steel], root)
    bevel(rails, 0.0012, 1, angle=30)
    smooth(rails, 30)
    cube_uv(rails, 1.0)

    # Rungs: round bars with a weld collar at each end, every 0.3 m
    bm = bmesh.new()
    z = 0.3
    while z < height - 0.05:
        add_cyl(bm, 0.016, WIDTH, (0, 0.04, z), axis='X', segs=14)
        for x in (-WIDTH / 2 + 0.012, WIDTH / 2 - 0.012):
            add_cyl(bm, 0.022, 0.012, (x, 0.04, z), axis='X', segs=14)
        z += 0.3
    rungs = new_object('Rungs', bm, [grip], root)
    bevel(rungs, 0.002, 1, angle=40)
    smooth(rungs, 50)
    smart_uv(rungs, 0.3)

    # Feet: rubber shoes the rails stand in
    bm = bmesh.new()
    for x in (-WIDTH / 2, WIDTH / 2):
        add_box(bm, (0.075, 0.075, 0.05), (x, 0.04, 0.025))
    feet = new_object('Feet', bm, [rubber], root)
    bevel(feet, 0.008, 3, angle=40)
    smooth(feet, 40)
    cube_uv(feet, 0.3)

    # Brackets: bent plates clamping the rails to the wall near the top, two bolts each
    if height > 1.0:
        bm = bmesh.new()
        for x in (-WIDTH / 2, WIDTH / 2):
            add_box(bm, (0.07, 0.04, 0.06), (x, 0.02, height - 0.2))
            add_box(bm, (0.12, 0.006, 0.08), (x, 0.0, height - 0.2))
            for dx in (-0.045, 0.045):
                add_cyl(bm, 0.009, 0.01, (x + dx, 0.008, height - 0.2), axis='Y', segs=6)
        br = new_object('Brackets', bm, [grip], root)
        bevel(br, 0.002, 1, angle=30)
        smooth(br, 30)
        cube_uv(br, 0.3)

    name = 'ladder_%gm' % height
    export(name, keep_blend=False)


for h in HEIGHTS:
    build(h)
