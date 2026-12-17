"""Push button: a steel wall plate with a raised collar and four screws, and a
square cap that the game pushes in. Front faces +Y here, which is -Z in Godot.
Parts the game uses: Cap (moves in when pressed; its Paint material takes the node's color)."""
import sys, os, bpy, bmesh
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
from mathutils import Vector, Matrix

reset()
SIZE = 0.18                 # cap size the node uses by default
PLATE = SIZE * 1.7          # 0.306
DEPTH = 0.04
steel = material('Steel', 'metal_brushed', metallic=1.0)
screw_m = material('Screw', 'metal_polished', metallic=1.0)
paint = material('Paint', None, color=(0.9, 0.9, 0.9), roughness=0.32)

root = empty('PushButton')

# Base plate
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
bmesh.ops.scale(bm, vec=(PLATE, DEPTH, PLATE), verts=bm.verts)
bmesh.ops.translate(bm, vec=(0, DEPTH / 2, 0), verts=bm.verts)
bm.faces.ensure_lookup_table()
front = [f for f in bm.faces if f.normal.y > 0.9][0]
bmesh.ops.inset_individual(bm, faces=[front], thickness=(PLATE - SIZE - 0.044) / 2, depth=0)
ring = bmesh.ops.inset_individual(bm, faces=[front], thickness=0.014, depth=0)['faces']
ext = bmesh.ops.extrude_face_region(bm, geom=ring)
bmesh.ops.translate(bm, vec=(0, 0.014, 0), verts=[v for v in ext['geom'] if isinstance(v, bmesh.types.BMVert)])
bmesh.ops.delete(bm, geom=[f for f in ring], context='FACES')
bmesh.ops.translate(bm, vec=(0, -0.008, 0), verts=front.verts)   # the well the cap sits in
base = new_object('Base', bm, [steel], root)
bevel(base, 0.0035, 2, angle=30)
smooth(base, 30)
cube_uv(base, 0.6)

# Screws in the corners: domed heads with a slot
for sx in (-1, 1):
    for sz in (-1, 1):
        bm = bmesh.new()
        r = bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=0.011, radius2=0.011, depth=0.004)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'X'), verts=bm.verts)
        bm.faces.ensure_lookup_table()
        top = max(bm.faces, key=lambda f: f.calc_center_median().y)
        bmesh.ops.inset_individual(bm, faces=[top], thickness=0.0035, depth=0.0015)   # domed head
        # a slot across the head, turned a little differently on each screw
        top2 = bmesh.ops.inset_individual(bm, faces=[top], thickness=0.0005, depth=0)
        slot = [v for v in top.verts]
        bmesh.ops.scale(bm, vec=(1.0, 1.0, 0.18), verts=slot)
        bmesh.ops.translate(bm, vec=(0, -0.0012, 0), verts=slot)
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(25 * sx * sz + 10), 3, 'Y'), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(0, DEPTH + 0.002, 0), verts=bm.verts)
        off = PLATE / 2 - 0.021
        bmesh.ops.translate(bm, vec=(sx * off, 0, sz * off), verts=bm.verts)
        s = new_object(f'Screw{sx}{sz}', bm, [screw_m], root)
        bevel(s, 0.0012, 2, angle=30)
        smooth(s, 40)
        cube_uv(s, 0.2)

# Cap
bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
bmesh.ops.scale(bm, vec=(SIZE, 0.06, SIZE), verts=bm.verts)
bmesh.ops.translate(bm, vec=(0, 0.06, 0), verts=bm.verts)
bm.faces.ensure_lookup_table()
top = [f for f in bm.faces if f.normal.y > 0.9][0]
bmesh.ops.inset_individual(bm, faces=[top], thickness=0.018, depth=-0.004)   # shallow dish for the thumb
cap = new_object('Cap', bm, [paint], root)
bevel(cap, 0.009, 4, angle=30, profile=0.6)
smooth(cap, 50)
cube_uv(cap, 0.3)

export('push_button')
preview('push_button', azim=30, elev=18)
