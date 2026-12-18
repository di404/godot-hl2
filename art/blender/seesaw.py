"""Seesaw parts, exported as seesaw_plank and seesaw_stand. Plank: four wooden
boards bolted to steel straps, 1 m wide, 4 m long, 0.12 m thick, with its origin
in the middle of the pivot tube under it. Stand: a steel A-frame trestle with
the pivot tube on top, 0.8 m wide, 0.44 m tall and 0.3 m deep, standing on its
origin."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

reset()
W, L, TH = 1.0, 4.0, 0.12
wood = material('PaintWood', 'wood_planks', color=(1, 1, 1), roughness=0.7)
steel = material('Steel', 'metal_dark', metallic=0.9, roughness=0.5)
bolt_m = material('Bolt', 'metal_polished', metallic=1.0)
root = empty('Seesaw')

plank = empty('Plank', root)
bm = bmesh.new()
n = 4
gap = 0.012
bw = (W - gap * (n - 1)) / n
for i in range(n):
    x = -W / 2 + bw / 2 + i * (bw + gap)
    add_box(bm, (bw, L, 0.085), (x, 0, TH / 2 - 0.0425))
boards = new_object('Boards', bm, [wood], plank)
bevel(boards, 0.006, 2, angle=30)
smooth(boards, 30)
# UVs: run the wood grain along the boards
cube_uv(boards, 1.0)
me = boards.data
for p in me.polygons:
    if abs(p.normal.z) > 0.5:
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            me.uv_layers.active.data[li].uv = (co.y / 1.2, co.x / 1.2 + 0.37 * round(co.x * 4))

bm = bmesh.new()
for y in (-1.6, -0.25, 0.25, 1.6):
    add_box(bm, (W - 0.02, 0.08, 0.035), (0, y, -TH / 2 + 0.0175))
add_cyl(bm, 0.03, W * 0.84, (0, 0, -TH / 2 + 0.0175), axis='X', segs=16)
straps = new_object('Straps', bm, [steel], plank)
bevel(straps, 0.003, 1, angle=30)
smooth(straps, 35)
cube_uv(straps, 0.6)
bm = bmesh.new()
for y in (-1.6, -0.25, 0.25, 1.6):
    for i in range(n):
        x = -W / 2 + bw / 2 + i * (bw + gap)
        for dy in (-0.022, 0.022):
            add_cyl(bm, 0.009, 0.006, (x, y + dy, TH / 2), axis='Z', segs=10, r2=0.006)
bolts = new_object('Bolts', bm, [bolt_m], plank)
smooth(bolts, 50)

# Stand: two A-shaped legs of square tube joined by a foot bar each side and the pivot
stand = empty('Stand', root)
SH, SW, SD = 0.44, 0.8, 0.3
bm = bmesh.new()
tube = 0.04
for x in (-SW / 2 + tube / 2, SW / 2 - tube / 2):
    for sy in (-1, 1):
        # one leg from the foot to the pivot
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1.0)
        ln = math.hypot(SD / 2 - tube / 2, SH - 0.03)
        bmesh.ops.scale(b, vec=(tube, tube, ln), verts=b.verts)
        ang = math.atan2(SD / 2 - tube / 2, SH - 0.03)
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(sy * ang, 3, 'X'), verts=b.verts)
        bmesh.ops.translate(b, vec=(x, sy * (SD / 2 - tube / 2) / 2, (SH - 0.03) / 2), verts=b.verts)
        join(bm, b)
    add_box(bm, (tube, SD, 0.03), (x, 0, 0.015))     # foot bar
    add_box(bm, (0.012, SD * 0.55, 0.012), (x, 0, 0.14))   # brace
add_cyl(bm, 0.035, SW, (0, 0, SH - 0.035), axis='X', segs=20)
frame = new_object('Frame', bm, [steel], stand)
bevel(frame, 0.003, 1, angle=30)
smooth(frame, 35)
cube_uv(frame, 0.6)
bm = bmesh.new()
for x in (-SW / 2 - 0.01, SW / 2 + 0.01):
    add_cyl(bm, 0.045, 0.02, (x, 0, SH - 0.035), axis='X', segs=6)
caps = new_object('PivotNuts', bm, [bolt_m], stand)
bevel(caps, 0.002, 1, angle=40)
smooth(caps, 40)

# The two parts are exported on their own: the stand stays put and the plank is a
# rigid body hinged on it. The plank's origin is moved to the middle of its pivot tube,
# which sits on top of the stand at SH - 0.035.
plank.location = (0, 0, 0.0425)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, 'seesaw.blend'), compress=True)


def export_only(part, other, name):
    for ob in [other] + list(other.children_recursive):
        bpy.data.objects.remove(ob)
    part.parent = None
    export(name, keep_blend=False)
    bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, 'seesaw.blend'))


export_only(plank, stand, 'seesaw_plank')
export_only(bpy.data.objects['Stand'], bpy.data.objects['Plank'], 'seesaw_stand')
