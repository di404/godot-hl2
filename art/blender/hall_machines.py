"""The big machines of the pump hall.

    blender -b --python art/blender/hall_machines.py -- pump_big
Names: pump_big, pump_plinth, crane_bridge, crane_hook_plate, sluice_gate, sluice_frame
"""
import random, math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from arch_lib import *


def ring(m, center, axis, r_in, r_out, width, mat, seg=32):
    """A flat washer around an axis (flanges, bands)."""
    c = Vector(center)
    a = Vector(axis).normalized()
    m.cyl(c - a * width / 2, c + a * width / 2, r_out, mat, seg=seg)


def bolts_circle(m, center, axis, r, n, mat='steel_dark', size=0.03, length=0.05):
    c = Vector(center)
    a = Vector(axis).normalized()
    u = a.orthogonal().normalized()
    v = a.cross(u)
    for i in range(n):
        t = 2 * math.pi * i / n
        p = c + (u * math.cos(t) + v * math.sin(t)) * r
        m.cyl(p, p + a * length, size, mat, seg=6)


def pump_plinth():
    """Concrete plinth with steel edge angles; the pump sits on top at 2.6 m."""
    reset()
    m = Mesh('pump_plinth')
    col = Collision()
    W, D, H = 7.0, 4.2, 2.6
    m.box(-W / 2, -D / 2, 0, W / 2, D / 2, H - 0.05, 'concrete_dark')
    m.box(-W / 2 + 0.05, -D / 2 + 0.05, H - 0.05, W / 2 - 0.05, D / 2 - 0.05, H, 'concrete')
    # steel angles on the top edges
    for (x0, y0, x1, y1) in ((-W / 2, -D / 2, W / 2, -D / 2 + 0.08), (-W / 2, D / 2 - 0.08, W / 2, D / 2),
                             (-W / 2, -D / 2, -W / 2 + 0.08, D / 2), (W / 2 - 0.08, -D / 2, W / 2, D / 2)):
        m.box(x0 - 0.01, y0 - 0.01, H - 0.08, x1 + 0.01, y1 + 0.01, H + 0.005, 'rust')
    # a step at the foot and anchor bolts on top
    m.box(-W / 2 - 0.25, -D / 2 - 0.25, 0, W / 2 + 0.25, D / 2 + 0.25, 0.25, 'concrete_dark')
    for x in (-2.6, -1.0, 1.0, 2.6):
        for y in (-1.4, 1.4):
            m.cyl((x, y, H), (x, y, H + 0.09), 0.03, 'steel_dark', seg=6)
    # painted hazard band along the top edge
    m.box(-W / 2 - 0.004, -D / 2 - 0.004, H - 0.35, W / 2 + 0.004, D / 2 + 0.004, H - 0.2, 'hazard')
    m.finish(bevel=0.015, dirt_height=1.2)
    col.box(-W / 2, -D / 2, 0, W / 2, D / 2, H)
    col.box(-W / 2 - 0.25, -D / 2 - 0.25, 0, W / 2 + 0.25, D / 2 + 0.25, 0.25)
    export_module('pump_plinth', surface='concrete', description='水泵的混凝土基座，7 米长、4.2 米宽、2.6 米高，原点在底面中心。水泵 PumpBig 放在顶面（原点上方 2.6 米）。', collision=col)


def pump_big():
    """Horizontal centrifugal pump and motor. Origin on the plinth top, shaft along X."""
    reset()
    m = Mesh('pump_big')
    col = Collision()
    shaft_z = 1.55
    # --- volute (the snail shell) around the X axis at x = -1.6
    vx = -1.6
    path, scales = [], []
    n = 40
    for i in range(n + 1):
        t = i / n
        a = math.radians(-60) + t * math.radians(340)
        r = 0.88 + 0.32 * t
        path.append((vx, r * math.cos(a), shaft_z + r * math.sin(a)))
        scales.append(0.32 + 0.3 * t)
    prof = [(math.cos(2 * math.pi * k / 16), math.sin(2 * math.pi * k / 16)) for k in range(16)]
    m.sweep(prof, path, 'teal_paint', up=Vector((1, 0, 0)), scales=scales, cap=True)
    m.cyl((vx - 0.36, 0, shaft_z), (vx + 0.36, 0, shaft_z), 1.02, 'teal_paint', seg=40)
    ring(m, (vx - 0.37, 0, shaft_z), (1, 0, 0), 0.0, 1.08, 0.05, 'teal_paint', seg=40)
    ring(m, (vx + 0.37, 0, shaft_z), (1, 0, 0), 0.0, 1.08, 0.05, 'teal_paint', seg=40)
    bolts_circle(m, (vx + 0.39, 0, shaft_z), (1, 0, 0), 1.0, 20)
    bolts_circle(m, (vx - 0.39, 0, shaft_z), (-1, 0, 0), 1.0, 20)
    # discharge: from the end of the spiral straight up, flange, then an elbow out over the side
    end = Vector(path[-1])
    top = Vector((vx, 1.15, shaft_z + 1.05))
    m.cyl(end, top, 0.58 * 1.0, 'teal_paint', seg=24)
    ring(m, top, (0, 0.35, 1), 0, 0.72, 0.08, 'teal_paint')
    bolts_circle(m, top + Vector((0, 0.01, 0.04)), (0, 0.35, 1), 0.66, 12)
    # big discharge pipe: up, over and down past the plinth edge into the floor
    p = [Vector((vx, 1.2, shaft_z + 1.2)), Vector((vx, 1.5, shaft_z + 1.9)), Vector((vx, 2.4, shaft_z + 2.1)),
         Vector((vx, 2.9, shaft_z + 1.6)), Vector((vx, 3.0, shaft_z + 0.8)), Vector((vx, 3.0, -2.8))]
    pipe_prof = [(0.42 * math.cos(2 * math.pi * k / 20), 0.42 * math.sin(2 * math.pi * k / 20)) for k in range(20)]
    m.sweep(pipe_prof, p, 'rust', up=Vector((1, 0, 0)))
    for q in (p[1], p[4]):
        m.cyl(q - Vector((0, 0, 0.05)), q + Vector((0, 0, 0.05)), 0.52, 'rust', seg=20)
    ring(m, Vector((vx, 3.0, -0.05)), (0, 0, 1), 0, 0.55, 0.1, 'rust')
    # suction pipe: along the axis out of the -X face, then down into the plinth
    m.cyl((vx - 0.4, 0, shaft_z), (vx - 1.3, 0, shaft_z), 0.48, 'rust', seg=24)
    m.sweep(pipe_prof, [Vector((vx - 1.25, 0, shaft_z)), Vector((vx - 1.75, 0, shaft_z - 0.2)), Vector((vx - 1.9, 0, shaft_z - 0.8)), Vector((vx - 1.9, 0, -0.1))], 'rust', up=Vector((0, 1, 0)))
    ring(m, (vx - 1.3, 0, shaft_z), (1, 0, 0), 0, 0.6, 0.08, 'rust')
    bolts_circle(m, (vx - 1.25, 0, shaft_z), (1, 0, 0), 0.54, 12)
    ring(m, (vx - 1.9, 0, 0.0), (0, 0, 1), 0, 0.6, 0.08, 'rust')
    # feet of the volute
    m.box(vx - 0.45, -0.9, 0, vx + 0.45, 0.9, 0.45, 'teal_paint')
    m.box(vx - 0.55, -1.0, 0, vx + 0.55, 1.0, 0.08, 'plates')
    # --- bearing pedestal, shaft and coupling guard
    m.box(-0.75, -0.35, 0, -0.25, 0.35, shaft_z - 0.15, 'teal_paint')
    m.cyl((-0.8, 0, shaft_z), (-0.2, 0, shaft_z), 0.24, 'teal_paint', seg=20)
    m.cyl((vx + 0.4, 0, shaft_z), (0.6, 0, shaft_z), 0.09, 'steel_dark', seg=12)
    guard = [(0.45 * math.cos(math.pi * k / 10), 0.45 * math.sin(math.pi * k / 10)) for k in range(11)]
    m.sweep([(x, y) for x, y in guard] + [(-0.45, -0.05), (0.45, -0.05)], [(-0.15, 0, shaft_z), (0.65, 0, shaft_z)], 'hazard', up=Vector((0, 0, 1)))
    # --- motor
    mx0, mx1 = 0.8, 3.1
    mr = 0.78
    m.cyl((mx0, 0, shaft_z), (mx1, 0, shaft_z), mr, 'teal_paint', seg=36)
    for k in range(18):  # cooling fins
        a = 2 * math.pi * k / 18
        if math.sin(a) < -0.6:
            continue
        y, z = math.cos(a) * (mr + 0.04), math.sin(a) * (mr + 0.04)
        m.beam((mx0 + 0.25, y, shaft_z + z), (mx1 - 0.25, y, shaft_z + z), 0.035, 0.1, 'teal_paint', up=Vector((0, math.cos(a), math.sin(a))))
    m.cyl((mx0 - 0.25, 0, shaft_z), (mx0, 0, shaft_z), mr * 0.85, 'teal_paint', seg=36, r1=mr)
    m.cyl((mx1, 0, shaft_z), (mx1 + 0.35, 0, shaft_z), mr, 'teal_paint', seg=36, r1=mr * 0.7)
    # fan cowl grille at the back
    m.cyl((mx1 + 0.35, 0, shaft_z), (mx1 + 0.4, 0, shaft_z), mr * 0.68, 'steel_dark', seg=36)
    # motor feet and frame
    for x in (mx0 + 0.2, mx1 - 0.3):
        m.box(x - 0.15, -0.7, 0, x + 0.15, 0.7, shaft_z - 0.55, 'teal_paint')
    m.box(mx0, -0.85, 0, mx1, 0.85, 0.12, 'plates')
    # terminal box with a conduit going down
    m.box(1.6, -0.25, shaft_z + mr - 0.05, 2.2, 0.25, shaft_z + mr + 0.35, 'teal_paint')
    m.cyl((2.15, 0.15, shaft_z + mr + 0.2), (2.9, 1.0, shaft_z + mr + 0.2), 0.05, 'steel_dark', seg=8)
    m.cyl((2.9, 1.0, shaft_z + mr + 0.2), (2.9, 1.9, -0.2), 0.05, 'steel_dark', seg=8)
    # lifting eyes and nameplate
    for x in (1.2, 2.7):
        m.cyl((x, 0, shaft_z + mr), (x, 0, shaft_z + mr + 0.2), 0.05, 'steel_dark', seg=8)
    m.box(1.7, -mr - 0.06, shaft_z - 0.15, 2.4, -mr + 0.02, shaft_z + 0.15, 'steel_dark')
    # pressure gauge on a stem
    m.cyl((vx, 0.6, shaft_z + 1.0), (vx, 0.6, shaft_z + 1.55), 0.025, 'steel_dark', seg=8)
    m.cyl((vx, 0.55, shaft_z + 1.68), (vx, 0.7, shaft_z + 1.68), 0.13, 'steel_dark', seg=20)
    m.cyl((vx, 0.545, shaft_z + 1.68), (vx, 0.55, shaft_z + 1.68), 0.11, 'paper', seg=20)
    m.finish(bevel=0.006, dirt_height=0.5)
    col.box(vx - 1.15, -1.25, 0, vx + 0.45, 1.25, shaft_z + 1.3)
    col.box(-0.8, -0.5, 0, mx1 + 0.4, 0.5, shaft_z + mr + 0.1)
    col.box(vx - 2.2, -0.5, 0, vx - 1.15, 0.5, shaft_z + 0.5)
    col.box(vx - 0.45, 2.55, -2.8, vx + 0.45, 3.45, shaft_z + 2.2)
    col.box(vx - 0.45, 1.1, shaft_z + 0.8, vx + 0.45, 2.6, shaft_z + 2.6)
    export_module('pump_big', surface='metal', description='大型卧式离心泵和电机，原点在基座顶面中心，泵轴沿 X 方向。出水管从 +Z 一侧翻过基座边缘伸进地面。', collision=col)


def crane_bridge(span=23.5):
    """Double-girder overhead crane bridge. Origin at the middle of the span, on the rail tops.
    The bridge spans X, travels along Godot Z."""
    reset()
    m = Mesh('crane_bridge')
    col = Collision()
    h = 0.9
    z0 = 0.35  # girder bottom above the rails (end carriages sit on the rails)
    for y in (-0.7, 0.7):
        m.box(-span / 2 + 0.3, y - 0.22, z0, span / 2 - 0.3, y + 0.22, z0 + h, 'yellow_paint')
        for k in range(1, 12):  # stiffener ribs
            x = -span / 2 + k * span / 12
            m.box(x - 0.015, y - 0.24, z0 + 0.05, x + 0.015, y + 0.24, z0 + h - 0.05, 'yellow_paint')
    # end carriages with wheels on both rails
    for s in (-1, 1):
        x = s * span / 2
        m.box(x - 0.35, -1.6, 0.18, x + 0.35, 1.6, z0 + 0.55, 'yellow_paint')
        m.box(x - 0.36, -1.61, z0 + 0.2, x + 0.36, 1.61, z0 + 0.35, 'hazard')
        for y in (-1.2, 1.2):
            m.cyl((x - 0.12, y, 0.25), (x + 0.12, y, 0.25), 0.25, 'steel_dark', seg=20)
            m.box(x - 0.2, y - 0.3, 0.1, x + 0.2, y + 0.3, 0.45, 'yellow_paint')
        # buffers
        for y in (-1.6, 1.6):
            m.cyl((x, y, 0.4), (x, y + 0.25 * (1 if y > 0 else -1), 0.4), 0.09, 'rubber', seg=12)
    # walkway on one side with a railing
    m.box(-span / 2 + 0.4, -1.65, z0, span / 2 - 0.4, -0.92, z0 + 0.04, 'grating')
    for k in range(13):
        x = -span / 2 + 0.4 + k * (span - 0.8) / 12
        m.beam((x, -1.62, z0), (x, -1.62, z0 + 1.0), 0.04, 0.04, 'yellow_paint')
    m.beam((-span / 2 + 0.4, -1.62, z0 + 1.0), (span / 2 - 0.4, -1.62, z0 + 1.0), 0.045, 0.045, 'yellow_paint')
    m.beam((-span / 2 + 0.4, -1.62, z0 + 0.5), (span / 2 - 0.4, -1.62, z0 + 0.5), 0.03, 0.03, 'yellow_paint')
    # trolley above the hook position (x = 10.6 in the hall is +10.6 - 0 here: the trolley sits at x = 10.6)
    tx = 10.6
    m.box(tx - 0.9, -1.0, z0 + h, tx + 0.9, 1.0, z0 + h + 0.2, 'yellow_paint')
    m.cyl((tx - 0.7, 0, z0 + h + 0.65), (tx + 0.7, 0, z0 + h + 0.65), 0.38, 'steel_dark', seg=24)
    for s in (-1, 1):
        m.box(tx + s * 0.78 - 0.06, -0.5, z0 + h + 0.2, tx + s * 0.78 + 0.06, 0.5, z0 + h + 1.1, 'yellow_paint')
    m.box(tx - 1.7, -0.4, z0 + h + 0.2, tx - 0.95, 0.4, z0 + h + 0.85, 'yellow_paint')
    m.cyl((tx - 1.7, 0, z0 + h + 0.52), (tx - 2.1, 0, z0 + h + 0.52), 0.3, 'yellow_paint', seg=20)
    # rope sheaves visible between the girders
    for x in (tx - 0.25, tx + 0.25):
        m.cyl((x, -0.05, z0 + 0.4), (x, 0.05, z0 + 0.4), 0.3, 'steel_dark', seg=20)
    # hanging control pendant cable
    m.cyl((tx + 1.2, -0.95, z0), (tx + 1.2, -0.95, z0 - 4.0), 0.012, 'rubber', seg=6)
    m.box(tx + 1.12, -1.03, z0 - 4.35, tx + 1.28, -0.87, z0 - 4.0, 'yellow_paint')
    m.finish(bevel=0.006, dirt_height=0.0)
    col.box(-span / 2, -1.7, 0.1, span / 2, 1.7, z0 + h)
    export_module('crane_bridge', folder='', surface='metal')


def crane_hook_plate():
    """Hook block with a steel deck plate hanging under it. Origin at the plate's top centre.
    The plate is 1.9 m across (X) and 3.6 m long (Godot Z)."""
    reset()
    m = Mesh('crane_hook_plate')
    W, L = 1.9, 3.6
    # deck plate: frame of channels, chequer plate, lifting lugs
    m.box(-W / 2, -L / 2, -0.04, W / 2, L / 2, 0.0, 'diamond')
    for y in (-L / 2 + 0.04, L / 2 - 0.04):
        m.box(-W / 2, y - 0.04, -0.2, W / 2, y + 0.04, -0.04, 'yellow_paint')
    for x in (-W / 2 + 0.04, W / 2 - 0.04, 0):
        m.box(x - 0.04, -L / 2, -0.2, x + 0.04, L / 2, -0.04, 'yellow_paint')
    m.box(-W / 2 - 0.005, -L / 2 - 0.005, -0.2, W / 2 + 0.005, -L / 2 + 0.06, -0.04, 'hazard')
    m.box(-W / 2 - 0.005, L / 2 - 0.06, -0.2, W / 2 + 0.005, L / 2 + 0.005, -0.04, 'hazard')
    lugs = [(-W / 2 + 0.15, -L / 2 + 0.25), (W / 2 - 0.15, -L / 2 + 0.25), (-W / 2 + 0.15, L / 2 - 0.25), (W / 2 - 0.15, L / 2 - 0.25)]
    # spreader beam and hook block above
    sb_z = 2.2
    hb_z = 2.9
    m.box(-0.12, -1.4, sb_z - 0.12, 0.12, 1.4, sb_z + 0.12, 'yellow_paint')
    m.box(-0.2, -0.3, hb_z - 0.4, 0.2, 0.3, hb_z + 0.35, 'yellow_paint')
    m.cyl((-0.25, 0, hb_z), (0.25, 0, hb_z), 0.26, 'steel_dark', seg=20)
    # hook
    hook = [(0, 0.0), (0.0, -0.18), (0.12, -0.32), (0.25, -0.3), (0.3, -0.18), (0.25, -0.08)]
    hp = [Vector((0, 0, hb_z - 0.45 + 0.0))] + [Vector((0, y, hb_z - 0.6 + z)) for y, z in hook]
    m.sweep([(0.05 * math.cos(2 * math.pi * k / 10), 0.05 * math.sin(2 * math.pi * k / 10)) for k in range(10)], hp, 'steel_dark', up=Vector((1, 0, 0)))
    m.cyl((0, 0, hb_z - 0.6), (0, 0, sb_z + 0.12), 0.03, 'steel_dark', seg=8)
    # wire ropes up into the trolley (they slide into it when the hook rises)
    for y in (-0.12, 0.12):
        m.cyl((0, y, hb_z + 0.3), (0, y, hb_z + 4.0), 0.018, 'steel_dark', seg=6)
    # chains from the spreader ends down to the lugs
    def chain(p0, p1):
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        n = int(d.length / 0.07)
        for i in range(n):
            c = p0 + d * (i + 0.5) / n
            rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
            if i % 2:
                rot = rot @ Matrix.Rotation(math.pi / 2, 4, 'Z')
            res = bmesh.ops.create_circle(m.bm, cap_ends=False, segments=8, radius=0.035)
            vs = res['verts']
            bmesh.ops.scale(m.bm, vec=(1, 0.55, 1), verts=vs)
            bmesh.ops.rotate(m.bm, verts=vs, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, 'X'))
            bmesh.ops.transform(m.bm, matrix=Matrix.Translation(c) @ rot, verts=vs)
            edges = list({e for v in vs for e in v.link_edges})
            prof = bmesh.ops.extrude_edge_only(m.bm, edges=edges)
            ev = [e for e in prof['geom'] if isinstance(e, bmesh.types.BMVert)]
            bmesh.ops.translate(m.bm, vec=rot.to_3x3() @ Vector((0.012, 0, 0)), verts=ev)
            fs = [f for f in prof['geom'] if isinstance(f, bmesh.types.BMFace)]
            m._tag(fs, 'steel_dark')
    for (x, y) in lugs:
        m.box(x - 0.03, y - 0.06, -0.04, x + 0.03, y + 0.06, 0.1, 'steel_dark')
        chain((0, math.copysign(1.35, y), sb_z - 0.12), (x, y, 0.08))
    m.finish(bevel=0.004, dirt_height=0.0)
    export_module('crane_hook_plate', folder='', surface='metal')


def sluice_gate():
    """Riveted steel gate panel. Origin at the bottom centre of its face."""
    reset()
    m = Mesh('sluice_gate')
    W, H = 4.6, 5.0
    m.box(-W / 2, -0.06, 0, W / 2, 0.06, H, 'rust_heavy')
    for z in (0.15, 1.3, 2.5, 3.7, 4.85):
        m.box(-W / 2, -0.22, z - 0.12, W / 2, -0.06, z + 0.12, 'rust_heavy')
    for x in (-W / 2 + 0.12, -0.8, 0.8, W / 2 - 0.12):
        m.box(x - 0.1, -0.2, 0, x + 0.1, -0.06, H, 'rust_heavy')
    for z in (0.15, 1.3, 2.5, 3.7, 4.85):
        for k in range(23):
            x = -W / 2 + 0.1 + k * (W - 0.2) / 22
            m.cyl((x, -0.22, z + 0.08), (x, -0.25, z + 0.08), 0.018, 'rust_heavy', seg=6)
            m.cyl((x, -0.22, z - 0.08), (x, -0.25, z - 0.08), 0.018, 'rust_heavy', seg=6)
    # lifting rods at the top
    for x in (-1.4, 1.4):
        m.cyl((x, 0, H), (x, 0, H + 1.4), 0.05, 'steel_dark', seg=10)
    m.finish(bevel=0.006, dirt_height=1.5)
    col = Collision()
    col.box(-W / 2, -0.22, 0, W / 2, 0.06, H)
    export_module('sluice_gate', folder='', surface='metal', collision=col)


def sluice_frame():
    """Guides on both sides of the culvert arch and the winch on top. Origin at the floor of the
    culvert, centred, at the wall face."""
    reset()
    m = Mesh('sluice_frame')
    col = Collision()
    W = 4.6
    for s in (-1, 1):
        x = s * (W / 2 + 0.12)
        m.box(x - 0.15, -0.35, -0.5, x + 0.15, 0.0, 9.0, 'rust')
        m.box(x - 0.15 - s * 0.0, -0.4, -0.5, x + 0.15, -0.35, 9.0, 'rust')
        for z in range(0, 9, 1):
            m.box(x - 0.2, -0.05, z + 0.4, x + 0.2, 0.0, z + 0.6, 'plates')
        col.box(x - 0.15, -0.4, -0.5, x + 0.15, 0, 9.0)
    # cross head and winch
    m.box(-W / 2 - 0.4, -0.5, 9.0, W / 2 + 0.4, 0.0, 9.5, 'rust')
    for x in (-1.4, 1.4):
        m.cyl((x, -0.7, 9.5), (x, -0.7, 10.1), 0.25, 'steel_dark', seg=16)
        m.box(x - 0.35, -1.0, 9.5, x + 0.35, -0.4, 9.6, 'plates')
    m.cyl((-1.4, -0.7, 9.85), (1.4, -0.7, 9.85), 0.06, 'steel_dark', seg=10)
    m.box(-0.4, -1.1, 9.5, 0.4, -0.3, 10.2, 'teal_paint')
    m.finish(bevel=0.005, dirt_height=1.0)
    export_module('sluice_frame', surface='metal', description='涵洞闸门两侧的导轨和顶上的绞车，原点在涵洞底面中心、墙面上。闸门 SluiceGate 在导轨之间上下滑动。', collision=col)


if __name__ == '__main__':
    w = args()[0]
    {'pump_big': pump_big, 'pump_plinth': pump_plinth, 'crane_bridge': crane_bridge,
     'crane_hook_plate': crane_hook_plate, 'sluice_gate': sluice_gate, 'sluice_frame': sluice_frame}[w]()
