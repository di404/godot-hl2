"""Painted steel signs in a few sizes. They are made from nine pieces so the
rounded corners never stretch: Corner (one rounded corner with
its screw), EdgeH and EdgeV (1 m edge strips with the folded rim), Panel (1 x 1 m
flat middle). Post is a 1.1 m galvanised pole with a base plate and a clamp.
The sign faces Blender -Y, which is +Z in Godot. Painted parts are Paint so the
node's board color tints them."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

reset()
paint = material('PaintBoard', 'metal_dark', color=(0.13, 0.15, 0.17), metallic=0.15, roughness=0.55, use_color_map=False, normal=0.4)
steel = material('Steel', 'metal_brushed', metallic=1.0)
galv = material('Galvanised', 'metal_dark', color=(0.55, 0.56, 0.56), metallic=0.8, roughness=0.5, use_color_map=False)
root = empty('WallSign')

T = 0.03          # board thickness
E = 0.04          # edge strip / corner size
RIM = 0.006       # how far the folded rim stands proud of the face

def rim_profile():
    # (y, z) cross-section of an edge, the outside edge at z = E. Front is -y.
    return [(-T / 2 - RIM, 0.0), (-T / 2 - RIM, E - 0.012), (-T / 2 - 0.002, E - 0.002), (-T / 2 + 0.008, E),
            (T / 2 - 0.004, E), (T / 2, E - 0.006), (T / 2, 0.0)]

# EdgeH: along X, 1 m long, from z = 0 (inner) to z = E (outer)
bm = bmesh.new()
add_profile_x(bm, rim_profile(), -0.5, 0.5)
eh = new_object('EdgeH', bm, [paint], root)
smooth(eh, 35)
cube_uv(eh, 0.5)

# EdgeV: the same along Z, the outer edge at x = E
bm = bmesh.new()
add_profile_x(bm, rim_profile(), -0.5, 0.5)
bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'Y'), verts=bm.verts)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
ev = new_object('EdgeV', bm, [paint], root)
smooth(ev, 35)
cube_uv(ev, 0.5)

# Corner: the rim profile swept round a quarter circle; the outer corner at (+E, +E)
bm = bmesh.new()
prof = rim_profile()
steps = 8
rows = []
for i in range(steps + 1):
    a = (math.pi / 2) * i / steps
    rows.append([bm.verts.new((math.sin(a) * z, y, math.cos(a) * z)) for y, z in prof])
for i in range(steps):
    for j in range(len(prof) - 1):
        bm.faces.new((rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]))
# fill the inner square of the corner, front and back
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=bm.edges)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
corner = new_object('Corner', bm, [paint], root)
smooth(corner, 35)
cube_uv(corner, 0.5)
# its fixing screw
bm = bmesh.new()
add_cyl(bm, 0.007, 0.004, (0.012, -T / 2 - RIM - 0.002, 0.012), axis='Y', segs=12)
b = bmesh.new()
add_box(b, (0.009, 0.002, 0.0018), (0.012, -T / 2 - RIM - 0.004, 0.012))
join(bm, b)
screw = new_object('Screw', bm, [steel], corner)
bevel(screw, 0.0012, 2, angle=40)
smooth(screw, 40)

# Panel: flat middle, front face slightly recessed behind the rim
bm = bmesh.new()
add_box(bm, (1.0, T, 1.0), (0, 0, 0))
panel = new_object('Panel', bm, [paint], root)
cube_uv(panel, 0.5)

# Post: galvanised round pole on a base plate, with a cap and a clamp under the sign
bm = bmesh.new()
add_cyl(bm, 0.03, 1.1, (0, 0, 0.55), axis='Z', segs=20)
add_cyl(bm, 0.034, 0.03, (0, 0, 1.115), axis='Z', segs=20, r2=0.028)
add_box(bm, (0.2, 0.2, 0.012), (0, 0, 0.006))
for sx in (-1, 1):
    for sy in (-1, 1):
        add_cyl(bm, 0.011, 0.01, (sx * 0.075, sy * 0.075, 0.017), axis='Z', segs=6)
post = new_object('Post', bm, [galv], root)
bevel(post, 0.002, 2, angle=35)
smooth(post, 40)
smart_uv(post, 0.6)
post.location = (2, 0, 0)

# Put whole signs together from the pieces, one model per size, so a sign is a
# plain model in Godot: wall signs centred on the origin with their back at Y = 0,
# and a sign on a post standing on the origin.
post.location = (0, 0, 0)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, 'wall_sign.blend'), compress=True)
POST_H = 1.1
SIGNS = [('wall_sign_small', 0.6, 0.3, False), ('wall_sign', 1.0, 0.45, False),
         ('wall_sign_large', 1.6, 0.6, False), ('sign_post', 1.0, 0.45, True)]


def assemble(name, w, h, on_post):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, 'wall_sign.blend'))
    src = {n: bpy.data.objects[n] for n in ('Panel', 'EdgeH', 'EdgeV', 'Corner', 'Post', 'Screw')}
    cz = POST_H + h / 2 if on_post else 0.0
    cy = 0.0 if on_post else -T / 2
    made = []

    def place(ob, loc, scl=(1, 1, 1)):
        o = ob.copy(); o.data = ob.data.copy(); o.parent = None
        bpy.context.scene.collection.objects.link(o)
        o.location = loc; o.scale = scl
        made.append(o)
        for ch in ob.children:
            c = ch.copy(); c.data = ch.data.copy(); c.parent = None
            bpy.context.scene.collection.objects.link(c)
            c.matrix_world = o.matrix_world @ ch.matrix_parent_inverse @ ch.matrix_basis
            made.append(c)

    place(src['Panel'], (0, cy, cz), (w - 2 * E, 1, h - 2 * E))
    for sz in (1, -1):
        place(src['EdgeH'], (0, cy, cz + sz * (h / 2 - E)), (w - 2 * E, 1, sz))
    for sx in (1, -1):
        place(src['EdgeV'], (sx * (w / 2 - E), cy, cz), (sx, 1, h - 2 * E))
    for sx in (1, -1):
        for sz in (1, -1):
            place(src['Corner'], (sx * (w / 2 - E), cy, cz + sz * (h / 2 - E)), (sx, 1, sz))
    if on_post:
        place(src['Post'], (0, T / 2 + 0.035, 0), (1, 1, (POST_H + h / 2) / POST_H))
    bpy.context.view_layer.update()
    for o in src.values():
        bpy.data.objects.remove(o)
    for o in bpy.data.objects:
        if o.type == 'EMPTY':
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action='DESELECT')
    for o in made:
        o.select_set(True)
    bpy.context.view_layer.objects.active = made[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    # Mirrored copies come out inside out; turn their faces the right way.
    for o in made:
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(o.data); bm.free()
    bpy.ops.object.join()
    made[0].name = 'Board'
    export(name, keep_blend=False)


for args in SIGNS:
    assemble(*args)
