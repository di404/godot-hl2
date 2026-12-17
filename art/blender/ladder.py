"""Steel wall ladder parts. The Ladder node stacks them to its height and width:
Rail (a 1 m piece of C-channel, stretched to the ladder's height), Rung (a 0.6 m
grip bar, stretched to its width), Foot (rubber foot) and Bracket (wall clamp at
the top). Rails sit 0.04 m in front of the node, which is Blender +Y here."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

reset()
steel = material('PaintSteel', 'metal_dark', color=(0.62, 0.6, 0.55), metallic=0.3, roughness=0.55, use_color_map=False)
grip = material('Grip', 'metal_brushed', metallic=1.0, roughness=0.4)
rubber = material('Rubber', None, color=(0.04, 0.04, 0.04), roughness=0.85)
root = empty('Ladder')

# Rail: C-channel, open side facing inwards (towards x = 0); built for the right rail
bm = bmesh.new()
w, d, t = 0.05, 0.05, 0.005
pts = [(-d / 2, 0), (d / 2, 0), (d / 2, w), (d / 2 - t, w), (d / 2 - t, t), (-d / 2 + t, t), (-d / 2 + t, w), (-d / 2, w)]
b = bmesh.new()
a = [b.verts.new((-w / 2 + x, y, 0.0)) for y, x in pts]
c = [b.verts.new((-w / 2 + x, y, 1.0)) for y, x in pts]
n = len(pts)
for i in range(n):
    j = (i + 1) % n
    b.faces.new((a[i], a[j], c[j], c[i]))
b.faces.new(list(reversed(a))); b.faces.new(c)
bmesh.ops.recalc_face_normals(b, faces=b.faces)
join(bm, b)
rail = new_object('Rail', bm, [steel], root)
bevel(rail, 0.0012, 1, angle=30)
smooth(rail, 30)
cube_uv(rail, 1.0)

# Rung: a round bar with flats pressed into the top for grip, and a weld at each end
bm = bmesh.new()
add_cyl(bm, 0.016, 0.6, (0, 0, 0), axis='X', segs=14)
for x in (-0.3 + 0.012, 0.3 - 0.012):
    add_cyl(bm, 0.022, 0.012, (x, 0, 0), axis='X', segs=14)
rung = new_object('Rung', bm, [grip], root)
bevel(rung, 0.002, 1, angle=40)
smooth(rung, 50)
smart_uv(rung, 0.3)
rung.location = (0, 0.04, 0.3)

# Foot: rubber shoe that the rail bottom stands in
bm = bmesh.new()
add_box(bm, (0.075, 0.075, 0.05), (0, 0, 0.025))
foot = new_object('Foot', bm, [rubber], root)
bevel(foot, 0.008, 3, angle=40)
smooth(foot, 40)
cube_uv(foot, 0.3)
foot.location = (0.3, 0.04, 0)

# Bracket: a bent plate clamping the rail to the wall, with two bolts
bm = bmesh.new()
add_box(bm, (0.07, 0.04, 0.06), (0, -0.02, 0))
add_box(bm, (0.12, 0.006, 0.08), (0, -0.04, 0))
for dx in (-0.045, 0.045):
    add_cyl(bm, 0.009, 0.01, (dx, -0.032, 0), axis='Y', segs=6)
br = new_object('Bracket', bm, [grip], root)
bevel(br, 0.002, 1, angle=30)
smooth(br, 30)
cube_uv(br, 0.3)
br.location = (0.3, 0.04, 2.8)

# Show a full ladder in the preview only
prev = []
for x in (-0.3, 0.3):
    r = rail.copy(); r.data = rail.data; r.parent = None
    bpy.context.scene.collection.objects.link(r); prev.append(r)
    r.location = (x, 0.04, 0); r.scale = (1, 1, 3)
    if x < 0: r.scale.x = -1
for i in range(9):
    o = rung.copy(); bpy.context.scene.collection.objects.link(o); o.location.z = 0.3 + i * 0.3; prev.append(o)
preview('ladder', azim=-150, elev=15)
for o in prev:
    bpy.data.objects.remove(o)
export('ladder')
