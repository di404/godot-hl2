"""Industrial pendant lamp: an enamelled steel shade with a rolled rim, a bakelite
socket, a glass bulb and a braided cord. The bulb's centre is the origin, which is
where the Lamp node puts its light. Parts the game uses:
  Bulb  - its material is swapped for a glowing one when the lamp is on
  Shade - the enamel is Paint so the node can tint it
  Cord  - 1 m long, centred on its origin, stretched by the node to the ceiling"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

reset()
enamel = material('PaintEnamel', None, color=(0.16, 0.26, 0.2), metallic=0.0, roughness=0.3)
inner = material('ShadeInside', None, color=(0.92, 0.92, 0.88), roughness=0.4)
bakelite = material('Socket', None, color=(0.05, 0.04, 0.035), roughness=0.35)
glass = material('Bulb', None, color=(0.95, 0.92, 0.85), roughness=0.05, alpha=0.6)
cloth = material('Cord', None, color=(0.08, 0.07, 0.06), roughness=0.8)
brass = material('Brass', 'metal_polished', color=(0.85, 0.65, 0.35), metallic=1.0, roughness=0.35, use_color_map=False)
root = empty('Lamp')

# Shade: a lathe profile (radius, height above the bulb centre), with thickness
prof = [(0.03, 0.17), (0.05, 0.158), (0.085, 0.125), (0.13, 0.075), (0.168, 0.028), (0.195, -0.003), (0.21, -0.02)]
bm = bmesh.new()
segs = 48
rings = []
for r, z in prof:
    rings.append([bm.verts.new((math.cos(i * math.tau / segs) * r, math.sin(i * math.tau / segs) * r, z)) for i in range(segs)])
for k in range(len(rings) - 1):
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
shade = new_object('Shade', bm, [inner, enamel], root)
mod = shade.modifiers.new('Thick', 'SOLIDIFY'); mod.thickness = 0.004; mod.material_offset = 1; mod.use_rim = True
apply_mods(shade)
# rolled rim
bm = bmesh.new(); bm.from_mesh(shade.data)
b = bmesh.new()
bmesh.ops.create_circle(b, cap_ends=False, segments=48, radius=0.212)
bmesh.ops.translate(b, vec=(0, 0, -0.02), verts=b.verts)
join(bm, b)
bm.to_mesh(shade.data); bm.free()
smooth(shade, 50)
cube_uv(shade, 0.5)
bm = bmesh.new()
add_cyl(bm, 0.007, 0.214 * math.tau, (0, 0, 0), axis='X', segs=8)
rim = new_object('ShadeRim', bm, [enamel], root)
# bend the straight tube round into the rim
for v in rim.data.vertices:
    a = (v.co.x / 0.214)
    r = 0.214 + v.co.z
    v.co = Vector((math.cos(a) * r, math.sin(a) * r, -0.02 + v.co.y))
smooth(rim, 60)
rim.parent = shade

# Socket: ribbed bakelite cylinder with a brass collar and the cord grip on top
bm = bmesh.new()
add_cyl(bm, 0.028, 0.07, (0, 0, 0.115), axis='Z', segs=20)
add_cyl(bm, 0.02, 0.04, (0, 0, 0.17), axis='Z', segs=16, r2=0.012)
sock = new_object('Socket', bm, [bakelite], root)
bevel(sock, 0.003, 2, angle=35)
smooth(sock, 40)
smart_uv(sock, 0.2)
bm = bmesh.new()
add_cyl(bm, 0.03, 0.012, (0, 0, 0.083), axis='Z', segs=24)
add_cyl(bm, 0.016, 0.016, (0, 0, 0.195), axis='Z', segs=6)
collar = new_object('Collar', bm, [brass], root)
bevel(collar, 0.0015, 1, angle=35)
smooth(collar, 40)
smart_uv(collar, 0.2)

# Bulb: pear shape with its screw base
prof = [(0.0, -0.075), (0.03, -0.07), (0.052, -0.05), (0.06, -0.02), (0.058, 0.005), (0.045, 0.03), (0.028, 0.05), (0.022, 0.06)]
bm = bmesh.new()
segs = 32
rings = []
for r, z in prof:
    rings.append([bm.verts.new((math.cos(i * math.tau / segs) * r, math.sin(i * math.tau / segs) * r, z)) for i in range(segs)])
for k in range(len(rings) - 1):
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
bulb = new_object('Bulb', bm, [glass], root)
smooth(bulb, 80)
smart_uv(bulb, 0.2)
bm = bmesh.new()
for i in range(4):
    add_cyl(bm, 0.022 if i % 2 == 0 else 0.019, 0.006, (0, 0, 0.063 + i * 0.006), axis='Z', segs=16)
screw = new_object('BulbBase', bm, [brass], bulb)
smooth(screw, 50)

# Cord: a 1 m braided cable centred on its origin
bm = bmesh.new()
segs, rs, steps = 8, 8, 200
rows = []
for i in range(steps + 1):
    z = -0.5 + i / steps
    ring = []
    for j in range(rs):
        b = j * math.tau / rs
        r = 0.007 + 0.0007 * math.cos(b * 2 + z * 600)   # braid ripple
        ring.append(bm.verts.new((math.cos(b) * r, math.sin(b) * r, z)))
    rows.append(ring)
for i in range(steps):
    for j in range(rs):
        bm.faces.new((rows[i][j], rows[i][(j + 1) % rs], rows[i + 1][(j + 1) % rs], rows[i + 1][j]))
cord = new_object('Cord', bm, [cloth], root)
smooth(cord, 80)
cube_uv(cord, 0.1)
cord.location = (0, 0, 0.7)

export('lamp')
cord.hide_render = True
preview('lamp', azim=30, elev=-10, target=Vector((0, 0, 0.05)), fit=0.9)
