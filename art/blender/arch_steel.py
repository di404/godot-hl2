"""Steelwork of the pump hall: roof trusses and bays, crane runway, catwalks, stairs, railings.

    blender -b --python art/blender/arch_steel.py -- roof_truss
Names: roof_truss, roof_bay, crane_runway, catwalk, catwalk_end, catwalk_broken, catwalk_open,
       stair_steel, column_steel
"""
import random, math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from arch_lib import *

SPAN = 24.0
RISE = 3.6


def angle_iron(m, p0, p1, size, mat='plates', up=Vector((0, 0, 1))):
    """An L section from two thin plates."""
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0).normalized()
    u = Vector(up)
    if abs(d.dot(u)) > 0.95:
        u = Vector((0, 1, 0))
    side = d.cross(u).normalized()
    upv = side.cross(d).normalized()
    t = size * 0.14
    m.beam(p0, p1, size, t, mat, up=upv)
    m.beam(p0 + upv * (size / 2 - t / 2) + side * 0, p1 + upv * (size / 2 - t / 2), t, size, mat, up=upv)


def i_beam(m, p0, p1, h, w, mat='plates', up=Vector((0, 0, 1))):
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0).normalized()
    u = Vector(up)
    side = d.cross(u).normalized()
    upv = side.cross(d).normalized()
    tf = h * 0.08
    m.beam(p0 + upv * (h / 2 - tf / 2), p1 + upv * (h / 2 - tf / 2), w, tf, mat, up=upv)
    m.beam(p0 - upv * (h / 2 - tf / 2), p1 - upv * (h / 2 - tf / 2), w, tf, mat, up=upv)
    m.beam(p0, p1, h * 0.06, h - 2 * tf, mat, up=upv)


def gusset(m, center, size, mat='plates', y=0.0):
    c = Vector(center)
    m.box(c.x - size / 2, y - 0.012, c.z - size / 2, c.x + size / 2, y + 0.012, c.z + size / 2, mat)


def rivets_line(m, p0, p1, n, y, mat='plates'):
    p0, p1 = Vector(p0), Vector(p1)
    for i in range(n):
        p = p0.lerp(p1, (i + 0.5) / n)
        for s in (-1, 1):
            m.cyl((p.x, y * s, p.z), (p.x, y * s + 0.012 * s, p.z), 0.014, mat, seg=6)


def roof_truss():
    """A riveted Fink truss for a 24 m span. Origin at the left bearing, Y is the truss plane."""
    reset()
    m = Mesh('roof_truss')
    top = lambda x: (x / (SPAN / 2)) * RISE if x <= SPAN / 2 else ((SPAN - x) / (SPAN / 2)) * RISE
    # chords as paired angles either side of the gussets
    for s in (-1, 1):
        y = 0.07 * s
        angle_iron(m, (0, y, 0.2), (SPAN / 2, y, RISE + 0.2), 0.16)
        angle_iron(m, (SPAN / 2, y, RISE + 0.2), (SPAN, y, 0.2), 0.16)
        angle_iron(m, (0.4, y, 0.05), (SPAN - 0.4, y, 0.05), 0.14)
    # web: verticals and diagonals
    nodes = [i * SPAN / 8 for i in range(9)]
    for i, x in enumerate(nodes[1:-1], 1):
        zt = top(x) + 0.12
        m.beam((x, 0, 0.12), (x, 0, zt), 0.09, 0.09, 'plates')
        gusset(m, (x, 0, 0.12), 0.34)
        gusset(m, (x, 0, zt - 0.05), 0.3)
        if i < 4:
            xn = nodes[i + 1]
            m.beam((x, 0, 0.12), (xn, 0, top(xn) + 0.1), 0.08, 0.06, 'plates')
        elif i > 4:
            xp = nodes[i - 1]
            m.beam((x, 0, 0.12), (xp, 0, top(xp) + 0.1), 0.08, 0.06, 'plates')
    m.beam((0.6, 0, 0.12), (nodes[1], 0, top(nodes[1]) + 0.1), 0.08, 0.06, 'plates')
    m.beam((SPAN - 0.6, 0, 0.12), (nodes[-2], 0, top(nodes[-2]) + 0.1), 0.08, 0.06, 'plates')
    # bearing shoes
    for x in (0.25, SPAN - 0.25):
        m.box(x - 0.3, -0.25, -0.05, x + 0.3, 0.25, 0.05, 'plates')
        gusset(m, (x, 0, 0.3), 0.55)
    gusset(m, (SPAN / 2, 0, RISE), 0.5)
    m.finish(bevel=0.004, dirt_height=0.0)
    export_module('roof_truss', surface='metal', description='24 米跨度的铆接钢屋架，高 3.6 米。原点在左端支座的底面，屋架在 XY 平面里（厚度朝 Z）。放在 11 米高的墙顶上，每 6 米一榀。')


def roof_bay(seed=2):
    """6 m of roof between two trusses: purlins, corrugated sheets and a skylight near the ridge.
    Origin at the left eave, at the height of the truss bearings. The bay runs 6 m along Godot -Z."""
    reset()
    rnd = random.Random(seed)
    L = 6.0
    m = Mesh('roof_bay')
    g = Mesh('roof_glass')
    col = Collision()
    half = SPAN / 2
    slope = math.atan2(RISE, half)
    sl = math.hypot(half, RISE)
    for side in (0, 1):
        def P(t, y, off=0.0):
            # point along the slope (t from 0 eave to 1 ridge) at depth y, raised by off
            x = t * half if side == 0 else SPAN - t * half
            z = t * RISE + 0.32 + off
            nx = -math.sin(slope) if side == 0 else math.sin(slope)
            return Vector((x + nx * off * 0, y, z))
        # purlins (C channel approximated by a box) every ~1.5 m along the slope
        for k in range(9):
            t = 0.03 + k * 0.97 / 8
            p0, p1 = P(t, 0), P(t, L)
            m.beam(p0, p1, 0.08, 0.2, 'plates', up=Vector((-math.sin(slope) if side == 0 else math.sin(slope), 0, math.cos(slope))))
        # sheets: below and above the skylight band
        def sheet(t0, t1, mat):
            a, b, c, d = P(t0, 0, 0.12), P(t1, 0, 0.12), P(t1, L, 0.12), P(t0, L, 0.12)
            m.quad(a, b, c, d, mat) if side == 0 else m.quad(a, d, c, b, mat)
            a2, b2, c2, d2 = [v - Vector((0, 0, 0.02)) for v in (a, b, c, d)]
            m.quad(a2, d2, c2, b2, mat) if side == 0 else m.quad(a2, b2, c2, d2, mat)
        sheet(-0.04, 0.66, 'corrugated')
        sheet(0.9, 1.0, 'corrugated')
        # skylight: glazing bars every 0.6 m, panes with a few missing
        for k in range(11):
            y = k * L / 10
            m.beam(P(0.66, y, 0.14), P(0.9, y, 0.14), 0.05, 0.07, 'teal_paint', up=Vector((0, 0, 1)))
        m.beam(P(0.66, 0, 0.14), P(0.66, L, 0.14), 0.07, 0.08, 'teal_paint')
        m.beam(P(0.9, 0, 0.14), P(0.9, L, 0.14), 0.07, 0.08, 'teal_paint')
        m.beam(P(0.78, 0, 0.14), P(0.78, L, 0.14), 0.04, 0.05, 'teal_paint')
        for k in range(10):
            for t0, t1 in ((0.66, 0.78), (0.78, 0.9)):
                if rnd.random() < 0.22:
                    continue
                y0, y1 = k * L / 10, (k + 1) * L / 10
                a, b, c, d = P(t0, y0, 0.13), P(t1, y0, 0.13), P(t1, y1, 0.13), P(t0, y1, 0.13)
                g.quad(a, b, c, d, 'glass_dirty')
        # eave gutter
        e0, e1 = P(-0.04, 0, 0.0), P(-0.04, L, 0.0)
        m.beam(e0 + Vector((-0.12 if side == 0 else 0.12, 0, 0)), e1 + Vector((-0.12 if side == 0 else 0.12, 0, 0)), 0.2, 0.15, 'rust')
    # ridge cap
    m.beam((half, 0, RISE + 0.5), (half, L, RISE + 0.5), 0.5, 0.06, 'corrugated')
    m.finish(bevel=0.0, dirt_height=0.0)
    g.finish(dirt_height=0.0)
    export_module('roof_bay', surface='metal', description='两榀屋架之间 6 米长的一段屋顶：檩条、波纹铁皮，靠近屋脊有一条天窗，碎了几块玻璃。原点在左侧檐口、屋架支座的高度，沿 -Z 方向伸出 6 米。', collision=col)


def crane_runway():
    reset()
    m = Mesh('crane_runway')
    col = Collision()
    L = 6.0
    i_beam(m, (0, -0.25, 0.3), (L, -0.25, 0.3), 0.6, 0.3)
    # rail on top
    m.box(0, -0.29, 0.6, L, -0.21, 0.68, 'steel_dark')
    m.box(0, -0.32, 0.6, L, -0.18, 0.62, 'steel_dark')
    # stiffeners and bolted splice at the ends
    for x in (0.15, 3.0, L - 0.15):
        m.box(x - 0.01, -0.39, 0.05, x + 0.01, -0.11, 0.55, 'plates')
    for x in (0.4, 1.2, 2.0, 2.8, 3.6, 4.4, 5.2):
        m.cyl((x, -0.25, 0.6), (x, -0.25, 0.63), 0.02, 'steel_dark', seg=6)
    m.finish(bevel=0.004, dirt_height=0.0)
    col.box(0, -0.4, 0, L, -0.1, 0.68)
    export_module('crane_runway', surface='metal', description='行车轨道梁，6 米一段，搭在砖柱顶的混凝土牛腿上。原点在梁底、靠墙一侧的端头，沿 +X 伸出，梁中心离墙面 0.25 米。', collision=col)


# --- catwalks -----------------------------------------------------------------------------------
CW = 2.0   # width
CL = 3.0   # length of one piece


def railing(m, x0, x1, y, posts=True, bend=None):
    h1, h2 = 1.05, 0.55
    m.beam((x0, y, h1), (x1, y, h1), 0.05, 0.05, 'teal_paint')
    m.beam((x0, y, h2), (x1, y, h2), 0.035, 0.035, 'teal_paint')
    m.box(min(x0, x1), y - 0.005, 0.0, max(x0, x1), y + 0.005, 0.12, 'teal_paint')
    if posts:
        n = max(1, round(abs(x1 - x0) / 1.5))
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n
            m.beam((x, y, 0.0), (x, y, h1), 0.05, 0.05, 'teal_paint')


def catwalk(name, rail_open=True, rail_end=False, rail_wall=False, broken=False, seed=4, rail_start=False, flip=False):
    reset()
    rnd = random.Random(seed)
    m = Mesh(name)
    deck = Mesh(name + '_deck')
    col = Collision()
    L = CL
    if broken:
        L = 1.6
    # stringers (channels) along both edges, deck grating on top
    for y in (-0.06, -CW + 0.06):
        m.box(0, y - 0.05, -0.2, L, y + 0.05, -0.03, 'rust')
        m.box(0, y - 0.05, -0.2, L, y + 0.05, -0.18, 'rust')
    for x in [i * 0.75 for i in range(int(L / 0.75) + 1)]:
        m.box(x - 0.03, -CW + 0.06, -0.15, x + 0.03, -0.06, -0.03, 'rust')
    deck.box(0, -CW + 0.01, -0.03, L, -0.01, 0.0, 'grating')
    # wall brackets: knee braces back to the wall
    for x in ((0.4, L - 0.4) if not broken else (0.4,)):
        m.beam((x, -CW + 0.15, -0.2), (x, -0.05, -1.4), 0.06, 0.06, 'rust')
        m.box(x - 0.1, -0.02, -1.55, x + 0.1, 0.0, -1.25, 'plates')
    if rail_open:
        railing(m, 0, L, -CW + 0.03)
        col.box(0, -CW - 0.02, 0, L, -CW + 0.08, 1.1)
    if rail_end:
        railing(m, L, L, -CW + 0.03)
        m.beam((L - 0.03, -CW + 0.03, 1.05), (L - 0.03, -0.1, 1.05), 0.05, 0.05, 'teal_paint')
        m.beam((L - 0.03, -CW + 0.03, 0.55), (L - 0.03, -0.1, 0.55), 0.035, 0.035, 'teal_paint')
        m.beam((L - 0.03, -0.1, 0), (L - 0.03, -0.1, 1.05), 0.05, 0.05, 'teal_paint')
        col.box(L - 0.08, -CW, 0, L, 0, 1.1)
    if rail_start:
        railing(m, 0, 0, -CW + 0.03)
        m.beam((0.03, -CW + 0.03, 1.05), (0.03, -0.1, 1.05), 0.05, 0.05, 'teal_paint')
        m.beam((0.03, -CW + 0.03, 0.55), (0.03, -0.1, 0.55), 0.035, 0.035, 'teal_paint')
        m.beam((0.03, -0.1, 0), (0.03, -0.1, 1.05), 0.05, 0.05, 'teal_paint')
        col.box(0, -CW, 0, 0.08, 0, 1.1)
    if rail_wall:
        railing(m, 0, L, -0.05)
    if broken:
        # torn end: a bent sheet of grating hanging down and a twisted stringer
        hang = Mesh(name + '_hang')
        hang.beam((L, -0.3, -0.03), (L + 0.4, -0.35, -1.1), 0.9, 0.03, 'grating', up=Vector((1, 0, 0.3)))
        hang.beam((L, -CW + 0.06, -0.12), (L + 0.6, -CW + 0.1, -0.9), 0.06, 0.15, 'rust')
        if flip:
            bmesh.ops.transform(hang.bm, matrix=Matrix.Translation((L, 0, 0)) @ Matrix.Scale(-1, 4, (1, 0, 0)), verts=hang.bm.verts)
        hang.finish(dirt_height=0.0)
        # bent railing end
        m.beam((L, -CW + 0.03, 1.05), (L + 0.35, -CW - 0.15, 0.7), 0.05, 0.05, 'teal_paint')
        m.beam((L, -CW + 0.03, 0.55), (L + 0.25, -CW - 0.1, 0.3), 0.035, 0.035, 'teal_paint')
    if flip:
        fm = Matrix.Translation((L, 0, 0)) @ Matrix.Scale(-1, 4, (1, 0, 0))
        for mm in (m, deck):
            bmesh.ops.transform(mm.bm, matrix=fm, verts=mm.bm.verts)
            bmesh.ops.reverse_faces(mm.bm, faces=mm.bm.faces)
    m.finish(bevel=0.003, dirt_height=0.0)
    deck.finish(dirt_height=0.0)
    col.box(0, -CW, -0.2, L, 0, 0)
    what = {'catwalk': '3 米长的铁走道，外侧有栏杆', 'catwalk_end': '走道尽头的一段，外侧和端头都有栏杆',
            'catwalk_open': '没有栏杆的一段走道，用来接楼梯和梯子', 'catwalk_broken': '塌掉的走道断头，1.6 米长，断口在 +X 一端，钢格板和栏杆从断口垂下来',
            'catwalk_start': '走道起点的一段，外侧和起点一端都有栏杆', 'catwalk_broken_flip': '塌掉的走道断头，1.6 米长，断口在原点一端（和 CatwalkBroken 方向相反）'}[name]
    export_module(name, surface='metal', description=what + '。2 米宽，原点在走道面、靠墙一侧的起点，沿 +X 伸出，走道朝 +Z 一侧伸进房间。', collision=col)


def stair_steel(rise=4.5, width=1.1, name='stair_steel'):
    reset()
    m = Mesh(name)
    steps = Mesh('stair_steps')
    col = Collision()
    n = int(round(rise / 0.225))
    r = rise / n
    g = 0.25
    run = g * n
    # stringers
    for y in (0, width):
        p0 = Vector((0, y, 0))
        p1 = Vector((run, y, rise))
        m.beam(p0 + Vector((0, 0, -0.12)), p1 + Vector((0, 0, -0.12)), 0.03, 0.3, 'rust')
    for i in range(n):
        x = i * g
        z = (i + 1) * r
        steps.box(x, 0.02, z - 0.04, x + g + 0.02, width - 0.02, z, 'diamond')
        steps.box(x + g - 0.005, 0.02, z - 0.09, x + g + 0.02, width - 0.02, z - 0.04, 'rust')
    # handrails both sides
    for y in (-0.02, width + 0.02):
        m.beam((0, y, 0.95), (run, y, rise + 0.95), 0.045, 0.045, 'teal_paint')
        m.beam((0, y, 0.5), (run, y, rise + 0.5), 0.03, 0.03, 'teal_paint')
        for k in range(5):
            t = k / 4
            x, z = run * t, rise * t
            m.beam((x, y, z), (x, y, z + 0.95), 0.045, 0.045, 'teal_paint')
    m.finish(bevel=0.003, dirt_height=0.0)
    steps.finish(dirt_height=0.0)
    ang = math.atan2(rise, run)
    L = math.hypot(run, rise)
    mm = Matrix.Translation((run / 2, width / 2, rise / 2 - 0.12)) @ Matrix.Rotation(-ang, 4, 'Y')
    col.box_m(mm, (L, width, 0.1))
    for y in (-0.03, width + 0.03):
        mm = Matrix.Translation((run / 2, y, rise / 2 + 0.5)) @ Matrix.Rotation(-ang, 4, 'Y')
        col.box_m(mm, (L, 0.06, 1.0))
    export_module(name, surface='metal', description='%g 米高的铁楼梯，1.1 米宽、%g 米长，两边有扶手。原点在最下一级的起点、楼梯左侧边，沿 +X 方向往上走，楼梯朝 -Z 一侧展开。' % (rise, run), collision=col)


def column_steel(h=4.5):
    reset()
    m = Mesh('column_steel')
    col = Collision()
    i_beam(m, (0, 0, 0), (0, 0, h), 0.25, 0.25, up=Vector((1, 0, 0)))
    m.box(-0.2, -0.2, 0, 0.2, 0.2, 0.025, 'plates')
    m.box(-0.18, -0.18, h - 0.02, 0.18, 0.18, h, 'plates')
    for x in (-0.14, 0.14):
        for y in (-0.14, 0.14):
            m.cyl((x, y, 0.02), (x, y, 0.06), 0.018, 'steel_dark', seg=6)
    m.finish(bevel=0.003, dirt_height=0.6)
    col.box(-0.13, -0.13, 0, 0.13, 0.13, h)
    export_module('column_steel', surface='metal', description='4.5 米高的工字钢立柱，原点在柱脚中心。', collision=col)


if __name__ == '__main__':
    w = args()[0]
    {'roof_truss': roof_truss, 'roof_bay': roof_bay, 'crane_runway': crane_runway,
     'catwalk': lambda: catwalk('catwalk'), 'catwalk_end': lambda: catwalk('catwalk_end', rail_end=True),
     'catwalk_open': lambda: catwalk('catwalk_open', rail_open=False),
     'catwalk_broken': lambda: catwalk('catwalk_broken', broken=True),
     'catwalk_broken_flip': lambda: catwalk('catwalk_broken_flip', broken=True, flip=True),
     'catwalk_start': lambda: catwalk('catwalk_start', rail_start=True),
     'stair_steel': stair_steel, 'column_steel': column_steel}[w]()
