"""Wall-mounted public-address speaker, 1 x 0.6 x 0.3 m, centred on its origin:
a pressed-steel housing, a louvred grille on the front (Blender -Y, Godot +Z),
a wall bracket and a cable gland underneath."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

reset()
W, H, D = 1.0, 0.6, 0.3
housing = material('PaintHousing', 'metal_dark', color=(0.27, 0.29, 0.27), metallic=0.3, roughness=0.55, use_color_map=False)
grille_m = material('Grille', 'metal_dark', color=(0.04, 0.04, 0.04), metallic=0.6, roughness=0.6, use_color_map=False)
steel = material('Steel', 'metal_brushed', metallic=1.0)
root = empty('Speaker')

# Housing: a box tapering towards the wall, with a raised front bezel
bm = bmesh.new()
add_box(bm, (W, D - 0.03, H), (0, 0.015, 0))
bm.faces.ensure_lookup_table()
back = [f for f in bm.faces if f.normal.y > 0.9][0]
bmesh.ops.scale(bm, vec=(0.82, 1, 0.78), space=Matrix.Translation(-back.calc_center_median()), verts=back.verts)
front = [f for f in bm.faces if f.normal.y < -0.9][0]
bmesh.ops.inset_individual(bm, faces=[front], thickness=0.045, depth=0.0)
bmesh.ops.translate(bm, vec=(0, 0.02, 0), verts=front.verts)     # recess for the grille
body = new_object('Housing', bm, [housing], root)
bevel(body, 0.012, 3, angle=25, profile=0.6)
smooth(body, 25)
cube_uv(body, 1.0)

# Louvres: angled slats across the front recess
bm = bmesh.new()
n = 11
gh = H - 0.1
for i in range(n):
    z = -gh / 2 + gh * (i + 0.5) / n
    b = bmesh.new()
    add_box(b, (W - 0.1, 0.035, 0.008), (0, 0, 0))
    bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-35), 3, 'X'), verts=b.verts)
    bmesh.ops.translate(b, vec=(0, -D / 2 + 0.03, z), verts=b.verts)
    join(bm, b)
add_box(bm, (W - 0.1, 0.01, gh), (0, -D / 2 + 0.05, 0))     # dark cloth behind the slats
gr = new_object('Grille', bm, [grille_m], root)
bevel(gr, 0.002, 1, angle=30)
smooth(gr, 30)
cube_uv(gr, 0.6)

# Wall bracket, screws and the cable gland
bm = bmesh.new()
add_box(bm, (0.5, 0.02, 0.3), (0, D / 2 - 0.01, 0))
add_box(bm, (0.08, 0.06, 0.25), (0, D / 2 - 0.05, 0))
for sx in (-1, 1):
    for sz in (-1, 1):
        add_cyl(bm, 0.012, 0.012, (sx * 0.2, D / 2 - 0.026, sz * 0.11), axis='Y', segs=6)
for sx in (-1, 1):
    for sz in (-1, 1):
        add_cyl(bm, 0.008, 0.006, (sx * (W / 2 - 0.022), -D / 2 + 0.0, sz * (H / 2 - 0.022)), axis='Y', segs=10)
add_cyl(bm, 0.022, 0.04, (0.3, 0.02, -H / 2 + 0.01), axis='Z', segs=6)
add_cyl(bm, 0.012, 0.06, (0.3, 0.02, -H / 2 - 0.03), axis='Z', segs=10)
hw = new_object('Hardware', bm, [steel], root)
bevel(hw, 0.002, 1, angle=35)
smooth(hw, 40)
cube_uv(hw, 0.3)

export('speaker')
preview('speaker', azim=-145, elev=-12)
