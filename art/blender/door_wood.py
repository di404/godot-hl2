"""Wooden door with four sunk panels on each side, a lever handle on both sides
and two hinges. The hinge side is at x = 0 and the door stands on z = 0, like the
Door node (its slab sits to the right of the node's origin)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *
import bmesh
from mathutils import Matrix, Vector

reset()
W, H, T = 1.0, 2.1, 0.08
wood = material('Wood', 'wood_stained', roughness=0.6)
brass = material('Handle', 'metal_polished', metallic=1.0)
root = empty('DoorWood')

bm = bmesh.new()
bmesh.ops.create_cube(bm, size=1.0)
bmesh.ops.scale(bm, vec=(W, T, H), verts=bm.verts)
bmesh.ops.translate(bm, vec=(W / 2, 0, H / 2), verts=bm.verts)
xs = [0.13, 0.47, 0.53, 0.87]
zs = [0.14, 0.92, 1.02, 1.95]
for x in xs:
    g = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=g, plane_co=(x, 0, 0), plane_no=(1, 0, 0))
for z in zs:
    g = bm.verts[:] + bm.edges[:] + bm.faces[:]
    bmesh.ops.bisect_plane(bm, geom=g, plane_co=(0, 0, z), plane_no=(0, 0, 1))
bm.faces.ensure_lookup_table()
def in_panel(c):
    return any(xs[i] < c.x < xs[i + 1] for i in (0, 2)) and any(zs[j] < c.z < zs[j + 1] for j in (0, 2))
panels = [f for f in bm.faces if abs(f.normal.y) > 0.9 and in_panel(f.calc_center_median())]
for f in panels:
    sign = 1 if f.normal.y > 0 else -1
    # moulding: a narrow sloped step, then the sunk flat panel with a raised field
    bmesh.ops.inset_individual(bm, faces=[f], thickness=0.018, depth=-0.016)
    bmesh.ops.inset_individual(bm, faces=[f], thickness=0.035, depth=0.007)
slab = new_object('Slab', bm, [wood], root)
bevel(slab, 0.003, 1, angle=30)
smooth(slab, 30)
cube_uv(slab, 1.2)

# Lever handles on both sides, with a round rose and a key plate
for side in (1, -1):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.032, radius2=0.028, depth=0.012)
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-90 * side), 3, 'X'), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(0, side * 0.006, 0), verts=bm.verts)
    # neck out of the rose
    neck = bmesh.new()
    bmesh.ops.create_cone(neck, cap_ends=True, segments=16, radius1=0.011, radius2=0.011, depth=0.05)
    bmesh.ops.rotate(neck, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'X'), verts=neck.verts)
    bmesh.ops.translate(neck, vec=(0, side * 0.035, 0), verts=neck.verts)
    me = bpy.data.meshes.new('tmp'); neck.to_mesh(me); bm.from_mesh(me); bpy.data.meshes.remove(me)
    # the lever: a flat bar swept towards the hinge side, ends rounded by the bevel
    lever = bmesh.new()
    bmesh.ops.create_cube(lever, size=1.0)
    bmesh.ops.scale(lever, vec=(0.13, 0.018, 0.022), verts=lever.verts)
    bmesh.ops.translate(lever, vec=(-0.055, side * 0.062, 0), verts=lever.verts)
    lever.faces.ensure_lookup_table()
    endf = min(lever.faces, key=lambda f: f.calc_center_median().x)
    bmesh.ops.translate(lever, vec=(0, -side * 0.008, -0.004), verts=endf.verts)
    me = bpy.data.meshes.new('tmp'); lever.to_mesh(me); bm.from_mesh(me); bpy.data.meshes.remove(me)
    # key plate under the handle
    kp = bmesh.new()
    bmesh.ops.create_cube(kp, size=1.0)
    bmesh.ops.scale(kp, vec=(0.04, 0.006, 0.08), verts=kp.verts)
    bmesh.ops.translate(kp, vec=(0, side * 0.003, -0.1), verts=kp.verts)
    kp.faces.ensure_lookup_table()
    face = [f for f in kp.faces if f.normal.y * side > 0.9][0]
    hole = bmesh.ops.inset_individual(kp, faces=[face], thickness=0.016, depth=-0.003)
    bmesh.ops.scale(kp, vec=(0.5, 1, 1.4), verts=face.verts)
    me = bpy.data.meshes.new('tmp'); kp.to_mesh(me); bm.from_mesh(me); bpy.data.meshes.remove(me)
    bmesh.ops.translate(bm, vec=(0.88, side * T / 2, 1.0), verts=bm.verts)
    h = new_object('Handle' + ('Front' if side > 0 else 'Back'), bm, [brass], root)
    bevel(h, 0.004, 3, angle=40, profile=0.7)
    smooth(h, 40)
    smart_uv(h, 0.3)

# Hinges on the hinge edge
for z in (0.28, 1.82):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.012, radius2=0.012, depth=0.12)
    bmesh.ops.translate(bm, vec=(-0.004, 0, z), verts=bm.verts)
    leaf = bmesh.new()
    bmesh.ops.create_cube(leaf, size=1.0)
    bmesh.ops.scale(leaf, vec=(0.05, 0.004, 0.11), verts=leaf.verts)
    bmesh.ops.translate(leaf, vec=(0.022, T / 2 + 0.001, z), verts=leaf.verts)
    me = bpy.data.meshes.new('tmp'); leaf.to_mesh(me); bm.from_mesh(me); bpy.data.meshes.remove(me)
    hg = new_object(f'Hinge{z}', bm, [brass], root)
    bevel(hg, 0.0015, 2, angle=40)
    smooth(hg, 40)
    smart_uv(hg, 0.3)

export('door_wood')
preview('door_wood', azim=-150, elev=8)
