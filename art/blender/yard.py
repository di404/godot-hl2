"""The rail yard at the foot of the water tower: walls, gate, track, platform, canopy and the train.

    blender -b --python art/blender/yard.py -- rail_track
"""
import random, math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from arch_lib import *
from arch_steel import i_beam


def yard_wall(L=6.0, H=3.6):
    """Brick boundary wall with piers and a concrete cap. Origin at the ground at the start;
    runs +X, faces Godot +Z."""
    reset()
    m = Mesh('yard_wall')
    col = Collision()
    m.box(0, 0, 0.4, L, 0.4, H, 'brick')
    m.box(0, -0.03, 0, L, 0.43, 0.4, 'concrete_dark')
    m.box(-0.05, -0.08, H, L + 0.05, 0.48, H + 0.15, 'concrete')
    for x in (0.0, L / 2):
        m.box(x, -0.15, 0.4, x + 0.5, 0.55, H + 0.2, 'brick')
        m.box(x - 0.05, -0.2, H + 0.2, x + 0.55, 0.6, H + 0.35, 'concrete')
    # broken bottle glass along the top is suggested by a row of dark shards
    rnd = random.Random(3)
    for k in range(18):
        x = 0.6 + k * (L - 1.2) / 17
        m.beam((x, 0.2, H + 0.15), (x + rnd.uniform(-0.04, 0.04), 0.2 + rnd.uniform(-0.04, 0.04), H + 0.15 + rnd.uniform(0.08, 0.16)), 0.03, 0.01, 'glass_dirty')
    m.finish(bevel=0.01, dirt_height=1.0)
    col.box(0, -0.15, 0, L, 0.55, H + 0.35)
    export_module('yard_wall', surface='concrete', description='货场的砖围墙，6 米一段，3.6 米高，两头有砖墩。原点在地面上、墙的起点，沿 +X 伸出，正面朝 +Z。', collision=col)


def yard_gate():
    """Two tall brick gate piers 4.4 m apart with an iron arch carrying a sign. Origin at the
    ground in the middle of the opening; the wall runs along X, the street side faces Godot +Z."""
    reset()
    m = Mesh('yard_gate')
    col = Collision()
    for s in (-1, 1):
        x = s * 2.6
        m.box(x - 0.4, -0.4, 0, x + 0.4, 0.4, 4.6, 'brick')
        m.box(x - 0.48, -0.48, 0, x + 0.48, 0.48, 0.5, 'concrete_dark')
        m.box(x - 0.5, -0.5, 4.6, x + 0.5, 0.5, 4.8, 'concrete')
        m.cyl((x, 0, 4.8), (x, 0, 5.2), 0.3, 'concrete', seg=16, r1=0.05)
        col.box(x - 0.48, -0.48, 0, x + 0.48, 0.48, 4.8)
        # hinge pins and a torn-off gate leaf leaning against the pier
        for z in (0.8, 2.6):
            m.cyl((x - s * 0.42, -0.1, z), (x - s * 0.42, -0.1, z + 0.15), 0.05, 'rust_heavy', seg=8)
    # iron arch with a sign plate
    path = [(2.2 * math.cos(math.pi * k / 16), 0.0, 5.3 + 0.9 * math.sin(math.pi * k / 16)) for k in range(17)]
    m.sweep([(0.04 * math.cos(t * math.pi / 3), 0.04 * math.sin(t * math.pi / 3)) for t in range(6)], path, 'rust_heavy', up=Vector((0, 1, 0)))
    m.beam((-2.2, 0, 5.3), (2.2, 0, 5.3), 0.05, 0.05, 'rust_heavy')
    m.box(-1.5, -0.03, 5.4, 1.5, 0.03, 6.0, 'rust_heavy')
    for k in range(9):
        x = -2.0 + k * 0.5
        m.beam((x, 0, 5.3), (x, 0, 5.3 + 0.9 * math.sqrt(max(1 - (x / 2.2) ** 2, 0))), 0.03, 0.03, 'rust_heavy')
    # one gate leaf fallen flat on the ground inside the yard
    leaf = Mesh('leaf')
    leaf.box(-2.1, -3.2, 0.02, 0.0, -2.9, 0.1, 'rust_heavy')
    for k in range(8):
        x = -2.0 + k * 0.27
        leaf.box(x - 0.02, -5.0, 0.03, x + 0.02, -2.9, 0.08, 'rust_heavy')
    leaf.box(-2.1, -5.1, 0.02, 0.0, -4.95, 0.1, 'rust_heavy')
    leaf.finish(dirt_height=0.0)
    m.finish(bevel=0.01, dirt_height=1.0)
    export_module('yard_gate', surface='concrete', description='货场大门：两根 4.6 米高的砖门墩，相距 4.4 米，上面是一道挂着铁牌的铁拱。原点在门洞中间的地面上，围墙沿 X 方向，朝街的一面是 +Z。', collision=col)


def rail_track(L=6.0):
    """Ballast, sleepers and two rails. Origin at the top of the rails' centre line at the start;
    runs +X. Gauge 1.52 m."""
    reset()
    rnd = random.Random(5)
    m = Mesh('rail_track')
    col = Collision()
    g = 1.52 / 2
    # ballast bed
    m.prism([(0, -2.2), (L, -2.2), (L, 2.2), (0, 2.2)], -0.55, -0.4, 'cobble')
    bed = [(-2.2, -0.55), (2.2, -0.55), (1.7, -0.25), (-1.7, -0.25)]
    for x0 in (0.0,):
        pass
    m.prism([(0, -2.2), (L, -2.2), (L, 2.2), (0, 2.2)], -0.4, -0.3, 'cobble')
    n = int(L / 0.6)
    for k in range(n):
        x = k * L / n + 0.3 + rnd.uniform(-0.03, 0.03)
        m.box(x - 0.12, -1.35, -0.32, x + 0.12, 1.35, -0.17, 'planks')
    for y in (-g, g):
        m.box(0, y - 0.07, -0.17, L, y + 0.07, -0.15, 'steel_dark')
        m.box(0, y - 0.01, -0.15, L, y + 0.01, -0.04, 'rust')
        m.box(0, y - 0.035, -0.04, L, y + 0.035, 0.0, 'steel_dark')
    m.finish(dirt_height=0.0)
    col.box(0, -2.2, -0.55, L, 2.2, -0.3)
    export_module('rail_track', surface='concrete', description='6 米一段的铁轨：道砟、枕木和两条钢轨，轨距 1.52 米。原点在两条轨中线、轨面高度的起点，沿 +X 伸出。', collision=col)


def platform(L=6.0, W=4.0, H=1.25):
    """Passenger platform. Origin at the top of the track-side edge at the start; runs +X,
    extends W toward Godot -Z (away from the track)."""
    reset()
    m = Mesh('platform')
    col = Collision()
    m.box(0, 0.05, -H, L, W, -0.08, 'concrete_dark')
    m.box(0, 0.0, -0.08, L, W, 0.0, 'concrete')
    m.box(0, -0.12, -0.18, L, 0.35, 0.0, 'concrete_light')
    m.box(0, 0.35, -0.005, L, 0.5, 0.003, 'paint_yellow')
    m.finish(bevel=0.01, dirt_height=0.0)
    col.box(0, -0.12, -H, L, W, 0)
    export_module('platform', surface='concrete', description='站台，6 米一段，4 米宽，1.25 米厚，边上有黄线。原点在临轨一侧边缘的顶面、这一段的起点，沿 +X 伸出，站台朝 -Z 一侧延伸。', collision=col)


def canopy(L=6.0, W=4.0, H=3.6):
    """Station canopy bay: two cast-iron columns and a sloping corrugated roof. Origin at the
    platform surface on the track side at the start; runs +X over the platform toward Godot -Z."""
    reset()
    m = Mesh('canopy')
    col = Collision()
    yc = W - 0.8
    for x in (0.3,):
        m.cyl((x, yc, 0), (x, yc, H), 0.09, 'teal_paint', seg=12)
        m.cyl((x, yc, 0), (x, yc, 0.35), 0.16, 'teal_paint', seg=12)
        m.cyl((x, yc, H - 0.25), (x, yc, H), 0.13, 'teal_paint', seg=12)
        m.beam((x, yc, H - 0.6), (x, 0.4, H + 0.25), 0.08, 0.16, 'teal_paint')
        m.beam((x, yc, H - 0.6), (x, W + 0.3, H + 0.55), 0.08, 0.16, 'teal_paint')
        col.cylinder(x, yc, 0, H, 0.12)
    m.beam((0, 0.4, H + 0.25), (L, 0.4, H + 0.25), 0.1, 0.18, 'teal_paint')
    m.beam((0, yc, H), (L, yc, H), 0.12, 0.25, 'teal_paint')
    # roof sheets and a fretted valance on the track side
    a, b = Vector((0, 0.2, H + 0.32)), Vector((L, 0.2, H + 0.32))
    c, d = Vector((L, W + 0.4, H + 0.62)), Vector((0, W + 0.4, H + 0.62))
    m.quad(a, b, c, d, 'corrugated')
    m.quad(a - Vector((0, 0, 0.03)), d - Vector((0, 0, 0.03)), c - Vector((0, 0, 0.03)), b - Vector((0, 0, 0.03)), 'corrugated')
    for k in range(int(L / 0.25)):
        x = k * 0.25
        m.prism([(x, 0.18), (x + 0.25, 0.18), (x + 0.25, 0.2), (x, 0.2)], H + 0.02, H + 0.32, 'planks')
        m.prism([(x + 0.05, 0.17), (x + 0.2, 0.17), (x + 0.2, 0.18), (x + 0.05, 0.18)], H - 0.08, H + 0.02, 'planks')
    m.finish(bevel=0.003, dirt_height=0.0)
    export_module('canopy', surface='metal', description='站台雨棚的一跨：铸铁柱和一片斜铺的波纹铁皮屋面，靠轨道一侧挂着木花边。原点在站台面上、临轨一侧的起点，沿 +X 伸出。', collision=col)


def buffer_stop():
    reset()
    m = Mesh('buffer_stop')
    col = Collision()
    g = 0.76
    for y in (-g, g):
        m.beam((0, y, 0.0), (0, y, 1.0), 0.2, 0.25, 'rust_heavy')
        m.beam((0, y, 1.0), (1.6, y, -0.1), 0.15, 0.2, 'rust_heavy')
        m.cyl((-0.05, y * 1.15, 0.75), (-0.4, y * 1.15, 0.75), 0.17, 'rust_heavy', seg=12)
        m.cyl((-0.4, y * 1.15, 0.75), (-0.45, y * 1.15, 0.75), 0.25, 'steel_dark', seg=16)
    m.box(-0.1, -g - 0.4, 0.55, 0.15, g + 0.4, 1.0, 'paint_red')
    m.box(-0.11, -g - 0.4, 0.68, 0.16, g + 0.4, 0.86, 'concrete_light')
    m.finish(bevel=0.005, dirt_height=0.0)
    col.box(-0.45, -g - 0.4, -0.2, 1.6, g + 0.4, 1.0)
    export_module('buffer_stop', surface='metal', description='铁轨尽头的车挡。原点在轨面高度、轨道中线上，缓冲器朝 -X。', collision=col)


def bogie(m, x, z=0.0):
    """Two-axle bogie at x, wheels sitting on rails at height z."""
    g = 0.76
    for ax in (-1.1, 1.1):
        for y in (-g, g):
            m.cyl((x + ax, y - 0.06, z + 0.48), (x + ax, y + 0.06, z + 0.48), 0.48, 'steel_dark', seg=20)
            m.cyl((x + ax, y - 0.02 * (1 if y > 0 else -1) * 0, z + 0.48), (x + ax, y + (0.12 if y > 0 else -0.12), z + 0.48), 0.18, 'rust', seg=10)
        m.cyl((x + ax, -g, z + 0.48), (x + ax, g, z + 0.48), 0.07, 'steel_dark', seg=8)
    for y in (-g - 0.18, g + 0.18):
        m.box(x - 1.6, y - 0.08, z + 0.3, x + 1.6, y + 0.08, z + 0.75, 'steel_dark')
        for ax in (-1.1, 1.1):
            m.cyl((x + ax - 0.15, y, z + 0.9), (x + ax + 0.15, y, z + 0.9), 0.12, 'rust', seg=10)
    m.box(x - 0.4, -g - 0.2, z + 0.75, x + 0.4, g + 0.2, z + 0.95, 'steel_dark')


def locomotive():
    """Diesel locomotive. Origin at rail level on the centre line, in the middle; nose toward -X."""
    reset()
    m = Mesh('locomotive')
    L, W = 15.0, 3.0
    z0 = 1.15
    m.box(-L / 2, -W / 2, z0, L / 2, W / 2, z0 + 0.35, 'steel_dark')
    # cab at the front (-X), long hood behind
    cab0, cab1 = -L / 2 + 0.6, -L / 2 + 3.6
    m.box(cab0, -W / 2 + 0.05, z0 + 0.35, cab1, W / 2 - 0.05, z0 + 3.0, 'teal_paint')
    m.box(cab0 - 0.1, -W / 2, z0 + 3.0, cab1 + 0.1, W / 2, z0 + 3.2, 'teal_paint')
    m.box(-L / 2, -W / 2 + 0.3, z0 + 0.35, cab0, W / 2 - 0.3, z0 + 1.6, 'teal_paint')
    m.box(cab1, -W / 2 + 0.35, z0 + 0.35, L / 2 - 0.6, W / 2 - 0.35, z0 + 2.5, 'teal_paint')
    m.box(cab1, -W / 2 + 0.4, z0 + 2.5, L / 2 - 0.6, W / 2 - 0.4, z0 + 2.7, 'teal_paint')
    # louvres along the hood and two exhaust stacks
    for k in range(12):
        x = cab1 + 0.5 + k * 0.85
        for s in (-1, 1):
            m.box(x - 0.3, s * (W / 2 - 0.36) - 0.01, z0 + 1.2, x + 0.3, s * (W / 2 - 0.34), z0 + 2.2, 'steel_dark')
    for x in (cab1 + 2.0, cab1 + 6.0):
        m.cyl((x, 0, z0 + 2.7), (x, 0, z0 + 3.1), 0.16, 'steel_dark', seg=12)
    # yellow stripe and buffers, headlamps
    m.box(-L / 2 - 0.01, -W / 2 - 0.01, z0 + 0.6, L / 2 + 0.01, W / 2 + 0.01, z0 + 0.85, 'paint_yellow')
    for s in (-1, 1):
        for y in (-0.9, 0.9):
            m.cyl((s * L / 2, y, z0 + 0.15), (s * (L / 2 + 0.45), y, z0 + 0.15), 0.13, 'steel_dark', seg=10)
            m.cyl((s * (L / 2 + 0.45), y, z0 + 0.15), (s * (L / 2 + 0.5), y, z0 + 0.15), 0.22, 'steel_dark', seg=14)
        m.box(s * L / 2 - 0.05, -W / 2 + 0.1, z0 - 0.4, s * L / 2 + 0.05, W / 2 - 0.1, z0 + 0.0, 'paint_yellow')
    # handrails along the walkway
    for s in (-1, 1):
        m.beam((cab1, s * (W / 2 - 0.08), z0 + 1.35), (L / 2 - 0.5, s * (W / 2 - 0.08), z0 + 1.35), 0.04, 0.04, 'paint_yellow')
    bogie(m, -L / 2 + 3.2)
    bogie(m, L / 2 - 3.2)
    m.box(-2.5, -1.0, 0.45, 2.5, 1.0, z0, 'steel_dark')
    ob = m.finish(bevel=0.01, dirt_height=0.0)
    for s in (-1, 1):
        w = Mesh('win')
        w.box(cab0 + 0.4, s * W / 2 - 0.3, z0 + 1.8, cab1 - 0.4, s * W / 2 + 0.3, z0 + 2.6, 'teal_paint')
        cut(ob, w)
    w = Mesh('front')
    w.box(cab0 - 0.3, -1.1, z0 + 1.9, cab0 + 0.3, 1.1, z0 + 2.7, 'teal_paint')
    cut(ob, w)
    g = Mesh('glass')
    g.quad((cab0, -1.1, z0 + 1.9), (cab0, 1.1, z0 + 1.9), (cab0, 1.1, z0 + 2.7), (cab0, -1.1, z0 + 2.7), 'glass_dirty')
    for s in (-1, 1):
        g.quad((cab0 + 0.4, s * W / 2, z0 + 1.8), (cab1 - 0.4, s * W / 2, z0 + 1.8), (cab1 - 0.4, s * W / 2, z0 + 2.6), (cab0 + 0.4, s * W / 2, z0 + 2.6), 'glass_dirty')
    g.finish(dirt_height=0.0)
    b = Mesh('Bulb')
    for y in (-0.8, 0.8):
        b.cyl((-L / 2 - 0.02, y, z0 + 1.1), (-L / 2 - 0.08, y, z0 + 1.1), 0.12, 'lamp_warm', seg=12)
    b.cyl((cab0 - 0.12, 0, z0 + 3.05), (cab0 - 0.2, 0, z0 + 3.05), 0.15, 'lamp_warm', seg=12)
    b.finish(dirt_height=0.0)
    export_module('locomotive', folder='', surface='metal')


def wagon():
    """Passenger coach with an open door in the middle. Origin at rail level on the centre line,
    in the middle. Floor at 1.25 m. The open door is on the Godot +Z side, at X -0.5 .. 0.5."""
    reset()
    m = Mesh('wagon')
    L, W, H = 20.0, 3.0, 2.6
    z0 = 1.15
    t = 0.08
    m.box(-L / 2, -W / 2, z0, L / 2, W / 2, z0 + 0.12, 'steel_dark')
    m.box(-L / 2, -W / 2, z0 + 0.12, L / 2, W / 2, z0 + 0.14, 'planks')
    # side walls with a window band, the roof as a shallow arc
    for s in (-1, 1):
        y = s * (W / 2 - t / 2)
        m.box(-L / 2, y - t / 2, z0 + 0.12, L / 2, y + t / 2, z0 + 0.95, 'teal_paint')
        m.box(-L / 2, y - t / 2, z0 + 2.2, L / 2, y + t / 2, z0 + H, 'teal_paint')
        for k in range(11):
            x = -L / 2 + 0.9 + k * 1.82
            m.box(x - 0.18, y - t / 2, z0 + 0.95, x + 0.18, y + t / 2, z0 + 2.2, 'teal_paint')
    for s in (-1, 1):
        m.box(s * L / 2 - t / 2 * s - t / 2, -W / 2, z0 + 0.12, s * L / 2 - t / 2 * s + t / 2, W / 2, z0 + H, 'teal_paint')
    arc = []
    for k in range(13):
        a = math.pi * k / 12
        arc.append((math.cos(a) * W / 2, z0 + H + math.sin(a) * 0.45))
    roof = Mesh('wagon_roof')
    for k in range(12):
        (y0, za), (y1, zb) = arc[k], arc[k + 1]
        # outer sheet faces up and out, the ceiling lining faces down into the coach
        roof.quad((-L / 2 - 0.1, y1, zb), (L / 2 + 0.1, y1, zb), (L / 2 + 0.1, y0, za), (-L / 2 - 0.1, y0, za), 'corrugated')
        roof.quad((-L / 2, y0, za - 0.05), (L / 2, y0, za - 0.05), (L / 2, y1, zb - 0.05), (-L / 2, y1, zb - 0.05), 'plaster')
    roof.finish(dirt_height=0.0, recalc=False)
    m.box(-L / 2 - 0.01, -W / 2 - 0.01, z0 + 0.6, L / 2 + 0.01, W / 2 + 0.01, z0 + 0.7, 'paint_yellow')
    ob = m.finish(bevel=0.005, dirt_height=0.0)
    # the open door in the middle of the +Z side
    d = Mesh('door')
    d.box(-0.5, -W / 2 - 0.3, z0 + 0.14, 0.5, -W / 2 + 0.3, z0 + 2.15, 'teal_paint')
    cut(ob, d)
    inner = Mesh('inside')
    # benches facing each other, luggage racks, a lamp row
    for k in range(8):
        x = -L / 2 + 1.5 + k * 2.0
        for s in (-1, 1):
            if s < 0 and abs(x) < 1.2:
                continue  # keep the doorway clear
            y = s * (W / 2 - 0.55)
            inner.box(x - 0.25, y - 0.4, z0 + 0.14, x + 0.25, y + 0.4, z0 + 0.6, 'planks')
            inner.box(x + 0.15, y - 0.4, z0 + 0.6, x + 0.25, y + 0.4, z0 + 1.15, 'planks')
            inner.box(x - 0.9, s * (W / 2 - 0.2) - 0.2, z0 + 2.3, x + 0.9, s * (W / 2 - 0.2) + 0.2, z0 + 2.33, 'steel_dark')
    inner.box(-0.5, -W / 2 - 0.35, z0 - 0.3, 0.5, -W / 2 + 0.01, z0 - 0.25, 'diamond')
    inner.finish(dirt_height=0.0)
    g = Mesh('glass')
    for s in (-1, 1):
        y = s * (W / 2 - t / 2)
        for k in range(10):
            x0 = -L / 2 + 0.9 + k * 1.82 + 0.18
            x1 = x0 + 1.82 - 0.36
            if (k + (1 if s > 0 else 0)) % 4 == 3:
                continue
            if s < 0 and x0 < 0.5 and x1 > -0.5:
                continue  # no glass across the doorway
            g.quad((x0, y, z0 + 0.95), (x1, y, z0 + 0.95), (x1, y, z0 + 2.2), (x0, y, z0 + 2.2), 'glass_dirty')
    g.finish(dirt_height=0.0)
    under = Mesh('under')
    bogie(under, -L / 2 + 3.0)
    bogie(under, L / 2 - 3.0)
    for s in (-1, 1):
        for y in (-0.9, 0.9):
            under.cyl((s * L / 2, y, z0 + 0.15), (s * (L / 2 + 0.45), y, z0 + 0.15), 0.12, 'steel_dark', seg=10)
            under.cyl((s * (L / 2 + 0.45), y, z0 + 0.15), (s * (L / 2 + 0.5), y, z0 + 0.15), 0.2, 'steel_dark', seg=14)
    under.box(-4.0, -1.0, 0.55, 4.0, 1.0, z0, 'steel_dark')
    under.finish(dirt_height=0.0)
    b = Mesh('Bulb')
    for k in range(5):
        x = -L / 2 + 2 + k * 4
        b.cyl((x, 0, z0 + H + 0.3), (x, 0, z0 + H + 0.24), 0.12, 'lamp_warm', seg=10)
    b.finish(dirt_height=0.0)
    export_module('wagon', folder='', surface='metal')


def steps_concrete(W=2.4, rise=1.2, n=5):
    """Concrete steps up to a platform. Origin at the ground at the foot of the first step,
    centred; climbs toward Godot -Z."""
    reset()
    m = Mesh('steps_concrete')
    col = Collision()
    r = rise / n
    g = 0.32
    for k in range(n):
        m.box(-W / 2, k * g, 0, W / 2, n * g, (k + 1) * r, 'concrete')
        col.box(-W / 2, k * g, 0, W / 2, n * g, (k + 1) * r)
    for s in (-1, 1):
        m.box(s * W / 2 - 0.12 * (s > 0) - 0.0, 0, 0, s * W / 2 + 0.12 * (s < 0) * 0 + 0.0, n * g, 0.0, 'concrete')
        m.beam((s * (W / 2 - 0.08), 0.1, 0.95), (s * (W / 2 - 0.08), n * g, rise + 0.95), 0.045, 0.045, 'teal_paint')
        m.beam((s * (W / 2 - 0.08), 0.1, 0.0), (s * (W / 2 - 0.08), 0.1, 0.95), 0.045, 0.045, 'teal_paint')
    m.finish(bevel=0.01, dirt_height=0.0)
    export_module('steps_concrete', surface='concrete', description='上站台的水泥台阶，2.4 米宽、1.2 米高，两边有扶手。原点在第一级台阶前沿的地面中点，朝 -Z 方向往上走。', collision=col)


def ground_far(size=240.0, n=24):
    """A wide, slightly uneven sheet of trampled ground that runs out to the horizon, so the edge
    of the playable yard never shows. Origin in the middle; its top sits 5 cm under the origin."""
    reset()
    rnd = random.Random(11)
    m = Mesh('ground_far')
    col = Collision()
    step = size / n
    h = {}
    for i in range(n + 1):
        for j in range(n + 1):
            x, y = -size / 2 + i * step, -size / 2 + j * step
            r = max(abs(x), abs(y))
            # flat where the yard sits, gently rolling further out
            amp = 0.0 if r < 50 else min((r - 50) / 60.0, 1.0) * 0.6
            h[i, j] = -0.05 + rnd.uniform(-1, 1) * amp
    for i in range(n):
        for j in range(n):
            x0, y0 = -size / 2 + i * step, -size / 2 + j * step
            a = Vector((x0, y0, h[i, j]))
            b = Vector((x0 + step, y0, h[i + 1, j]))
            c = Vector((x0 + step, y0 + step, h[i + 1, j + 1]))
            d = Vector((x0, y0 + step, h[i, j + 1]))
            m.quad(a, b, c, d, 'concrete_dark')
    m.finish(dirt_height=0.0)
    col.box(-size / 2, -size / 2, -1.0, size / 2, size / 2, -0.05)
    export_module('ground_far', surface='concrete', description='一大片 240 米见方、略有起伏的空地，铺在关卡底下一直延伸到地平线，玩家走不到的远处就不会露出关卡的边。原点在正中，顶面比原点低 5 厘米。', collision=col)


def truck():
    """An old utility truck left parked in the street: a rounded cab, a flatbed with a canvas cover
    over hoops, spare wheel and jerrycans. Origin on the ground under the middle of the truck; the
    nose points +X."""
    reset()
    m = Mesh('truck')
    col = Collision()
    W = 2.3
    hw = W / 2
    # chassis rails and bumpers
    for y in (-0.55, 0.55):
        m.box(-3.2, y - 0.08, 0.55, 3.1, y + 0.08, 0.75, 'steel_dark')
    m.box(3.05, -hw + 0.05, 0.5, 3.25, hw - 0.05, 0.72, 'steel_dark')
    m.box(-3.3, -hw + 0.1, 0.55, -3.15, hw - 0.1, 0.7, 'steel_dark')
    # wheels: tyre, rim and hub, with mudguards over them
    for x in (2.1, -1.6, -2.55):
        for s_ in (-1, 1):
            y = s_ * (hw - 0.2)
            m.cyl((x, y - s_ * 0.16, 0.48), (x, y + s_ * 0.16, 0.48), 0.48, 'rubber', seg=20)
            m.cyl((x, y + s_ * 0.16, 0.48), (x, y + s_ * 0.18, 0.48), 0.28, 'rust', seg=16)
            m.cyl((x, y + s_ * 0.18, 0.48), (x, y + s_ * 0.24, 0.48), 0.1, 'steel_dark', seg=10)
    for s_ in (-1, 1):
        y = s_ * (hw - 0.2)
        arc = [(2.1 + 0.62 * math.cos(math.pi * k / 10), y, 0.48 + 0.62 * math.sin(math.pi * k / 10)) for k in range(11)]
        m.sweep([(-0.2, 0.0), (0.2, 0.0), (0.2, 0.03), (-0.2, 0.03)], arc, 'yellow_paint', up=Vector((0, 1, 0)))
    # cab: rounded bonnet in front, the cabin behind it
    m.box(1.75, -0.75, 0.75, 3.05, 0.75, 1.55, 'yellow_paint')
    m.cyl((1.75, 0, 1.55), (3.05, 0, 1.55), 0.75, 'yellow_paint', seg=20)
    m.box(1.75, -0.76, 0.75, 3.06, 0.76, 1.3, 'yellow_paint')
    m.box(3.02, -0.55, 0.85, 3.12, 0.55, 1.45, 'steel_dark')  # radiator grille
    for k in range(9):
        m.box(3.1, -0.5 + k * 0.125, 0.9, 3.14, -0.47 + k * 0.125, 1.4, 'rust')
    for y in (-0.6, 0.6):
        m.cyl((3.0, y, 1.35), (3.18, y, 1.35), 0.12, 'steel_dark', seg=14)
    m.box(0.15, -hw + 0.05, 0.75, 1.8, hw - 0.05, 2.55, 'yellow_paint')
    m.box(0.1, -hw, 2.55, 1.85, hw, 2.65, 'yellow_paint')
    ob = m.finish(bevel=0.03, dirt_height=1.2)
    for y0, y1 in ((-hw - 0.1, -hw + 0.2), (hw - 0.2, hw + 0.1)):
        w = Mesh('w')
        w.box(0.45, y0, 1.6, 1.55, y1, 2.35, 'yellow_paint')
        cut(ob, w)
    w = Mesh('wf')
    w.box(1.6, -0.95, 1.7, 2.0, 0.95, 2.35, 'yellow_paint')
    cut(ob, w)
    g = Mesh('truck_glass')
    for y in (-hw + 0.06, hw - 0.06):
        g.quad((0.45, y, 1.6), (1.55, y, 1.6), (1.55, y, 2.35), (0.45, y, 2.35), 'glass_dirty')
    g.quad((1.75, -0.95, 1.7), (1.75, 0.95, 1.7), (1.75, 0.95, 2.35), (1.75, -0.95, 2.35), 'glass_dirty')
    g.finish(dirt_height=0.0)
    lamps = Mesh('Bulb')
    for y in (-0.6, 0.6):
        lamps.cyl((3.17, y, 1.35), (3.19, y, 1.35), 0.1, 'glass_frosted', seg=14)
    lamps.finish(dirt_height=0.0)
    # flatbed with side boards, a canvas cover over three hoops, a spare wheel and two jerrycans
    bed = Mesh('truck_bed')
    bed.box(-3.3, -hw, 0.75, 0.05, hw, 0.9, 'planks')
    for y in (-hw, hw - 0.06):
        bed.box(-3.3, y, 0.9, 0.05, y + 0.06, 1.45, 'planks')
    bed.box(-3.3, -hw, 0.9, -3.24, hw, 1.45, 'planks')
    hoops = []
    for x in (-3.1, -1.6, -0.15):
        path = [(x, hw * math.cos(math.pi * k / 12), 1.45 + 1.1 * math.sin(math.pi * k / 12)) for k in range(13)]
        bed.sweep([(-0.025, -0.025), (0.025, -0.025), (0.025, 0.025), (-0.025, 0.025)], path, 'rust', up=Vector((1, 0, 0)))
    # the canvas: an outer layer facing out and a lining facing in, kept as built
    tarp = Mesh('truck_tarp')
    for k in range(12):
        a0, a1 = math.pi * k / 12, math.pi * (k + 1) / 12
        p = lambda a, x, r=0.0: Vector((x, (hw + 0.02 + r) * math.cos(a), 1.45 + (1.12 + r) * math.sin(a)))
        tarp.quad(p(a1, -3.25, 0.01), p(a1, 0.0, 0.01), p(a0, 0.0, 0.01), p(a0, -3.25, 0.01), 'cloth')
        tarp.quad(p(a0, -3.25), p(a0, 0.0), p(a1, 0.0), p(a1, -3.25), 'cloth')
    tarp.finish(dirt_height=0.0, recalc=False)
    bed.cyl((0.12, -0.4, 1.25), (0.32, -0.4, 1.25), 0.46, 'rubber', seg=18)
    for y in (0.25, 0.6):
        bed.box(-3.0, y, 0.9, -2.85, y + 0.32, 1.35, 'paint_red')
    bed.finish(bevel=0.01, dirt_height=0.0)
    col.box(-3.3, -hw, 0.3, 3.25, hw, 1.45)
    col.box(0.1, -hw, 1.45, 1.85, hw, 2.65)
    col.box(1.75, -0.8, 1.45, 3.05, 0.8, 2.25)
    col.box(-3.3, -hw, 1.45, 0.05, hw, 2.55)
    export_module('truck', surface='metal', description='街边停着的一辆旧工程卡车：圆头驾驶室，后面是蒙着帆布的平板车斗。原点在车底中间的地面上，车头朝 +X。', collision=col)


if __name__ == '__main__':
    w = args()[0]
    globals()[w]()
