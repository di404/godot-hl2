"""Physics prop models. The PhysicsProp node scales a model so its bounding box
fills the prop's Size, so each one is built at its usual size:
  crate        0.6 m wooden crate: framed edges, plank panels and a diagonal brace
  small_box    0.4 m painted steel case with a handle and latches (Paint)
  metal_crate  1.2 m ribbed steel cargo crate with corner posts (Paint)
  iron_weight  0.28 m cast-iron block with a lifting handle
  post         0.4 x 1.3 x 0.4 m steel I-beam stub with base plates (Paint)
  ball         a leather medicine ball made of six panels (Paint)
  plank        0.3 x 0.05 x 2.2 m board with rough ends
Run with: blender -b --factory-startup --python props.py -- <name>"""
import sys, os, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

NAME = sys.argv[sys.argv.index('--') + 1] if '--' in sys.argv else 'crate'
reset()
random.seed(3)
root = empty(NAME.title().replace('_', ''))


def plank_uv(ob, length_axis, width, rows=9, seed=0):
    """UVs for wood_planks (nine planks stacked vertically): the grain runs along
    length_axis and each face shows one plank across `width` metres."""
    rnd = random.Random(seed)
    me = ob.data
    uvl = me.uv_layers.new(name='UVp') if not me.uv_layers else me.uv_layers.active
    ax = {'X': 0, 'Y': 1, 'Z': 2}[length_axis]
    for p in me.polygons:
        n = p.normal
        # the axis across the face that is not the length axis and not the normal
        others = [i for i in range(3) if i != ax]
        across = max(others, key=lambda i: 1 - abs(n[i]))
        row = rnd.randrange(rows)
        off = rnd.random()
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = (co[ax] / 2.0 + off, (row + 0.5) / rows + co[across] / width * (0.9 / rows))


if NAME == 'crate':
    S = 0.6
    frame = material('CrateFrame', 'wood_stained', roughness=0.7)
    planks = material('CratePlanks', 'wood_planks', roughness=0.8)
    nail_m = material('Nail', 'metal_dark', metallic=1.0, roughness=0.6)
    bm = bmesh.new()
    add_box(bm, (S, S, S), (0, 0, 0))
    faces = list(bm.faces)
    r = bmesh.ops.inset_individual(bm, faces=faces, thickness=0.075, depth=0)
    for f in faces:
        f.material_index = 1
    bmesh.ops.translate(bm, vec=(0, 0, 0), verts=[])
    for f in faces:
        c = f.calc_center_median()
        n = f.normal.copy()
        bmesh.ops.translate(bm, vec=-n * 0.018, verts=f.verts)
    body = new_object('Body', bm, [frame, planks], root)
    bevel(body, 0.004, 1, angle=30)
    smooth(body, 30)
    cube_uv(body, 0.9)
    # Plank lines on the recessed panels: run them horizontally on the sides, along X on top/bottom
    me = body.data
    uvl = me.uv_layers.active
    for p in me.polygons:
        if p.material_index != 1:
            continue
        n = p.normal
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if abs(n.z) > 0.5:
                u, v = co.x, co.y
            elif abs(n.x) > 0.5:
                u, v = co.y, co.z
            else:
                u, v = co.x, co.z
            uvl.data[li].uv = (u / 1.4 + (0.3 if n.x + n.y + n.z > 0 else 0.0), v / 0.46 * 0.333 + 0.5)
    # Diagonal braces on the four sides
    bm = bmesh.new()
    inner = S - 2 * 0.075
    L = math.hypot(inner, inner) - 0.05
    for k in range(4):
        b = bmesh.new()
        add_box(b, (L, 0.016, 0.075), (0, 0, 0))
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(45 if k % 2 else -45), 3, 'Y'), verts=b.verts)
        bmesh.ops.translate(b, vec=(0, -S / 2 + 0.018 - 0.008 + 0.0005, 0), verts=b.verts)
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(k * math.pi / 2, 3, 'Z'), verts=b.verts)
        join(bm, b)
    br = new_object('Braces', bm, [frame], root)
    bevel(br, 0.003, 1, angle=30)
    smooth(br, 30)
    cube_uv(br, 0.9)
    # nail heads at the frame corners
    bm = bmesh.new()
    for ax in range(3):
        for s in (-1, 1):
            for a in (-1, 1):
                for b2 in (-1, 1):
                    p = [0, 0, 0]
                    p[ax] = s * (S / 2 + 0.001)
                    o = [i for i in range(3) if i != ax]
                    p[o[0]] = a * (S / 2 - 0.037)
                    p[o[1]] = b2 * (S / 2 - 0.037)
                    axis = 'XYZ'[ax]
                    add_cyl(bm, 0.006, 0.003, tuple(p), axis=axis, segs=8)
    nails = new_object('Nails', bm, [nail_m], root)
    smooth(nails, 50)
    cube_uv(nails, 0.1)
    preview(NAME, azim=35, elev=25)

elif NAME == 'small_box':
    S = 0.4
    paint = material('PaintCase', 'metal_dark', color=(0.35, 0.55, 0.75), metallic=0.3, roughness=0.45, use_color_map=False, normal=0.5)
    steel = material('Steel', 'metal_brushed', metallic=1.0)
    bm = bmesh.new()
    add_box(bm, (S, S * 0.92, S * 0.92), (0, 0, -S * 0.04))
    # a lid seam groove round the box near the top
    body = new_object('Body', bm, [paint], root)
    bevel(body, 0.018, 4, angle=30, profile=0.6)
    smooth(body, 30)
    cube_uv(body, 0.6)
    bm = bmesh.new()
    add_box(bm, (S + 0.006, S * 0.92 + 0.006, 0.014), (0, 0, S * 0.25))
    seam = new_object('LidRim', bm, [paint], root)
    bevel(seam, 0.004, 2, angle=30)
    smooth(seam, 30)
    cube_uv(seam, 0.6)
    bm = bmesh.new()
    # handle on top: two pivots and a folded bar
    for x in (-0.12, 0.12):
        add_box(bm, (0.03, 0.03, 0.02), (x, 0, S * 0.42 + 0.01))
    add_cyl(bm, 0.009, 0.26, (0, 0, S * 0.42 + 0.03), axis='X', segs=12)
    # latches on the front and back
    for sy in (-1, 1):
        for x in (-0.12, 0.12):
            add_box(bm, (0.045, 0.012, 0.07), (x, sy * (S * 0.46 + 0.006), S * 0.22))
            add_box(bm, (0.03, 0.016, 0.02), (x, sy * (S * 0.46 + 0.01), S * 0.27))
    # feet
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(bm, (0.05, 0.05, 0.012), (sx * (S / 2 - 0.04), sy * (S * 0.46 - 0.04), -S / 2 + 0.006 - S * 0.0))
    hw = new_object('Hardware', bm, [steel], root)
    bevel(hw, 0.003, 2, angle=35)
    smooth(hw, 40)
    cube_uv(hw, 0.3)
    preview(NAME, azim=35, elev=25)

elif NAME == 'metal_crate':
    S = 1.2
    paint = material('PaintCrate', 'metal_dark', color=(0.3, 0.33, 0.28), metallic=0.25, roughness=0.6, use_color_map=False, normal=1.0)
    frame_m = material('FrameSteel', 'metal_dark', metallic=0.9, roughness=0.55)
    P = 0.09
    # walls with vertical corrugation on four sides, flat lid and floor
    bm = bmesh.new()
    inner = S - 2 * P
    n = 9
    for k in range(4):
        b = bmesh.new()
        pts = []
        for i in range(n * 8 + 1):
            t = i / (n * 8)
            x = -inner / 2 + t * inner
            y = -S / 2 + 0.02 + 0.018 * (0.5 + 0.5 * math.cos(t * n * math.tau))
            pts.append((x, y))
        verts_b = [b.verts.new((x, y, -inner / 2)) for x, y in pts]
        verts_t = [b.verts.new((x, y, inner / 2)) for x, y in pts]
        for i in range(len(pts) - 1):
            b.faces.new((verts_b[i], verts_b[i + 1], verts_t[i + 1], verts_t[i]))
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(k * math.pi / 2, 3, 'Z'), verts=b.verts)
        join(bm, b)
    walls = new_object('Walls', bm, [paint], root)
    mod = walls.modifiers.new('Thick', 'SOLIDIFY'); mod.thickness = 0.004
    apply_mods(walls)
    smooth(walls, 50)
    cube_uv(walls, 1.2)
    bm = bmesh.new()
    for s in (-1, 1):
        add_box(bm, (inner + 0.01, inner + 0.01, 0.03), (0, 0, s * (S / 2 - 0.035)))
    lids = new_object('Lids', bm, [paint], root)
    cube_uv(lids, 1.2)
    # frame: corner posts and top/bottom rails, all square tube
    bm = bmesh.new()
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_box(bm, (P, P, S), (sx * (S - P) / 2, sy * (S - P) / 2, 0))
    for sz in (-1, 1):
        for sy in (-1, 1):
            add_box(bm, (inner, P, P * 0.8), (0, sy * (S - P) / 2, sz * (S - P * 0.8) / 2))
            add_box(bm, (P, inner, P * 0.8), (sy * (S - P) / 2, 0, sz * (S - P * 0.8) / 2))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    fr = new_object('Frame', bm, [frame_m], root)
    bevel(fr, 0.006, 2, angle=30)
    smooth(fr, 30)
    cube_uv(fr, 1.0)
    # corner castings with slots
    bm = bmesh.new()
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                add_box(bm, (P + 0.012, P + 0.012, 0.1), (sx * (S - P) / 2, sy * (S - P) / 2, sz * (S / 2 - 0.05)))
    cc = new_object('Castings', bm, [frame_m], root)
    bevel(cc, 0.008, 2, angle=30)
    smooth(cc, 30)
    cube_uv(cc, 0.5)
    preview(NAME, azim=35, elev=25)

elif NAME == 'iron_weight':
    iron = material('Iron', 'metal_dark', color=(0.32, 0.34, 0.36), metallic=0.85, roughness=0.7)
    S = 0.28
    bm = bmesh.new()
    add_box(bm, (S, S, S * 0.62), (0, 0, -S * 0.19))
    bm.faces.ensure_lookup_table()
    top = [f for f in bm.faces if f.normal.z > 0.9][0]
    bmesh.ops.inset_individual(bm, faces=[top], thickness=0.035, depth=0.012)   # cast shoulder
    body = new_object('Block', bm, [iron], root)
    bevel(body, 0.012, 3, angle=30, profile=0.6)
    smooth(body, 30)
    cube_uv(body, 0.5)
    # handle: a thick bent bar
    bm = bmesh.new()
    segs, rs = 24, 12
    rows = []
    for i in range(segs + 1):
        a = math.pi * i / segs
        cx, cz = math.cos(a) * 0.085, S * 0.12 + math.sin(a) * 0.07
        ring = []
        for j in range(rs):
            b = j * math.tau / rs
            ring.append(bm.verts.new((cx + math.cos(a) * math.cos(b) * 0.018, math.sin(b) * 0.018, cz + math.sin(a) * math.cos(b) * 0.018)))
        rows.append(ring)
    for i in range(segs):
        for j in range(rs):
            bm.faces.new((rows[i][j], rows[i][(j + 1) % rs], rows[i + 1][(j + 1) % rs], rows[i + 1][j]))
    h = new_object('Handle', bm, [iron], root)
    smooth(h, 60)
    smart_uv(h, 0.3)
    preview(NAME, azim=35, elev=25)

elif NAME == 'post':
    paint = material('PaintPost', 'metal_dark', color=(0.42, 0.46, 0.5), metallic=0.3, roughness=0.55, use_color_map=False)
    bolt_m = material('Bolt', 'metal_polished', metallic=1.0)
    H, B = 1.3, 0.4
    bm = bmesh.new()
    fl, web, tf = 0.26, 0.016, 0.022
    add_box(bm, (fl, tf, H - 0.05), (0, -0.13 + tf / 2, 0))
    add_box(bm, (fl, tf, H - 0.05), (0, 0.13 - tf / 2, 0))
    add_box(bm, (web, 0.26, H - 0.05), (0, 0, 0))
    for s in (-1, 1):
        add_box(bm, (B, B, 0.025), (0, 0, s * (H / 2 - 0.0125)))
    beam = new_object('Beam', bm, [paint], root)
    bevel(beam, 0.004, 2, angle=30)
    smooth(beam, 30)
    cube_uv(beam, 1.0)
    bm = bmesh.new()
    for s in (-1, 1):
        for sx in (-1, 1):
            for sy in (-1, 1):
                add_cyl(bm, 0.015, 0.012, (sx * 0.16, sy * 0.16, s * (H / 2 - 0.025 - 0.006)), axis='Z', segs=6)
    bolts = new_object('Bolts', bm, [bolt_m], root)
    bevel(bolts, 0.002, 1, angle=40)
    smooth(bolts, 40)
    preview(NAME, azim=35, elev=15)

elif NAME == 'ball':
    leather = material('PaintLeather', 'leather', color=(0.9, 0.8, 0.2), roughness=0.6, use_color_map=False, normal=1.2)
    stitch = material('Stitching', 'leather', color=(0.06, 0.05, 0.04), roughness=0.8, use_color_map=False, normal=1.0)
    R = 0.2
    seam_faces = set()
    # a cube sphere: six panels like a medicine ball, with stitched grooves along the seams
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=31, use_grid_fill=True)
    for v in bm.verts:
        c = v.co.copy()
        x, y, z = c
        # spread the points evenly over the sphere
        sx = x * math.sqrt(1 - y * y / 2 - z * z / 2 + y * y * z * z / 3)
        sy = y * math.sqrt(1 - z * z / 2 - x * x / 2 + z * z * x * x / 3)
        sz = z * math.sqrt(1 - x * x / 2 - y * y / 2 + x * x * y * y / 3)
        m = max(abs(x), abs(y), abs(z))
        # seams lie where two cube coordinates are both at +-1
        k = sorted([abs(x), abs(y), abs(z)])
        seam = min(1.0, max(0.0, (k[1] - 0.955) / 0.03))
        v.co = Vector((sx, sy, sz)).normalized() * R * (1.0 - 0.025 * seam)
        v.tag = seam > 0.99
    for f in bm.faces:
        if sum(v.tag for v in f.verts) >= 2:
            f.material_index = 1
    ball = new_object('Ball', bm, [leather, stitch], root)
    smooth(ball, 80)
    # UVs: one panel per cube face
    me = ball.data
    uvl = me.uv_layers.new(name='UV')
    for p in me.polygons:
        n = p.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        o = [i for i in range(3) if i != ax]
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = (co[o[0]] / R * 0.5 + 0.5, co[o[1]] / R * 0.5 + 0.5)
    preview(NAME, azim=35, elev=25)

elif NAME == 'plank':
    wood = material('Wood', 'wood_planks', roughness=0.8)
    W, T, L = 0.3, 0.05, 2.2
    bm = bmesh.new()
    add_box(bm, (W, L, T), (0, 0, 0))
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.x - e.verts[1].co.x) > 0.1], cuts=3)
    # rough sawn ends
    for v in bm.verts:
        if abs(abs(v.co.y) - L / 2) < 1e-4:
            v.co.y -= math.copysign(random.uniform(0.0, 0.03), v.co.y)
    b = new_object('Plank', bm, [wood], root)
    bevel(b, 0.004, 1, angle=30)
    smooth(b, 30)
    plank_uv(b, 'Y', W, seed=4)
    preview(NAME, azim=35, elev=25)

export(NAME)
