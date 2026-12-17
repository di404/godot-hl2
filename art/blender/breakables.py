"""Breakable panels, each centred on its origin like the BreakablePanel node:
  window_glass  2.8 x 1.4 x 0.05  wired safety glass in a thin rubber gasket
  boards        1.7 x 2.2 x 0.08  rough planks nailed across an opening
  cracked_wall  2.0 x 2.4 x 0.3   a cracked concrete slab, broken in Blender with Cell Fracture
  metal_sheet   2.0 x 2.0 x 0.04  a thin painted steel sheet with pressed ribs, riveted to a flat-bar frame
Run with: blender -b --factory-startup --python breakables.py -- <name>"""
import sys, os, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

NAME = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else 'window_glass'
reset()
random.seed(5)

if NAME == 'window_glass':
    W, H, T = 2.8, 1.4, 0.05
    glass = material('PaintGlass', None, color=(0.7, 0.82, 0.85), roughness=0.08, alpha=0.3)
    wire = material('Wire', None, color=(0.25, 0.25, 0.25), metallic=1.0, roughness=0.4)
    gasket = material('Gasket', None, color=(0.03, 0.03, 0.03), roughness=0.8)
    root = empty('WindowGlass')
    bm = bmesh.new()
    add_box(bm, (W - 0.02, 0.008, H - 0.02), (0, 0, 0))
    pane = new_object('Pane', bm, [glass], root)
    cube_uv(pane, 1.0)
    # the wire mesh cast inside the glass, 25 mm squares, slightly wavy
    bm = bmesh.new()
    step = 0.025
    nx, nz = int((W - 0.04) / step), int((H - 0.04) / step)
    for i in range(nx + 1):
        x = -(W - 0.04) / 2 + i * step
        add_box(bm, (0.0007, 0.0007, H - 0.04), (x, 0.0006 * math.sin(i), 0))
    for j in range(nz + 1):
        z = -(H - 0.04) / 2 + j * step
        add_box(bm, (W - 0.04, 0.0007, 0.0007), (0, -0.0006 * math.sin(j), z))
    w = new_object('WireMesh', bm, [wire], root)
    cube_uv(w, 0.2)
    # rubber gasket round the edge
    bm = bmesh.new()
    g = 0.022
    add_box(bm, (W, T * 0.5, g), (0, 0, H / 2 - g / 2))
    add_box(bm, (W, T * 0.5, g), (0, 0, -H / 2 + g / 2))
    add_box(bm, (g, T * 0.5, H - 2 * g), (W / 2 - g / 2, 0, 0))
    add_box(bm, (g, T * 0.5, H - 2 * g), (-W / 2 + g / 2, 0, 0))
    gk = new_object('Gasket', bm, [gasket], root)
    bevel(gk, 0.004, 2, angle=30)
    smooth(gk, 30)
    cube_uv(gk, 0.5)
    export(NAME)
    preview(NAME, azim=-150, elev=10)

elif NAME == 'boards':
    W, H, T = 1.7, 2.2, 0.08
    wood = material('Wood', 'wood_planks', roughness=0.8)
    nail_m = material('Nail', 'metal_dark', metallic=1.0, roughness=0.6)
    root = empty('Boards')
    boards = []
    z = -H / 2 + 0.06
    i = 0
    while z < H / 2 - 0.1:
        bh = random.uniform(0.15, 0.21)
        zc = z + bh / 2
        bm = bmesh.new()
        L = W + random.uniform(0.0, 0.12)
        add_box(bm, (L, 0.028, bh), (0, 0, 0))
        # a ragged sawn end on one side: pull a couple of corner verts in
        for v in bm.verts:
            if v.co.x > 0 and random.random() < 0.5:
                v.co.x -= random.uniform(0.0, 0.04)
        b = new_object(f'Board{i}', bm, [wood], root)
        bevel(b, 0.004, 1, angle=30)
        smooth(b, 30)
        b.location = (random.uniform(-0.04, 0.04), -0.02 + random.uniform(-0.004, 0.004), zc)
        b.rotation_euler = (0, random.uniform(-0.045, 0.045), 0)
        boards.append(b)
        z += bh + random.uniform(0.07, 0.16)
        i += 1
    # a diagonal brace across the middle, behind the front boards
    bm = bmesh.new()
    add_box(bm, (math.hypot(W, H) * 0.92, 0.026, 0.17), (0, 0, 0))
    brace = new_object('Brace', bm, [wood], root)
    bevel(brace, 0.004, 1, angle=30)
    smooth(brace, 30)
    brace.location = (0, 0.014, 0)
    brace.rotation_euler = (0, math.atan2(H, W) * 0.95, 0)
    angles = {o.name: o.rotation_euler.y for o in boards + [brace]}
    for o in boards + [brace]:
        apply_mods(o)
        select_only(o)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
        # UVs with the grain along each board
        me = o.data
        uvl = me.uv_layers.new(name='UV')
        # wood_planks holds nine planks stacked vertically: give each board one of them
        off = random.random()
        row = random.randrange(9)
        zs = [v.co.z for v in me.vertices]
        z0, z1 = min(zs), max(zs)
        rot = -angles[o.name]
        for p in me.polygons:
            for li in p.loop_indices:
                co = me.vertices[me.loops[li].vertex_index].co
                along = co.x * math.cos(rot) + co.z * math.sin(rot)
                across = -co.x * math.sin(rot) + co.z * math.cos(rot)
                n = p.normal
                if abs(n.y) > 0.5:
                    t = across
                else:
                    t = co.y * 2
                uvl.data[li].uv = (along / 2.0 + off, (row + 0.5) / 9 + t / 0.19 * 0.1)
    # nails: two per board at each end of the opening
    bm = bmesh.new()
    for b in boards:
        for x in (-W / 2 + 0.07, W / 2 - 0.07):
            for dz in (-0.04, 0.04):
                zc = b.location.z + dz + math.tan(-angles[b.name]) * (x - b.location.x)
                add_cyl(bm, 0.0055, 0.003, (x + random.uniform(-0.01, 0.01), -0.0365, zc), axis='Y', segs=8)
    nails = new_object('Nails', bm, [nail_m], root)
    smooth(nails, 50)
    cube_uv(nails, 0.1)
    export(NAME)
    preview(NAME, azim=-160, elev=8)

elif NAME == 'cracked_wall':
    W, H, T = 2.0, 2.4, 0.3
    conc = material('Concrete', 'concrete_rough', roughness=0.9)
    inner = material('ConcreteInside', 'concrete', color=(0.35, 0.33, 0.31), roughness=1.0, use_color_map=False)
    root = empty('CrackedWall')
    bm = bmesh.new()
    add_box(bm, (W, T, H), (0, 0, 0))
    slab = new_object('Slab', bm, [conc, inner], root)
    # Seed points spread over the face, thinner at the edges, so the cracks run
    # through the whole slab like a wall that has taken a hit in the middle.
    pts = []
    for k in range(34):
        r = random.random() ** 0.8
        a = random.random() * math.tau
        pts.append((math.cos(a) * r * W * 0.5, random.uniform(-T * 0.2, T * 0.2), math.sin(a) * r * H * 0.5))
    pieces = fracture(slab, points=pts, noise=0.3, margin=0.004)
    for o in pieces:
        o.parent = root
        cube_uv(o, 1.0)
        # tiny random nudge and tilt so the cracks read in the light
        o.location += Vector((random.uniform(-0.004, 0.004), random.uniform(-0.012, 0.012), random.uniform(-0.004, 0.004)))
        o.rotation_euler = (random.uniform(-0.01, 0.01), random.uniform(-0.012, 0.012), random.uniform(-0.01, 0.01))
    # one mesh for the game
    select_only(pieces[0])
    for o in pieces[1:]:
        o.select_set(True)
    bpy.ops.object.join()
    wall = bpy.context.view_layer.objects.active
    wall.name = 'Wall'
    smooth(wall, 20)
    # a back plate so the cracks show darkness, not light from behind
    bm = bmesh.new()
    add_box(bm, (W - 0.02, 0.02, H - 0.02), (0, 0.0, 0))
    back = new_object('Backing', bm, [inner], root)
    export(NAME)
    preview(NAME, azim=-160, elev=8)

elif NAME == 'metal_sheet':
    W, H, T = 2.0, 2.0, 0.04
    paint = material('PaintMetal', 'metal_dark', color=(0.55, 0.57, 0.6), metallic=0.3, roughness=0.55, use_color_map=False)
    bar_m = material('FlatBar', 'metal_dark', metallic=0.8, roughness=0.5)
    rivet_m = material('Rivet', 'metal_brushed', metallic=1.0, roughness=0.4)
    root = empty('MetalSheet')
    # the sheet, with horizontal ribs pressed into it: a grid subdivided along Z,
    # every few rows pushed out to make rounded ribs
    bm = bmesh.new()
    nz = 120
    for j in range(nz + 1):
        pass
    sheet_t = 0.006
    rows = []
    for j in range(nz + 1):
        z = -H / 2 + 0.06 + j * (H - 0.12) / nz
        rows.append(z)
    def rib(z):
        d = 0.0
        for c in (-0.6, -0.2, 0.2, 0.6):
            u = (z - c) / 0.07
            if abs(u) < 1:
                d += 0.02 * math.cos(u * math.pi / 2) ** 2
        return d
    xs = (-W / 2 + 0.06, W / 2 - 0.06)
    front, back = [], []
    for z in rows:
        f = [bm.verts.new((x, -sheet_t / 2 - rib(z), z)) for x in xs]
        b = [bm.verts.new((x, sheet_t / 2 - rib(z), z)) for x in xs]
        front.append(f)
        back.append(b)
    for j in range(nz):
        bm.faces.new((front[j][0], front[j][1], front[j + 1][1], front[j + 1][0]))
        bm.faces.new((back[j][1], back[j][0], back[j + 1][0], back[j + 1][1]))
        for k in (0, 1):
            f0, f1, b0, b1 = front[j][k], front[j + 1][k], back[j][k], back[j + 1][k]
            if k == 0:
                bm.faces.new((b0, f0, f1, b1))
            else:
                bm.faces.new((f0, b0, b1, f1))
    bm.faces.new((front[0][1], front[0][0], back[0][0], back[0][1]))
    bm.faces.new((front[-1][0], front[-1][1], back[-1][1], back[-1][0]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    sheet = new_object('Sheet', bm, [paint], root)
    smooth(sheet, 50)
    cube_uv(sheet, 1.0)
    # flat-bar frame round the edge, front and back
    bm = bmesh.new()
    fb = 0.07
    for y in (-T / 2 + 0.006, T / 2 - 0.006):
        add_box(bm, (W, 0.012, fb), (0, y, H / 2 - fb / 2))
        add_box(bm, (W, 0.012, fb), (0, y, -H / 2 + fb / 2))
        add_box(bm, (fb, 0.012, H - 2 * fb), (W / 2 - fb / 2, y, 0))
        add_box(bm, (fb, 0.012, H - 2 * fb), (-W / 2 + fb / 2, y, 0))
    frame = new_object('Frame', bm, [bar_m], root)
    bevel(frame, 0.002, 1, angle=30)
    cube_uv(frame, 0.5)
    # rivets through the frame every 20 cm
    bm = bmesh.new()
    n = 10
    for i in range(n + 1):
        t = -W / 2 + fb / 2 + i * (W - fb) / n
        for (x, z) in ((t, H / 2 - fb / 2), (t, -H / 2 + fb / 2), (W / 2 - fb / 2, t), (-W / 2 + fb / 2, t)):
            add_cyl(bm, 0.009, 0.006, (x, -T / 2 - 0.002, z), axis='Y', segs=10, r2=0.005)
    rv = new_object('Rivets', bm, [rivet_m], root)
    smooth(rv, 60)
    export(NAME)
    preview(NAME, azim=-120, elev=25)
