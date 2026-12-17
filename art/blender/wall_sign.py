"""Painted steel sign, cut into nine pieces so the WallSign node can size it to
any text without stretching the rounded corners: Corner (one rounded corner with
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

# Preview: put one sign together the way the node does
prev = []
def place(src, loc, scl=(1, 1, 1), rotz=0):
    o = src.copy(); o.data = src.data; o.parent = None
    bpy.context.scene.collection.objects.link(o)
    o.location = loc; o.scale = scl; o.rotation_euler = (0, rotz, 0)
    prev.append(o)
    for ch in src.children:
        c = ch.copy(); c.parent = o; bpy.context.scene.collection.objects.link(c); prev.append(c)
    return o
w, h = 0.9, 0.4
cx, cz = 0, 1.5
place(panel, (cx, 0, cz), (w - 2 * E, 1, h - 2 * E))
for sz in (1, -1):
    place(eh, (cx, 0, cz + sz * (h / 2 - E)), (w - 2 * E, 1, sz))
for sx in (1, -1):
    place(ev, (cx + sx * (w / 2 - E), 0, cz), (sx, 1, h - 2 * E))
for sx in (1, -1):
    for sz in (1, -1):
        place(corner, (cx + sx * (w / 2 - E), 0, cz + sz * (h / 2 - E)), (sx, 1, sz))
place(post, (cx, 0.05, 0))
for o in (panel, eh, ev, corner, post, screw):
    o.hide_render = True
preview('wall_sign', azim=-160, elev=10, target=Vector((0, 0, 1.5)), fit=1.4)
for o in (panel, eh, ev, corner, post, screw):
    o.hide_render = False
for o in prev:
    bpy.data.objects.remove(o)
post.location = (0, 0, 0)
export('wall_sign')
