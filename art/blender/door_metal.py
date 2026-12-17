"""Steel sliding door / gate: a welded frame of square tube, a recessed sheet with
pressed ribs, a diamond-plate kick panel and a pull handle on both faces.
Run with: blender -b --factory-startup --python door_metal.py -- <name> <width> <height> <thickness>
The bottom-left corner is the origin, like the Door node. The painted steel is
named Paint so the node's color tints it."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
NAME = args[0] if args else 'door_metal'
W, H, T = (float(a) for a in args[1:4]) if len(args) >= 4 else (2.0, 3.0, 0.2)

reset()
paint = material('PaintSteel', 'metal_dark', color=(0.4, 0.43, 0.46), metallic=0.25, roughness=0.6, use_color_map=False)
plate = material('DiamondPlate', 'diamond_plate', metallic=1.0)
grip = material('Handle', 'metal_brushed', metallic=1.0)
root = empty(NAME)

F = min(0.1, W * 0.05)          # frame tube width
SHEET = T * 0.3                  # sheet thickness
KICK = min(0.4, H * 0.13)        # kick panel height

# Frame: four tubes around the edge
bm = bmesh.new()
add_box(bm, (W, T, F), (W / 2, 0, F / 2))
add_box(bm, (W, T, F), (W / 2, 0, H - F / 2))
add_box(bm, (F, T, H - 2 * F), (F / 2, 0, H / 2))
add_box(bm, (F, T, H - 2 * F), (W - F / 2, 0, H / 2))
# a middle mullion on wide doors
if W > 2.5:
    add_box(bm, (F * 0.8, T * 0.8, H - 2 * F), (W / 2, 0, H / 2))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
frame = new_object('Frame', bm, [paint], root)
bevel(frame, 0.006, 2, angle=30)
smooth(frame, 30)
cube_uv(frame, 1.5)

# Sheet with horizontal pressed ribs on both faces
bm = bmesh.new()
add_box(bm, (W - 2 * F + 0.01, SHEET, H - 2 * F + 0.01), (W / 2, 0, H / 2))
n_ribs = max(2, round((H - KICK - 2 * F) / 0.55))
top_z = H - F
for i in range(1, n_ribs + 1):
    z = KICK + F + (top_z - KICK - F) * i / (n_ribs + 1)
    for s in (1, -1):
        add_box(bm, (W - 2 * F - 0.06, 0.02, 0.07), (W / 2, s * (SHEET / 2 + 0.008), z))
sheet = new_object('Sheet', bm, [paint], root)
bevel(sheet, 0.008, 3, angle=30, profile=0.6)
smooth(sheet, 30)
cube_uv(sheet, 1.5)

# Diamond-plate kick panels, riveted on
bm = bmesh.new()
for s in (1, -1):
    add_box(bm, (W - 2 * F, 0.006, KICK), (W / 2, s * (SHEET / 2 + 0.003), F + KICK / 2))
kick = new_object('KickPlate', bm, [plate], root)
bevel(kick, 0.002, 1, angle=30)
cube_uv(kick, 0.8)
bm = bmesh.new()
n = max(4, round((W - 2 * F) / 0.25))
for s in (1, -1):
    for i in range(n + 1):
        x = F + 0.04 + (W - 2 * F - 0.08) * i / n
        for z in (F + 0.03, F + KICK - 0.03):
            add_cyl(bm, 0.008, 0.008, (x, s * (SHEET / 2 + 0.007), z), axis='Y', segs=10, r2=0.005)
rivets = new_object('Rivets', bm, [grip], root)
smooth(rivets, 60)
cube_uv(rivets, 0.2)

# Pull handles near the right edge: a round bar on two standoffs
bm = bmesh.new()
hx = W - F - 0.12
hz = min(1.05, H * 0.45)
hl = 0.45
for s in (1, -1):
    y0 = s * T / 2
    add_cyl(bm, 0.016, hl, (hx, y0 + s * 0.06, hz), axis='Z', segs=16)
    for dz in (-hl / 2 + 0.04, hl / 2 - 0.04):
        add_cyl(bm, 0.012, 0.07, (hx, y0 + s * 0.03, hz + dz), axis='Y', segs=12)
        add_cyl(bm, 0.028, 0.008, (hx, y0 + s * 0.004, hz + dz), axis='Y', segs=16)
h = new_object('Handle', bm, [grip], root)
bevel(h, 0.003, 2, angle=40)
smooth(h, 50)
smart_uv(h, 0.3)

export(NAME)
preview(NAME, azim=-150, elev=10)
