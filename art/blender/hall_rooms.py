"""Rooms, floors and the culvert of the pump station.

    blender -b --python art/blender/hall_rooms.py -- control_room
Names: control_room, control_console, breaker_room, switchboard, floor_slab, floor_trench,
       culvert_tunnel, culvert_outlet
"""
import random, math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from arch_lib import *
from arch_walls import steel_window


def window_band(frame, glass, x0, x1, y, z0, z1, n, rnd, broken=0.15, along='x'):
    """A row of steel-framed panes in a wall plane (x along the wall, or y along the wall)."""
    def P(a, z):
        return (a, y, z) if along == 'x' else (y, a, z)
    for i in range(n + 1):
        a = x0 + (x1 - x0) * i / n
        frame.beam(P(a, z0), P(a, z1), 0.07, 0.09, 'teal_paint', up=Vector((0, 1, 0)) if along == 'x' else Vector((1, 0, 0)))
    zm = z0 + (z1 - z0) * 0.62
    for z in (z0, zm, z1):
        frame.beam(P(x0, z), P(x1, z), 0.07, 0.09, 'teal_paint', up=Vector((0, 1, 0)) if along == 'x' else Vector((1, 0, 0)))
    for i in range(n):
        a0 = x0 + (x1 - x0) * i / n
        a1 = x0 + (x1 - x0) * (i + 1) / n
        for za, zb in ((z0, zm), (zm, z1)):
            if rnd.random() < broken:
                continue
            glass.quad(P(a0, za), P(a1, za), P(a1, zb), P(a0, zb), 'glass_dirty')


def control_room():
    """The operator's room in the corner of the hall, raised on columns. Origin at the hall's inner
    corner on the floor; the room fills X 0..6.6 and Godot Z 0..-5, its floor at 4.5 m."""
    reset()
    rnd = random.Random(7)
    m = Mesh('control_room')
    fr, gl = Mesh('cr_frames'), Mesh('cr_glass')
    col = Collision()
    W, D, F, H = 6.6, 5.0, 4.5, 3.2
    t = 0.2
    # floor slab with an edge beam, and the roof
    m.box(0.3, 0.3, F - 0.3, W, D, F, 'concrete_indoor')
    m.box(0.3, 0.3, F + H, W + 0.1, D + 0.1, F + H + 0.25, 'concrete')
    m.box(0.3, 0.3, F + H + 0.25, W + 0.1, D + 0.1, F + H + 0.4, 'concrete_dark')
    for x0, x1, y0, y1 in ((W - 0.3, W, 0.3, D), (0.3, W, D - 0.3, D)):
        m.box(x0, y0, F - 0.55, x1, y1, F - 0.3, 'concrete')
    # columns under the room
    for (x, y) in ((W - 0.2, D - 0.2), (W - 0.2, 1.4), (1.4, D - 0.2)):
        m.box(x - 0.13, y - 0.13, 0, x + 0.13, y + 0.13, F - 0.55, 'plates')
        m.box(x - 0.2, y - 0.2, 0, x + 0.2, y + 0.2, 0.05, 'plates')
        col.box(x - 0.13, y - 0.13, 0, x + 0.13, y + 0.13, F - 0.3)
    # north wall (y = D) and east wall (x = W): solid low part, windows, a lintel band
    sill, head = F + 1.0, F + 2.55
    m.box(0.3, D - t, F, W, D, sill, 'plaster')
    m.box(0.3, D - t, head, W, D, F + H, 'plaster')
    m.box(W - t, 0.3, F, W, D, sill, 'plaster')
    m.box(W - t, 0.3, head, W, D, F + H, 'plaster')
    # door in the east wall, Godot Z -1.1 .. -2.1 (Blender y 1.1 .. 2.1)
    d0, d1 = 1.1, 2.1
    m.box(W - t, 0.3, sill, W, d0, head, 'plaster')
    m.box(W - t, d1, sill, W, 2.6, head, 'plaster')
    m.box(W - t, d0, F + 2.12, W, d1, head, 'plaster')
    # carve the doorway out of the low wall; the cutter starts just above the floor, since a
    # cutter that shares the floor's top face can take the whole floor away with it
    ob = m.finish(bevel=0.01, dirt_height=0.0)
    cut(ob, (lambda c: (c.box(W - t - 0.1, d0, F + 0.002, W + 0.1, d1, F + 2.12, 'plaster'), c)[1])(Mesh('door')))
    trim = Mesh('cr_trim')
    trim.box(W - t - 0.03, d0 - 0.06, F, W + 0.03, d0, F + 2.18, 'teal_paint')
    trim.box(W - t - 0.03, d1, F, W + 0.03, d1 + 0.06, F + 2.18, 'teal_paint')
    trim.box(W - t - 0.03, d0 - 0.06, F + 2.12, W + 0.03, d1 + 0.06, F + 2.18, 'teal_paint')
    # window sills
    trim.box(0.3, D - t - 0.12, sill - 0.04, W - t, D + 0.04, sill, 'plates')
    trim.box(W - t - 0.12, 2.6, sill - 0.04, W + 0.04, D, sill, 'plates')
    trim.finish(bevel=0.004, dirt_height=0.0)
    window_band(fr, gl, 0.3, W - t, D - t / 2, sill, head, 6, rnd, along='x')
    window_band(fr, gl, 2.6, D - t, W - t / 2, sill, head, 2, rnd, along='y')
    fr.finish(dirt_height=0.0)
    gl.finish(dirt_height=0.0)
    # collision: floor, walls (windows count as wall), roof
    col.box(0.3, 0.3, F - 0.3, W, D, F)
    col.box(0.3, D - t, F, W, D, F + H)
    col.box(W - t, d1, F, W, D, F + H)
    col.box(W - t, 0.3, F, W, d0, F + H)
    col.box(W - t, d0, F + 2.12, W, d1, F + H)
    col.box(0.3, 0.3, F + H, W, D, F + H + 0.4)
    export_module('control_room', surface='concrete', description='泵房角落里架在立柱上的值班室，地板高 4.5 米。原点放在泵房内侧的墙角（地面高度），房间占 X 0 到 6.6、Z 0 到 -5。门洞在东墙上，Z -1.1 到 -2.1，正对南边的走道。', collision=col)


def control_console():
    """A long sloped control desk with gauges, switches and two screens. Origin at the floor,
    the back edge against a wall along X, the operator stands on the +Z side."""
    reset()
    rnd = random.Random(11)
    m = Mesh('control_console')
    col = Collision()
    L = 4.8
    D = 0.8
    # carcass with a sloped panel: profile in (y, z), y back (wall) to front
    prof = [(0, 0), (D, 0), (D, 0.72), (D - 0.05, 0.76), (0.35, 0.9), (0.0, 0.92)]
    m.prism([(-y, z) for y, z in prof], 0, L, 'teal_paint', matrix=Matrix.Rotation(math.radians(90), 4, 'Y') @ Matrix.Rotation(math.radians(90), 4, 'Z'))
    # kick plate
    m.box(0, -D + 0.08, 0, L, -D + 0.02, 0.1, 'steel_dark')
    # gauges and switches on the sloped face
    slope = math.atan2(0.9 - 0.76, D - 0.05 - 0.35)
    nrm = Vector((0, -math.sin(slope), math.cos(slope)))
    for i in range(10):
        x = 0.25 + i * (L - 0.5) / 9
        p = Vector((x, -0.6, 0.8)) + nrm * 0.005
        if i % 3 == 1:
            m.cyl(p, p + nrm * 0.04, 0.09, 'steel_dark', seg=16)
            m.cyl(p + nrm * 0.041, p + nrm * 0.045, 0.075, 'paper', seg=16)
        else:
            for k in range(3):
                q = p + Vector((-0.12 + k * 0.12, 0, 0))
                m.box(q.x - 0.02, q.y - 0.02, q.z, q.x + 0.02, q.y + 0.02, q.z + 0.05, 'rubber')
        # row of indicator lamps further back
        q = Vector((x, -0.3, 0.885))
        m.cyl(q, q + Vector((0, 0, 0.03)), 0.022, 'lamp_red' if rnd.random() < 0.3 else 'glass_frosted', seg=8)
    # two CRT monitors on the back edge
    for x in (0.3, L - 0.3):
        m.box(x - 0.2, -0.3, 0.92, x + 0.2, 0.05, 1.24, 'steel_dark')
        m.box(x - 0.16, -0.315, 0.96, x + 0.16, -0.3, 1.2, 'screen_green')
    # a mug and a pile of papers stay as separate props
    m.finish(bevel=0.006, dirt_height=0.3)
    col.box(0, -D, 0, L, 0, 0.92)
    export_module('control_console', surface='metal', description='带仪表、开关和两台绿屏显示器的斜面控制台，4.8 米长。原点在地面上、靠墙的一端，沿 +X 伸出，操作的人站在 +Z 一侧。', collision=col)


def breaker_room():
    """Small room behind the hall's east wall. Origin at the floor of the doorway, on the outer face
    of the hall wall; the room extends 4.5 m along +X, 2.5 m either side in Z."""
    reset()
    m = Mesh('breaker_room')
    col = Collision()
    L, Hh, t = 4.5, 3.0, 0.25
    m.box(-0.5, -2.5 - t, -0.3, L + t, 2.5 + t, 0, 'concrete_indoor')
    m.box(0, -2.5 - t, Hh, L + t, 2.5 + t, Hh + 0.25, 'concrete')
    m.box(L, -2.5 - t, 0, L + t, 2.5 + t, Hh, 'plaster')
    m.box(0, -2.5 - t, 0, L, -2.5, Hh, 'plaster')
    m.box(0, 2.5, 0, L, 2.5 + t, Hh, 'plaster')
    # threshold plate across the hall wall
    m.box(-0.5, -0.7, -0.02, 0.0, 0.7, 0.01, 'plates')
    # a beam across the ceiling with a cable tray
    m.box(0, -0.2, Hh - 0.35, L, 0.2, Hh, 'concrete_indoor')
    m.finish(bevel=0.01, dirt_height=0.7)
    col.box(-0.5, -2.5 - t, -0.3, L + t, 2.5 + t, 0)
    col.box(0, -2.5 - t, Hh, L + t, 2.5 + t, Hh + 0.25)
    col.box(L, -2.5 - t, 0, L + t, 2.5 + t, Hh)
    col.box(0, -2.5 - t, 0, L, -2.5, Hh)
    col.box(0, 2.5, 0, L, 2.5 + t, Hh)
    export_module('breaker_room', surface='concrete', description='泵房东墙外面的配电间，4.5 米深、5 米宽、3 米高。原点放在门洞底边、泵房墙的外侧面上（门洞中心），房间沿 +X 伸出，Z 方向两边各 2.5 米。', collision=col)


def switchboard():
    """A row of tall electrical cabinets with meters and knife switches. Origin at the floor against
    the wall, centred; faces +Z (Godot)."""
    reset()
    rnd = random.Random(3)
    m = Mesh('switchboard')
    col = Collision()
    L, D, Hh = 3.6, 0.6, 2.2
    n = 4
    for i in range(n):
        x0 = -L / 2 + i * L / n
        x1 = x0 + L / n
        m.box(x0 + 0.01, -D, 0.08, x1 - 0.01, 0, Hh, 'teal_paint')
        m.box(x0 + 0.06, -D - 0.015, 0.2, x1 - 0.06, -D, Hh - 0.15, 'teal_paint')
        # two meters
        for k, z in enumerate((1.75, 1.45)):
            x = (x0 + x1) / 2 + (-0.18 if k else 0.18)
            m.box(x - 0.12, -D - 0.05, z - 0.12, x + 0.12, -D - 0.01, z + 0.12, 'steel_dark')
            m.box(x - 0.1, -D - 0.052, z - 0.08, x + 0.1, -D - 0.05, z + 0.1, 'paper')
        # knife switch block
        m.box((x0 + x1) / 2 - 0.2, -D - 0.06, 0.95, (x0 + x1) / 2 + 0.2, -D - 0.015, 1.2, 'rubber')
        for k in range(3):
            x = (x0 + x1) / 2 - 0.12 + k * 0.12
            m.beam((x, -D - 0.06, 1.05), (x, -D - 0.26, 1.24), 0.025, 0.012, 'steel_dark', up=Vector((1, 0, 0)))
        # handle
        m.box(x1 - 0.12, -D - 0.06, 1.0, x1 - 0.09, -D - 0.015, 1.4, 'steel_dark')
        # warning plate
        m.box((x0 + x1) / 2 - 0.12, -D - 0.017, 0.5, (x0 + x1) / 2 + 0.12, -D - 0.015, 0.66, 'paint_yellow')
    m.box(-L / 2, -D - 0.02, 0, L / 2, 0, 0.08, 'steel_dark')
    m.box(-L / 2 - 0.02, -D - 0.03, Hh, L / 2 + 0.02, 0.0, Hh + 0.08, 'teal_paint')
    # cables going up into the ceiling
    for k in range(6):
        x = -L / 2 + 0.3 + k * (L - 0.6) / 5
        m.cyl((x, -0.25, Hh + 0.08), (x, -0.25, Hh + 0.75), 0.03, 'rubber', seg=8)
    m.finish(bevel=0.005, dirt_height=0.5)
    col.box(-L / 2, -D, 0, L / 2, 0, Hh + 0.08)
    export_module('switchboard', surface='metal', description='一排配电柜，带电表和闸刀，3.6 米宽、2.2 米高。原点在地面上、靠墙的中点，正面朝 +Z。', collision=col)


def floor_slab(trench=False):
    """6 x 6 m of concrete floor, 0.4 m thick. Origin at the top of the corner, extends +X and Godot -Z."""
    reset()
    name = 'floor_trench' if trench else 'floor_slab'
    m = Mesh(name)
    col = Collision()
    W = 12.0 if trench else 6.0
    D = 6.0
    if not trench:
        m.box(0, 0, -0.4, W, D, 0, 'concrete')
        # a drain channel with a cast iron grate across the middle
        ob = m.finish(dirt_height=0.0)
        cut(ob, (lambda c: (c.box(0.0, 2.85, -0.25, W, 3.15, 0.1, 'concrete'), c)[1])(Mesh('ch')))
        g = Mesh('grate')
        g.box(0.0, 2.85, -0.04, W, 3.15, -0.02, 'grating')
        g.box(0.0, 2.84, -0.25, W, 2.86, 0.0, 'rust')
        g.box(0.0, 3.14, -0.25, W, 3.16, 0.0, 'rust')
        g.finish(dirt_height=0.0)
        col.box(0, 0, -0.4, W, D, 0)
    else:
        # floor with a 4 m wide sloping trench from the culvert (y = D) 3.5 m into the hall
        cx = W / 2
        m.box(0, 0, -0.9, W, D, 0, 'concrete')
        ob = m.finish(dirt_height=0.0)
        c = Mesh('trench')
        c.prism([(cx - 2.0, D + 0.1), (cx + 2.0, D + 0.1), (cx + 2.0, D - 3.5), (cx - 2.0, D - 3.5)], -0.5, 0.1, 'concrete')
        cut(ob, c)
        e = Mesh('edges')
        e.box(cx - 2.05, D - 3.5, -0.5, cx + 2.05, D - 3.45, 0.0, 'plates')
        e.box(cx - 2.05, D - 3.5, -0.02, cx - 1.98, D, 0.005, 'plates')
        e.box(cx + 1.98, D - 3.5, -0.02, cx + 2.05, D, 0.005, 'plates')
        # steps down at one side
        for k in range(2):
            e.box(cx - 2.0, D - 3.45, -0.5, cx - 1.0, D - 3.45 + 0.35 * (2 - k), -0.5 + 0.17 * (k + 1), 'concrete')
        e.finish(dirt_height=0.0)
        col.box(0, 0, -0.9, cx - 2.0, D, 0)
        col.box(cx + 2.0, 0, -0.9, W, D, 0)
        col.box(cx - 2.0, 0, -0.9, cx + 2.0, D - 3.5, 0)
        col.box(cx - 2.0, D - 3.5, -0.9, cx + 2.0, D, -0.5)
        col.box(cx - 2.0, D - 3.45, -0.5, cx - 1.0, D - 2.75, -0.33)
        col.box(cx - 2.0, D - 3.45, -0.5, cx - 1.0, D - 3.1, -0.16)
    desc = '6×6 米的水泥地面，中间有一条带铸铁箅子的排水沟。原点在地面顶面的一角，沿 +X 和 -Z 伸出。' if not trench else \
        '12×6 米的水泥地面，-Z 一侧中间有一条 4 米宽、0.5 米深的沟槽通向涵洞，旁边有两级台阶。原点在地面顶面的一角，沿 +X 和 -Z 伸出。'
    export_module(name, surface='concrete', description=desc, collision=col)


def culvert_tunnel(outlet=False):
    """4 m of round concrete culvert. Origin at the invert (lowest point) at the start; runs along
    Godot -Z. The inside is 3.8 m across with a raised ledge on one side."""
    reset()
    name = 'culvert_outlet' if outlet else 'culvert_tunnel'
    m = Mesh(name)
    col = Collision()
    R, T, L = 1.9, 0.3, 4.0
    seg = 28
    zc = R
    outer = [((R + T) * math.cos(2 * math.pi * k / seg), (R + T) * math.sin(2 * math.pi * k / seg)) for k in range(seg)]
    inner = [(R * math.cos(2 * math.pi * k / seg), R * math.sin(2 * math.pi * k / seg)) for k in range(seg)]
    for k in range(seg):
        j = (k + 1) % seg
        a, b = inner[k], inner[j]
        c, d = outer[j], outer[k]
        # quad strip of the ring extruded along y
        for (p, q) in ((a, b),):
            pass
        vs0 = [Vector((p[0], 0, zc + p[1])) for p in (a, b, c, d)]
        vs1 = [Vector((p[0], L, zc + p[1])) for p in (a, b, c, d)]
        bv0 = [m.bm.verts.new(v) for v in vs0]
        bv1 = [m.bm.verts.new(v) for v in vs1]
        fs = [m.bm.faces.new((bv0[1], bv0[0], bv1[0], bv1[1])),   # inner surface
              m.bm.faces.new((bv0[3], bv0[2], bv1[2], bv1[3]))]   # outer surface
        if not outlet:
            fs += [m.bm.faces.new((bv0[0], bv0[1], bv0[2], bv0[3])), m.bm.faces.new((bv1[3], bv1[2], bv1[1], bv1[0]))]
        m._tag(fs, 'concrete_dark')
    # flat floor of the channel and a ledge walkway on the +X side
    m.box(-1.2, 0, 0.0, 1.2, L, 0.18, 'concrete')
    m.box(0.85, 0, 0.18, 1.6, L, 0.55, 'concrete')
    # ring joint every segment and a cable on brackets
    for y in (0.02, L - 0.02):
        for k in range(seg):
            a, b = inner[k], inner[(k + 1) % seg]
            m.beam((a[0] * 0.995, y, zc + a[1] * 0.995), (b[0] * 0.995, y, zc + b[1] * 0.995), 0.03, 0.03, 'concrete')
    for y in (0.8, 2.8):
        m.box(-1.7, y - 0.03, 2.4, -1.45, y + 0.03, 2.45, 'rust')
    m.cyl((-1.55, 0, 2.47), (-1.55, L, 2.47), 0.04, 'rubber', seg=8)
    if outlet:
        # the mouth: a heavy concrete collar and a grille of bent bars
        for k in range(seg):
            a, b = outer[k], outer[(k + 1) % seg]
            m.beam((a[0] * 1.08, L - 0.2, zc + a[1] * 1.08), (b[0] * 1.08, L - 0.2, zc + b[1] * 1.08), 0.5, 0.45, 'concrete')
        rnd = random.Random(2)
        for i in range(-6, 7):
            x = i * 0.27
            h = math.sqrt(max(R * R - x * x, 0))
            if i in (1, 2):
                # two bars bent aside, wide enough to slip through
                m.beam((x, L - 0.3, zc - h + 0.15), (x + (0.35 if i == 2 else 0.15), L - 0.6, zc - 0.2), 0.05, 0.05, 'rust_heavy')
                continue
            m.beam((x, L - 0.3, zc - h + 0.15), (x, L - 0.3, zc + h - 0.05), 0.05, 0.05, 'rust_heavy')
        for z in (0.9, 2.6):
            h = math.sqrt(max(R * R - (z - zc) ** 2, 0))
            m.beam((-h + 0.05, L - 0.3, z), (0.15, L - 0.3, z), 0.06, 0.06, 'rust_heavy')
            m.beam((0.65, L - 0.3, z), (h - 0.05, L - 0.3, z), 0.06, 0.06, 'rust_heavy')
    m.finish(bevel=0.0, dirt_height=0.8)
    col.box(-1.2, 0, -0.2, 1.2, L, 0.18)
    col.box(0.85, 0, 0.18, 1.6, L, 0.55)
    for k in range(10):
        a = math.radians(-10 + k * 200 / 9)
        c = Vector((math.cos(a) * (R + 0.15), L / 2, zc + math.sin(a) * (R + 0.15)))
        mm = Matrix.Translation(c) @ Matrix.Rotation(-a - math.pi / 2, 4, 'Y')
        col.box_m(mm, (1.4, L, 0.3))
    for side in (-1, 1):
        c = Vector((side * (R + 0.1), L / 2, zc - 0.9))
        col.box_c(tuple(c), (0.4, L, 2.0))
    desc = '4 米长的一段圆形混凝土涵洞，内径 3.8 米，一侧有一条高起的检修台。原点在洞底（最低点）、这一段的起点，沿 -Z 方向伸出。'
    if outlet:
        desc = '涵洞的出水口：一圈厚混凝土口和一排铁栅栏，中间两根被掰弯了，人能侧身钻过去。' + desc[desc.index('原点'):]
    export_module(name, surface='concrete', description=desc, collision=col)


if __name__ == '__main__':
    w = args()[0]
    {'control_room': control_room, 'control_console': control_console, 'breaker_room': breaker_room,
     'switchboard': switchboard, 'floor_slab': floor_slab, 'floor_trench': lambda: floor_slab(True),
     'culvert_tunnel': culvert_tunnel, 'culvert_outlet': lambda: culvert_tunnel(True)}[w]()
