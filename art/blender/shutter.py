"""Roll-up shop shutter: interlocking curved steel slats, a heavy bottom rail with
a lift handle and a lock, as it hangs closed. Origin at the bottom-left corner,
2 x 2.2 m, about 0.1 m deep. The slats are Paint so the node's color tints them."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

reset()
W, H, T = 2.0, 2.2, 0.1
paint = material('PaintSlats', 'metal_dark', color=(0.42, 0.45, 0.48), metallic=0.4, roughness=0.5, use_color_map=False)
rail_m = material('Rail', 'metal_brushed', metallic=1.0)
lock_m = material('Lock', 'metal_polished', metallic=1.0)
root = empty('Shutter')

RAIL = 0.09
SLAT = 0.095
th = 0.004          # sheet thickness
bm = bmesh.new()
z = RAIL
while z < H - 0.001:
    h = min(SLAT, H - z)
    # one slat: a shallow S-curve bulging out, with rolled hooks at top and bottom
    pts = []
    steps = 10
    for i in range(steps + 1):
        t = i / steps
        y = 0.012 * math.sin(t * math.pi) + 0.004 * math.sin(t * math.pi * 2)
        pts.append((y + th / 2, z + t * h))
    back = [(y - th, zz) for y, zz in reversed(pts)]
    add_profile_x(bm, pts + back, 0.0, W)
    # the hook joint: a small tube along the seam
    add_cyl(bm, 0.006, W, (W / 2, -0.002, z), axis='X', segs=8)
    z += h
slats = new_object('Slats', bm, [paint], root)
smooth(slats, 50)
cube_uv(slats, 1.0)

# bottom rail: an angle profile with a rubber lip
bm = bmesh.new()
add_profile_x(bm, [(-0.03, 0.0), (0.03, 0.0), (0.03, 0.012), (0.012, 0.02), (0.012, RAIL), (-0.012, RAIL), (-0.012, 0.02), (-0.03, 0.012)], 0.0, W)
rail = new_object('BottomRail', bm, [rail_m], root)
bevel(rail, 0.002, 1, angle=30)
smooth(rail, 30)
cube_uv(rail, 0.8)

# lift handles on both faces and a padlock hasp on the front
bm = bmesh.new()
for s in (1, -1):
    for x in (0.45, W - 0.45):
        add_cyl(bm, 0.011, 0.22, (x, s * 0.07, 0.055), axis='X', segs=12)
        for dx in (-0.1, 0.1):
            add_cyl(bm, 0.009, 0.055, (x + dx, s * 0.042, 0.055), axis='Y', segs=10)
handles = new_object('Handles', bm, [rail_m], root)
smooth(handles, 50)
smart_uv(handles, 0.3)

bm = bmesh.new()
add_box(bm, (0.06, 0.012, 0.05), (W / 2, -0.045, 0.06))
add_box(bm, (0.04, 0.022, 0.05), (W / 2, -0.06, -0.005))
b2 = bmesh.new()
bmesh.ops.create_circle(b2, cap_ends=False, segments=16, radius=0.016)
join(bm, b2)
lock = new_object('Lock', bm, [lock_m], root)
for v in lock.data.vertices[-16:]:
    v.co = Vector((W / 2 + v.co.x, -0.06, 0.03 + max(v.co.y, 0)))
bm = bmesh.new(); bm.from_mesh(lock.data)
edges = [e for e in bm.edges if all(v.index >= len(bm.verts) - 16 for v in e.verts)]
r = bmesh.ops.extrude_edge_only(bm, edges=edges)
bmesh.ops.translate(bm, vec=(0, 0.004, 0), verts=[v for v in r['geom'] if isinstance(v, bmesh.types.BMVert)])
bm.to_mesh(lock.data); bm.free()
mod = lock.modifiers.new('Skin', 'SOLIDIFY'); mod.thickness = 0.006
apply_mods(lock)
bevel(lock, 0.002, 2, angle=40)
smooth(lock, 40)
smart_uv(lock, 0.2)

export('shutter')
preview('shutter', azim=-150, elev=10)
