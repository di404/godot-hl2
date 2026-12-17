"""Floor pressure plate, 1.4 x 1.4 m: a steel tray with bolted corners (Base, its
bottom on the origin) and a tread-plate pad (Pad, centred on its origin) that the
node moves down when something heavy stands on it. The pad's paint is Paint so
the node's color tints it."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

reset()
S = 1.4
steel = material('Steel', 'metal_dark', metallic=0.9, roughness=0.55)
bolt_m = material('Bolt', 'metal_polished', metallic=1.0)
tread = material('PaintTread', 'diamond_plate', color=(0.85, 0.65, 0.15), metallic=0.3, roughness=0.5, use_color_map=False, normal=1.5)
root = empty('PressurePlate')

# Base: a shallow tray, outer lip 0.05 wide, 0.04 tall, floor 0.01 thick
bm = bmesh.new()
O = S + 0.1
add_box(bm, (O, O, 0.04), (0, 0, 0.02))
bm.faces.ensure_lookup_table()
top = [f for f in bm.faces if f.normal.z > 0.9][0]
bmesh.ops.inset_individual(bm, faces=[top], thickness=0.05, depth=0)
bmesh.ops.translate(bm, vec=(0, 0, -0.03), verts=top.verts)
base = new_object('Base', bm, [steel], root)
bevel(base, 0.004, 2, angle=30)
smooth(base, 30)
cube_uv(base, 1.0)
bm = bmesh.new()
for sx in (-1, 1):
    for sy in (-1, 1):
        add_cyl(bm, 0.014, 0.008, (sx * (O / 2 - 0.025), sy * (O / 2 - 0.025), 0.044), axis='Z', segs=6)
bolts = new_object('Bolts', bm, [bolt_m], base)
bevel(bolts, 0.0015, 1, angle=40)
smooth(bolts, 40)

# Pad: tread plate on a steel skirt, rounded edges
bm = bmesh.new()
add_box(bm, (S, S, 0.06), (0, 0, 0))
pad = new_object('Pad', bm, [steel, tread], root)
bevel(pad, 0.012, 3, angle=30, profile=0.6)
assign(pad, 1, lambda p: p.normal.z > 0.5)
smooth(pad, 30)
cube_uv(pad, 0.7)
pad.location = (0, 0, 0.06)

export('pressure_plate')
preview('pressure_plate', azim=30, elev=30)
