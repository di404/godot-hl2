"""Machines and fittings for the chapter levels.
Run with one name:  blender -b --factory-startup --python art/blender/machines.py -- conveyor

Blender is Z up and the export turns it to Godot's Y up; Blender -Y becomes Godot +Z.

  lever          A wall-mounted lever in a steel box. The part named Handle turns about Blender X.
                 Back of the box at the origin, the front facing Blender -Y.
  fuse           A ceramic fuse cartridge with brass caps, 0.18 m long along Blender X.
  breaker_box    A grey breaker cabinet, 0.6 x 0.9 m, door open, with an empty fuse holder.
                 Back centre at the origin.
  conveyor       2 m of belt conveyor running along Blender Y, belt top at 0.8 m.
                 The belt surface is a separate part named Belt.
  crusher_frame  The press frame: two columns, a cross beam with the cylinder, and the anvil.
  crusher_head   The press head that moves; its bottom face is at the origin.
  fan            A 3 m duct fan in a ring housing; the part named Blades turns about Blender Y.
  lift_cage      An open lift cage, 2 x 2 m, floor top at the origin, with a control post.
  crane_beam     A 14 m gantry runway beam along Blender X with end trucks.
  crane_trolley  The trolley that rides the beam, with a motor box and cable drum.
  crane_hook     A hook block with a spreader bar for lifting containers.
  container      A 6 m shipping container with corrugated walls and doors at one end.
  catwalk        2 m of grating walkway along Blender X with railings on both sides.
  tube_light     A twin fluorescent tube fitting; the tubes are named Bulb.
  beacon         A rotating warning beacon: base and an orange dome named Dome.
  pump           A big electric water pump on a skid: motor, pump casing and flanged pipes."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

name = sys.argv[sys.argv.index('--') + 1]
reset()

steel = material('Steel', 'metal_brushed', metallic=1.0)
dark_steel = material('DarkSteel', 'metal_dark', metallic=0.7, roughness=0.6)
paint_grey = material('PaintGrey', 'metal_dark', color=(0.36, 0.38, 0.38), metallic=0.3, roughness=0.6, use_color_map=False)
paint_green = material('PaintGreen', 'metal_dark', color=(0.22, 0.3, 0.24), metallic=0.3, roughness=0.6, use_color_map=False)
paint_yellow = material('PaintYellow', 'metal_dark', color=(0.78, 0.55, 0.06), metallic=0.25, roughness=0.55, use_color_map=False)
paint_blue = material('PaintBlue', 'metal_dark', color=(0.12, 0.2, 0.32), metallic=0.3, roughness=0.6, use_color_map=False)
# Container doors face the low dusk sun; a matte paint keeps them from flaring.
paint_blue_matte = material('PaintBlueMatte', None, color=(0.12, 0.2, 0.32), metallic=0.05, roughness=0.88)
rust = material('Rust', 'metal_dark', metallic=0.5, roughness=0.8)
plate = material('Plate', 'diamond_plate', metallic=0.8)
rubber = material('Rubber', 'metal_dark', color=(0.04, 0.04, 0.04), metallic=0.0, roughness=0.85, use_color_map=False)
black = material('Black', None, color=(0.02, 0.02, 0.02), roughness=0.7)
ceramic = material('Ceramic', None, color=(0.85, 0.82, 0.76), roughness=0.35)
brass = material('Brass', 'metal_polished', color=(0.75, 0.55, 0.25), metallic=1.0, roughness=0.35, use_color_map=False)
glow_tube = material('Tube', None, color=(0.9, 0.95, 1.0), roughness=0.3, emission=(0.9, 0.95, 1.0))
dome_orange = material('DomeOrange', None, color=(0.9, 0.35, 0.05), roughness=0.2, alpha=0.8)
yellow = material('HazardYellow', 'metal_dark', color=(0.85, 0.62, 0.06), metallic=0.2, roughness=0.6, use_color_map=False)
hazard_black = material('HazardBlack', 'metal_dark', color=(0.035, 0.035, 0.03), metallic=0.2, roughness=0.65, use_color_map=False)

root = empty(name)


def part(label, bm, mats, bev=0.004, angle=35, uv=0.6):
    ob = new_object(label, bm, mats, root)
    if bev:
        bevel(ob, bev, 1, angle=angle)
    smooth(ob, angle)
    cube_uv(ob, uv)
    return ob


def tube_between(bm, a, b, r, segs=10):
    """A round bar from point a to point b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    t = bmesh.new()
    bmesh.ops.create_cone(t, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=d.length)
    rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix()
    bmesh.ops.rotate(t, cent=(0, 0, 0), matrix=rot, verts=t.verts)
    bmesh.ops.translate(t, vec=(a + b) * 0.5, verts=t.verts)
    join(bm, t)


def railing(bm, x0, x1, y, h=1.0, posts=2.0):
    """A handrail with a mid rail and posts along X at depth y, from the floor up to h."""
    tube_between(bm, (x0, y, h), (x1, y, h), 0.025)
    tube_between(bm, (x0, y, h * 0.5), (x1, y, h * 0.5), 0.018)
    n = max(int(round((x1 - x0) / posts)), 1)
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        tube_between(bm, (x, y, 0), (x, y, h), 0.025)


def grating(bm, w, d, z, bar=0.03, gap=0.035):
    """A floor grating of flat bars along X and cross rods along Y, top at z."""
    n = int(d / gap)
    for i in range(n + 1):
        y = -d / 2 + d * i / n
        add_box(bm, (w, 0.005, bar), (0, y, z - bar / 2))
    m = int(w / 0.1)
    for i in range(m + 1):
        x = -w / 2 + w * i / m
        add_box(bm, (0.006, d, 0.006), (x, 0, z - 0.004))
    add_box(bm, (w, 0.03, bar * 1.6), (0, -d / 2, z - bar * 0.8))
    add_box(bm, (w, 0.03, bar * 1.6), (0, d / 2, z - bar * 0.8))


if name == 'lever':
    bm = bmesh.new()
    add_box(bm, (0.22, 0.12, 0.36), (0, -0.06, 0))
    box = part('Box', bm, [paint_grey], bev=0.008, uv=0.5)
    bm = bmesh.new()
    add_box(bm, (0.04, 0.01, 0.26), (0, -0.121, 0))           # slot plate
    for z in (0.15, -0.15):
        add_cyl(bm, 0.008, 0.01, (0.08, -0.122, z), axis='Y', segs=8)
        add_cyl(bm, 0.008, 0.01, (-0.08, -0.122, z), axis='Y', segs=8)
    part('Trim', bm, [dark_steel], bev=0.0)
    # The handle: a forked arm from the hinge with a rubber grip, pointing out of the box.
    bm = bmesh.new()
    add_cyl(bm, 0.022, 0.12, (0, 0, 0), axis='X', segs=12)       # hinge barrel
    tube_between(bm, (0.035, 0, 0), (0.035, -0.28, 0), 0.012)
    tube_between(bm, (-0.035, 0, 0), (-0.035, -0.28, 0), 0.012)
    handle = new_object('Handle', bm, [steel], root)
    smooth(handle, 35)
    cube_uv(handle, 0.3)
    bm = bmesh.new()
    add_cyl(bm, 0.022, 0.13, (0, -0.29, 0), axis='X', segs=14)
    grip = new_object('Grip', bm, [paint_yellow], handle)
    smooth(grip, 35)
    handle.location = (0, -0.12, 0)
    # Move the handle mesh so its origin is the hinge, in front of the box.

elif name == 'fuse':
    bm = bmesh.new()
    add_cyl(bm, 0.03, 0.12, (0, 0, 0), axis='X', segs=18)
    part('Body', bm, [ceramic], bev=0.003)
    bm = bmesh.new()
    for x in (-0.07, 0.07):
        add_cyl(bm, 0.033, 0.03, (x, 0, 0), axis='X', segs=18)
        add_box(bm, (0.03, 0.012, 0.05), (x * 1.25, 0, 0))
    part('Caps', bm, [brass], bev=0.002)
    bm = bmesh.new()
    add_box(bm, (0.05, 0.002, 0.02), (0, -0.0305, 0))
    new_object('Label', bm, [paint_yellow], root)

elif name == 'breaker_box':
    W, H, D = 0.6, 0.9, 0.22
    bm = bmesh.new()
    # An open-fronted cabinet: back, sides, top and bottom.
    add_box(bm, (W, 0.02, H), (0, -0.01, 0))
    add_box(bm, (0.02, D, H), (-W / 2 + 0.01, -D / 2, 0))
    add_box(bm, (0.02, D, H), (W / 2 - 0.01, -D / 2, 0))
    add_box(bm, (W, D, 0.02), (0, -D / 2, H / 2 - 0.01))
    add_box(bm, (W, D, 0.02), (0, -D / 2, -H / 2 + 0.01))
    part('Cabinet', bm, [paint_grey], bev=0.004)
    # The door, swung open to the left.
    bm = bmesh.new()
    add_box(bm, (0.018, W - 0.02, H - 0.02), (-W / 2 - 0.01, -D - (W - 0.02) / 2, 0))
    part('Door', bm, [paint_grey], bev=0.004)
    # A row of breakers, the main switch, and the empty fuse holder with its two clips.
    bm = bmesh.new()
    for i in range(6):
        add_box(bm, (0.05, 0.07, 0.1), (-0.2 + i * 0.06, -0.06, 0.28))
    add_box(bm, (0.42, 0.03, 0.04), (0, -0.03, 0.18))
    add_box(bm, (0.3, 0.05, 0.12), (0, -0.045, -0.02))
    part('Breakers', bm, [black], bev=0.003)
    bm = bmesh.new()
    for x in (-0.07, 0.07):
        add_box(bm, (0.015, 0.05, 0.06), (x, -0.095, -0.02))
    for i in range(6):
        add_box(bm, (0.012, 0.03, 0.03), (-0.2 + i * 0.06, -0.1, 0.3))
    part('Clips', bm, [brass], bev=0.002)
    bm = bmesh.new()
    tri = [bm.verts.new((x, -0.072, z)) for x, z in ((-0.06, -0.2), (0.06, -0.2), (0.0, -0.1))]
    bm.faces.new(tri)
    for f in bm.faces:
        f.normal_update()
        if f.normal.y > 0:
            f.normal_flip()
    new_object('Sign', bm, [yellow], root)

elif name == 'conveyor':
    L, W, TOP = 2.0, 0.9, 0.8
    bm = bmesh.new()
    for x in (-W / 2 - 0.04, W / 2 + 0.04):
        add_box(bm, (0.06, L, 0.16), (x, 0, TOP - 0.06))            # side rails
        for y in (-L / 2 + 0.15, L / 2 - 0.15):
            add_box(bm, (0.06, 0.06, TOP - 0.14), (x, y, (TOP - 0.14) / 2))   # legs
            add_box(bm, (0.14, 0.14, 0.01), (x, y, 0.005))
    for y in (-L / 2 + 0.15, L / 2 - 0.15):
        add_box(bm, (W + 0.08, 0.04, 0.04), (0, y, 0.25))            # cross braces
    part('Frame', bm, [paint_green], bev=0.006, uv=1.0)
    bm = bmesh.new()
    n = 9
    for i in range(n):
        y = -L / 2 + 0.1 + (L - 0.2) * i / (n - 1)
        add_cyl(bm, 0.045, W, (0, y, TOP - 0.05), axis='X', segs=14)
    part('Rollers', bm, [steel], bev=0.0)
    # The belt: a flat loop wrapped over the rollers.
    bm = bmesh.new()
    add_box(bm, (W - 0.02, L, 0.012), (0, 0, TOP + 0.0))
    add_box(bm, (W - 0.02, L, 0.012), (0, 0, TOP - 0.11))
    belt = new_object('Belt', bm, [rubber], root)
    flat(belt)
    cube_uv(belt, 1.0)
    bm = bmesh.new()
    add_box(bm, (0.25, 0.3, 0.25), (W / 2 + 0.2, -L / 2 + 0.25, TOP - 0.2))
    add_cyl(bm, 0.09, 0.2, (W / 2 + 0.2, -L / 2 + 0.25, TOP - 0.2), axis='X', segs=16)
    part('Motor', bm, [paint_blue], bev=0.006)

elif name == 'crusher_frame':
    H, SPAN = 4.2, 2.4
    bm = bmesh.new()
    for x in (-SPAN / 2, SPAN / 2):
        add_box(bm, (0.35, 0.5, H), (x, 0, H / 2))
    add_box(bm, (SPAN + 0.35, 0.6, 0.5), (0, 0, H - 0.25))
    part('Frame', bm, [paint_yellow], bev=0.01, uv=1.5)
    bm = bmesh.new()
    add_box(bm, (SPAN - 0.35, 1.2, 0.5), (0, 0, 0.25))                  # anvil
    part('Anvil', bm, [rust], bev=0.01, uv=1.0)
    bm = bmesh.new()
    add_cyl(bm, 0.3, 1.0, (0, 0, H + 0.4), axis='Z', segs=20)          # hydraulic cylinder
    add_cyl(bm, 0.36, 0.08, (0, 0, H + 0.92), axis='Z', segs=20)
    tube_between(bm, (0.3, 0, H + 0.7), (0.9, 0, H + 0.7), 0.04)
    tube_between(bm, (0.9, 0, H + 0.7), (SPAN / 2, 0, H - 0.4), 0.04)
    part('Cylinder', bm, [dark_steel], bev=0.006)
    bm = bmesh.new()
    # Hazard bands on the columns.
    for x in (-SPAN / 2, SPAN / 2):
        add_box(bm, (0.37, 0.52, 0.3), (x, 0, 1.0))
    bands = new_object('Bands', bm, [yellow, hazard_black], root)
    for p in bands.data.polygons:
        c = p.center
        p.material_index = int((c.x + c.z) * 6) % 2
    flat(bands)

elif name == 'crusher_head':
    bm = bmesh.new()
    add_box(bm, (1.9, 1.0, 0.45), (0, 0, 0.225))
    part('Head', bm, [rust], bev=0.012, uv=1.0)
    bm = bmesh.new()
    add_cyl(bm, 0.14, 3.0, (0, 0, 0.45 + 1.5), axis='Z', segs=16)       # piston rod
    part('Rod', bm, [steel], bev=0.0)
    bm = bmesh.new()
    for x in (-0.8, -0.4, 0.0, 0.4, 0.8):
        add_box(bm, (0.08, 1.02, 0.06), (x, 0, 0.03))
    part('Teeth', bm, [dark_steel], bev=0.004)

elif name == 'fan':
    R = 1.5
    bm = bmesh.new()
    ring = bmesh.new()
    bmesh.ops.create_cone(ring, cap_ends=False, segments=48, radius1=R + 0.1, radius2=R + 0.1, depth=0.6)
    bmesh.ops.rotate(ring, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'X'), verts=ring.verts)
    join(bm, ring)
    housing = new_object('Housing', bm, [paint_grey], root)
    sol = housing.modifiers.new('Solid', 'SOLIDIFY')
    sol.thickness = 0.08
    apply_mods(housing)
    smooth(housing, 40)
    cube_uv(housing, 1.0)
    bm = bmesh.new()
    # Struts holding the motor in the middle, and a guard grille in front.
    for a in (90, 210, 330):
        r = math.radians(a)
        tube_between(bm, (0, -0.25, 0), (math.cos(r) * (R + 0.08), -0.25, math.sin(r) * (R + 0.08)), 0.04)
    add_cyl(bm, 0.35, 0.6, (0, -0.1, 0), axis='Y', segs=20)
    for i in range(1, 6):
        rr = R * i / 5.4
        t = bmesh.new()
        bmesh.ops.create_cone(t, cap_ends=False, segments=40, radius1=rr, radius2=rr, depth=0.02)
        bmesh.ops.rotate(t, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'X'), verts=t.verts)
        bmesh.ops.translate(t, vec=(0, -0.32, 0), verts=t.verts)
        join(bm, t)
    part('Motor', bm, [dark_steel], bev=0.0)
    # Blades: five twisted paddles round a hub, turning about Y.
    bm = bmesh.new()
    add_cyl(bm, 0.22, 0.3, (0, 0.15, 0), axis='Y', segs=20)
    for k in range(5):
        b = bmesh.new()
        add_box(b, (0.36, 0.03, R - 0.3), (0, 0, (R - 0.3) / 2 + 0.2))
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(25), 3, 'Z'), verts=b.verts)
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(72 * k), 3, 'Y'), verts=b.verts)
        bmesh.ops.translate(b, vec=(0, 0.15, 0), verts=b.verts)
        join(bm, b)
    blades = new_object('Blades', bm, [steel], root)
    smooth(blades, 35)
    cube_uv(blades, 0.8)

elif name == 'lift_cage':
    S, H = 2.0, 2.4
    bm = bmesh.new()
    add_box(bm, (S, S, 0.12), (0, 0, -0.06))
    part('Floor', bm, [plate], bev=0.004, uv=1.0)
    bm = bmesh.new()
    for x in (-S / 2, S / 2):
        for y in (-S / 2, S / 2):
            add_box(bm, (0.07, 0.07, H), (x, y, H / 2))
    for z in (H,):
        add_box(bm, (S, 0.07, 0.07), (0, -S / 2, z))
        add_box(bm, (S, 0.07, 0.07), (0, S / 2, z))
        add_box(bm, (0.07, S, 0.07), (-S / 2, 0, z))
        add_box(bm, (0.07, S, 0.07), (S / 2, 0, z))
    # Side and back railings; the front (Blender -Y) stays open.
    for z in (0.5, 1.0):
        add_box(bm, (0.04, S, 0.04), (-S / 2, 0, z))
        add_box(bm, (0.04, S, 0.04), (S / 2, 0, z))
        add_box(bm, (S, 0.04, 0.04), (0, S / 2, z))
    add_box(bm, (S, S, 0.06), (0, 0, H + 0.05))
    part('Cage', bm, [paint_yellow], bev=0.004, uv=1.0)
    bm = bmesh.new()
    add_box(bm, (0.12, 0.12, 1.1), (S / 2 - 0.15, -S / 2 + 0.2, 0.55))
    add_box(bm, (0.22, 0.1, 0.3), (S / 2 - 0.15, -S / 2 + 0.2, 1.2))
    part('Post', bm, [paint_grey], bev=0.004)

elif name == 'crane_beam':
    L = 14.0
    bm = bmesh.new()
    # An I-beam: two flanges and a web.
    add_box(bm, (L, 0.5, 0.05), (0, 0, 0.6))
    add_box(bm, (L, 0.5, 0.05), (0, 0, 0.0))
    add_box(bm, (L, 0.04, 0.6), (0, 0, 0.3))
    for x in (-L / 2 + 0.3, L / 2 - 0.3):
        add_box(bm, (0.6, 1.6, 0.5), (x, 0, 0.9))                       # end trucks
    part('Beam', bm, [paint_yellow], bev=0.006, uv=2.0)
    bm = bmesh.new()
    for x in (-L / 2 + 0.3, L / 2 - 0.3):
        for y in (-0.6, 0.6):
            add_cyl(bm, 0.18, 0.12, (x, y, 0.75), axis='Y', segs=16)
    part('Wheels', bm, [dark_steel], bev=0.0)

elif name == 'crane_trolley':
    bm = bmesh.new()
    add_box(bm, (1.2, 0.9, 0.35), (0, 0, -0.25))
    add_box(bm, (0.5, 0.5, 0.4), (0.4, 0, 0.1))                          # motor box on top
    part('Body', bm, [paint_yellow], bev=0.008)
    bm = bmesh.new()
    add_cyl(bm, 0.22, 0.7, (-0.15, 0, -0.55), axis='Y', segs=20)           # cable drum
    for x in (-0.45, 0.45):
        for y in (-0.42, 0.42):
            add_cyl(bm, 0.09, 0.06, (x, y, 0.08), axis='Y', segs=12)
    part('Drum', bm, [dark_steel], bev=0.0)

elif name == 'crane_hook':
    bm = bmesh.new()
    add_box(bm, (0.5, 0.25, 0.5), (0, 0, 0.6))                            # hook block
    add_box(bm, (2.6, 0.2, 0.2), (0, 0, 0.2))                             # spreader bar
    part('Block', bm, [paint_yellow], bev=0.006)
    bm = bmesh.new()
    for x in (-1.2, 1.2):
        tube_between(bm, (x, 0, 0.1), (x, 0, -0.15), 0.025)
    tube_between(bm, (0, 0, 0.85), (0, 0, 6.0), 0.02)                    # cable up to the trolley
    part('Cables', bm, [dark_steel], bev=0.0)

elif name == 'container':
    L, W, H = 6.0, 2.4, 2.6
    bm = bmesh.new()
    # Corrugated long walls: a zig-zag profile extruded up.
    for side in (-1, 1):
        pts = []
        n = 40
        for i in range(n + 1):
            x = -L / 2 + L * i / n
            pts.append((x, side * (W / 2 - (0.04 if i % 2 else 0.0))))
        b = bmesh.new()
        lo = [b.verts.new((x, y, 0.15)) for x, y in pts]
        hi = [b.verts.new((x, y, H - 0.15)) for x, y in pts]
        for i in range(len(pts) - 1):
            b.faces.new((lo[i], lo[i + 1], hi[i + 1], hi[i]))
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        join(bm, b)
    add_box(bm, (L, W, 0.04), (0, 0, H - 0.02))                           # roof
    add_box(bm, (0.04, W, H - 0.3), (-L / 2 + 0.02, 0, H / 2))           # front wall
    walls = new_object('Walls', bm, [rust], root)
    sol = walls.modifiers.new('Solid', 'SOLIDIFY')
    sol.thickness = 0.03
    apply_mods(walls)
    flat(walls)
    cube_uv(walls, 2.0)
    bm = bmesh.new()
    # The steel frame: bottom and top rails and corner posts with castings.
    for y in (-W / 2, W / 2):
        add_box(bm, (L, 0.15, 0.15), (0, y, 0.075))
        add_box(bm, (L, 0.12, 0.12), (0, y, H - 0.06))
    for x in (-L / 2, L / 2):
        for y in (-W / 2, W / 2):
            add_box(bm, (0.16, 0.16, H), (x, y, H / 2))
            add_box(bm, (0.2, 0.2, 0.16), (x, y, 0.08))
            add_box(bm, (0.2, 0.2, 0.16), (x, y, H - 0.08))
    for x in (-L / 2, L / 2):
        add_box(bm, (0.15, W, 0.15), (x, 0, 0.075))
        add_box(bm, (0.15, W, 0.15), (x, 0, H - 0.075))
    add_box(bm, (L, W, 0.06), (0, 0, 0.12))
    part('Frame', bm, [paint_blue_matte], bev=0.008, uv=2.0)
    bm = bmesh.new()
    # Two doors at the +X end with locking bars.
    add_box(bm, (0.05, W - 0.2, H - 0.3), (L / 2 + 0.02, 0, H / 2))
    part('Doors', bm, [paint_blue_matte], bev=0.004, uv=2.0)
    bm = bmesh.new()
    for y in (-0.8, -0.35, 0.35, 0.8):
        tube_between(bm, (L / 2 + 0.07, y, 0.2), (L / 2 + 0.07, y, H - 0.2), 0.022)
    part('Bars', bm, [paint_blue_matte], bev=0.0)

elif name == 'catwalk':
    L, W = 2.0, 1.2
    bm = bmesh.new()
    b = bmesh.new()
    grating(b, L, W, 0.0)
    bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(0), 3, 'Z'), verts=b.verts)
    join(bm, b)
    bmesh.ops.translate(bm, vec=(L / 2, 0, 0), verts=bm.verts)
    part('Grating', bm, [dark_steel], bev=0.0)
    bm = bmesh.new()
    for y in (-W / 2, W / 2):
        add_box(bm, (L, 0.06, 0.12), (L / 2, y, -0.06))
    part('Stringers', bm, [rust], bev=0.004, uv=1.0)
    bm = bmesh.new()
    railing(bm, 0.0, L, -W / 2 + 0.03)
    railing(bm, 0.0, L, W / 2 - 0.03)
    add_box(bm, (L, 0.01, 0.1), (L / 2, -W / 2 + 0.03, 0.05))
    add_box(bm, (L, 0.01, 0.1), (L / 2, W / 2 - 0.03, 0.05))
    part('Rails', bm, [paint_yellow], bev=0.0)

elif name == 'tube_light':
    bm = bmesh.new()
    add_box(bm, (1.3, 0.22, 0.06), (0, 0, 0.03))
    for x in (-0.62, 0.62):
        add_box(bm, (0.04, 0.2, 0.08), (x, 0, -0.03))
    part('Fitting', bm, [paint_grey], bev=0.004)
    bm = bmesh.new()
    for y in (-0.05, 0.05):
        add_cyl(bm, 0.016, 1.2, (0, y, -0.04), axis='X', segs=12)
    bulb = new_object('Bulb', bm, [glow_tube], root)
    smooth(bulb, 40)
    bm = bmesh.new()
    for x in (-0.5, 0.5):
        tube_between(bm, (x, 0, 0.06), (x, 0, 0.6), 0.004, segs=6)
    part('Chains', bm, [dark_steel], bev=0.0)

elif name == 'beacon':
    bm = bmesh.new()
    add_cyl(bm, 0.1, 0.06, (0, 0, 0.03), axis='Z', segs=20)
    add_box(bm, (0.16, 0.1, 0.02), (0, 0, 0.01))
    part('Base', bm, [black], bev=0.003)
    bm = bmesh.new()
    add_cyl(bm, 0.085, 0.14, (0, 0, 0.13), axis='Z', segs=24, r2=0.07)
    dome = new_object('Dome', bm, [dome_orange], root)
    subsurf(dome, 1)
    smooth(dome, 60)
    bm = bmesh.new()
    for a in range(0, 360, 60):
        r = math.radians(a)
        tube_between(bm, (math.cos(r) * 0.088, math.sin(r) * 0.088, 0.06), (math.cos(r) * 0.074, math.sin(r) * 0.074, 0.2), 0.004, segs=5)
    part('Cage', bm, [black], bev=0.0)

elif name == 'pump':
    bm = bmesh.new()
    add_box(bm, (2.4, 1.0, 0.15), (0, 0, 0.075))                          # skid
    part('Skid', bm, [rust], bev=0.008, uv=1.0)
    bm = bmesh.new()
    add_cyl(bm, 0.38, 1.0, (-0.5, 0, 0.6), axis='X', segs=28)             # motor
    for i in range(12):
        b = bmesh.new()
        add_box(b, (0.9, 0.03, 0.06), (0, 0, 0.39))
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(30 * i), 3, 'X'), verts=b.verts)
        bmesh.ops.translate(b, vec=(-0.5, 0, 0.6), verts=b.verts)
        join(bm, b)
    add_box(bm, (0.9, 0.7, 0.2), (-0.5, 0, 0.25))
    part('Motor', bm, [paint_blue], bev=0.006, uv=1.0)
    bm = bmesh.new()
    add_cyl(bm, 0.45, 0.5, (0.45, 0, 0.6), axis='X', segs=28)             # volute casing
    add_cyl(bm, 0.18, 0.6, (0.45, 0, 1.2), axis='Z', segs=18)              # outlet up
    add_cyl(bm, 0.18, 0.6, (1.0, 0, 0.6), axis='X', segs=18)               # inlet
    add_cyl(bm, 0.27, 0.05, (0.45, 0, 1.48), axis='Z', segs=18)
    add_cyl(bm, 0.27, 0.05, (1.28, 0, 0.6), axis='X', segs=18)
    add_box(bm, (0.5, 0.6, 0.25), (0.45, 0, 0.22))
    part('Casing', bm, [paint_green], bev=0.006, uv=1.0)
    bm = bmesh.new()
    add_cyl(bm, 0.07, 0.3, (0.0, 0, 0.6), axis='X', segs=12)              # coupling
    part('Coupling', bm, [steel], bev=0.0)

export(name)
if '--preview' in sys.argv:
    preview(name, azim=-145, elev=20)
