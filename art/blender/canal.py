"""The canal: embankments, quays, warehouses, the lift bridge, the barge, the control house,
fences and the water tower on the far bank.

    blender -b --python art/blender/canal.py -- canal_wall
"""
import random, math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from arch_lib import *
from arch_walls import steel_window, arch_outline, opening_cutter, arch_ring, _arch_z
from arch_steel import i_beam, angle_iron, railing, stair_steel

WATER = -4.5
BED = -8.0


# --- embankment ------------------------------------------------------------------------------
def canal_wall(outlet=False):
    """6 m of stone embankment from the canal bed to the quay. Origin at the quay level on the
    canal-side face; runs +X, the face looks toward Godot +Z (over the water)."""
    reset()
    name = 'canal_wall_outlet' if outlet else 'canal_wall'
    L = 6.0
    m = Mesh(name)
    col = Collision()
    # battered stone face: 1.2 m thick at the bottom, 0.9 at the top
    pts = [(0, 0), (L, 0), (L, 1.4), (0, 1.4)]
    m.prism([(0, -0.05), (L, -0.05), (L, 1.4), (0, 1.4)], BED, -0.45, 'stone_wall')
    # granite coping with a rounded nose
    m.box(0, -0.25, -0.45, L, 1.0, 0, 'concrete_light')
    m.box(0, -0.28, -0.42, L, -0.25, -0.03, 'concrete_light')
    ob = m.finish(bevel=0.02, dirt_height=0.0)
    if outlet:
        cx, cz, r = L / 2, -4.6 + 1.9, 2.2
        circ = [(cx + r * math.cos(a * math.pi / 16), cz + r * math.sin(a * math.pi / 16)) for a in range(32)]
        cut(ob, opening_cutter(circ, -0.5, 1.6))
        t = Mesh('collar')
        ro, ri = r + 0.45, r
        for k in range(32):
            a0, a1 = k * math.pi / 16, (k + 1) * math.pi / 16
            pts = [(ri * math.cos(a0), ri * math.sin(a0)), (ri * math.cos(a1), ri * math.sin(a1)), (ro * math.cos(a1), ro * math.sin(a1)), (ro * math.cos(a0), ro * math.sin(a0))]
            t.prism(pts, -0.25, 1.4, 'concrete', matrix=Matrix.Translation((cx, 0, cz)) @ Matrix.Rotation(math.radians(90), 4, 'X'))
        # rust streaks: an iron flap hinge left over above the hole
        t.box(cx - 1.2, -0.3, cz + r + 0.3, cx + 1.2, -0.15, cz + r + 0.45, 'rust_heavy')
        t.finish(bevel=0.01, dirt_height=0.0)
    else:
        # a mooring ring and a drain spout
        t = Mesh('details')
        t.cyl((2.0, -0.1, -0.9), (2.0, 0.0, -0.9), 0.08, 'steel_dark', seg=10)
        ring = [(0.15 * math.cos(a * math.pi / 8) + 2.0, -0.12, -1.1 + 0.15 * math.sin(a * math.pi / 8)) for a in range(17)]
        t.sweep([(0.02 * math.cos(k * math.pi / 3), 0.02 * math.sin(k * math.pi / 3)) for k in range(6)], ring, 'rust_heavy', up=Vector((0, 1, 0)))
        t.cyl((4.6, 0.3, -1.9), (4.6, -0.35, -1.95), 0.12, 'rust', seg=12)
        t.finish(dirt_height=0.0)
    col.box(0, -0.28, BED, L, 1.4, 0)
    if outlet:
        col.boxes.pop()
        col.box(0, -0.28, BED, L / 2 - 2.2, 1.4, 0)
        col.box(L / 2 + 2.2, -0.28, BED, L, 1.4, 0)
        col.box(L / 2 - 2.2, -0.28, cz + r, L / 2 + 2.2, 1.4, 0)
        col.box(L / 2 - 2.2, -0.28, BED, L / 2 + 2.2, 1.4, cz - r)
    desc = '6 米长的石砌河堤，从河底一直到岸上，顶上压着一条花岗岩压顶。原点在岸面高度、临水一面的起点，沿 +X 伸出，临水面朝 +Z。'
    if outlet:
        desc = '开着涵洞出水口的一段河堤，圆洞直径 4.4 米，涵洞底比岸面低 4.6 米（略低于水面）。' + desc[desc.index('原点'):]
    export_module(name, surface='concrete', description=desc, collision=col)


def canal_ledge():
    """Narrow concrete ledge along the embankment just above the water. Origin at the ledge top
    against the wall; runs +X, 1.2 m wide toward Godot +Z."""
    reset()
    m = Mesh('canal_ledge')
    col = Collision()
    L = 6.0
    m.box(0, -1.2, -0.35, L, 0, 0, 'concrete')
    for x in (0.8, 3.0, 5.2):
        m.prism([(0, 0), (-1.0, 0), (0, -1.0)], x - 0.15, x + 0.15, 'concrete', matrix=Matrix.Translation((0, 0, -0.35)) @ Matrix.Rotation(math.radians(90), 4, 'Y') @ Matrix.Rotation(math.radians(90), 4, 'Z'))
    m.box(0, -1.22, -0.08, L, -1.18, 0.0, 'rust')
    m.finish(bevel=0.015, dirt_height=0.0)
    col.box(0, -1.2, -0.35, L, 0, 0)
    export_module('canal_ledge', surface='concrete', description='贴着河堤、刚好高出水面的窄水泥台，1.2 米宽。原点在台面上、靠墙一侧的起点，沿 +X 伸出，朝 +Z 一侧挑出去。', collision=col)


def quay(width=15.0, L=6.0, mat='cobble', name='quay_cobble'):
    """A strip of quay paving between the embankment and the buildings. Origin at the top surface
    on the canal edge; runs +X, extends `width` toward Godot -Z (away from the water)."""
    reset()
    m = Mesh(name)
    col = Collision()
    m.box(0, 0, -0.6, L, width, -0.02, 'concrete_dark')
    m.box(0, 0.0, -0.02, L, width, 0.0, mat)
    # a gutter of granite setts along the building side
    m.box(0, width - 0.6, -0.04, L, width, -0.005, 'concrete_light')
    m.finish(dirt_height=0.0)
    col.box(0, 0, -0.6, L, width, 0)
    export_module(name, surface='concrete', description='%g 米宽、%g 米长的一条岸边路面。原点在路面顶上、靠河一侧的起点，沿 +X 伸出，路面朝 -Z 一侧延伸。' % (width, L), collision=col)


def bollard():
    reset()
    m = Mesh('bollard')
    col = Collision()
    prof = [(0.0, 0.0), (0.22, 0.0), (0.2, 0.08), (0.15, 0.12), (0.15, 0.5), (0.22, 0.58), (0.24, 0.66), (0.18, 0.72), (0.0, 0.74)]
    rings = []
    for k in range(20):
        a = 2 * math.pi * k / 20
        rings.append([m.bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for r, z in prof])
    fs = []
    for k in range(20):
        r0, r1 = rings[k], rings[(k + 1) % 20]
        for j in range(len(prof) - 1):
            fs.append(m.bm.faces.new((r0[j], r1[j], r1[j + 1], r0[j + 1])))
    m._tag(fs, 'rust_heavy')
    m.finish(dirt_height=0.0)
    col.cylinder(0, 0, 0, 0.74, 0.2)
    export_module('bollard', folder='architecture', surface='metal', description='系船的铸铁桩。原点在底面中心。', collision=col)


# --- warehouses --------------------------------------------------------------------------------
def warehouse(kind='windows', seed=1):
    """6 m bay of a three-storey brick warehouse facade. Origin at the ground on the outside face;
    runs +X, the face looks toward Godot +Z. The block behind is 4 m deep with a parapet."""
    reset()
    rnd = random.Random(seed)
    name = {'windows': 'warehouse_bay', 'door': 'warehouse_door', 'blank': 'warehouse_blank', 'corner': 'warehouse_corner'}[kind]
    W, H, Dp = 6.0, 13.0, 4.0
    m = Mesh(name)
    col = Collision()
    m.box(0, 0, 0.8, W, Dp, H - 1.0, 'brick')
    m.box(0, -0.05, 0, W, Dp, 0.8, 'concrete_dark')
    # string courses and a corbelled cornice
    for z in (4.6, 8.6):
        m.box(0, -0.1, z, W, 0.0, z + 0.22, 'concrete_light')
    m.box(0, -0.25, H - 1.0, W, Dp, H - 0.7, 'concrete')
    for k in range(10):
        x = 0.3 + k * 0.6
        m.box(x - 0.12, -0.22, H - 1.25, x + 0.12, 0, H - 1.0, 'brick')
    m.box(0, 0, H - 0.7, W, 0.35, H, 'brick')
    m.box(0, -0.05, H, W, 0.4, H + 0.12, 'concrete')
    m.box(0, Dp - 0.3, H - 0.7, W, Dp, H, 'brick')
    m.box(0, 0, H - 1.0, W, Dp, H - 0.95, 'corrugated')
    # pilasters at the ends
    for x0, x1 in ((0, 0.45), (W - 0.45, W)):
        m.box(x0, -0.18, 0.8, x1, 0, H - 1.0, 'brick')
    ob = m.finish(bevel=0.012, dirt_height=1.6)
    trim = Mesh('trim')
    fr_all = Mesh('frames')
    gl_all = Mesh('glass')
    boards = Mesh('boards')
    if kind in ('windows', 'door', 'corner'):
        floors = (1.6, 5.4, 9.4) if kind != 'door' else (5.4, 9.4)
        for zi, z0 in enumerate(floors):
            for (x0, x1) in ((1.0, 2.6), (3.4, 5.0)):
                zs = z0 + 2.0
                cut(ob, opening_cutter(arch_outline(x0, x1, z0, zs, 0.3), -0.3, 0.45))
                trim.box(x0 - 0.08, -0.12, z0 - 0.12, x1 + 0.08, 0.1, z0, 'concrete_light')
                arch_ring(trim, x0, x1, zs, 0.3, -0.04, 0.3, thick=0.2, mat='brick')
                trim.box(x0 - 0.02, 0, z0, x0, 0.3, zs, 'concrete')
                trim.box(x1, 0, z0, x1 + 0.02, 0.3, zs, 'concrete')
                state = rnd.random()
                if state < 0.25:
                    # boarded up
                    for k in range(5):
                        zb = z0 + 0.2 + k * 0.45
                        boards.beam((x0 - 0.1, -0.06, zb + rnd.uniform(-0.1, 0.1)), (x1 + 0.1, -0.06, zb + rnd.uniform(-0.1, 0.1)), 0.04, 0.22, 'planks', up=Vector((0, 1, 0)))
                    trim.box(x0, 0.2, z0, x1, 0.25, zs, 'steel_dark')
                elif state < 0.4:
                    # dark empty hole
                    trim.box(x0, 0.3, z0, x1, 0.32, zs + 0.3, 'steel_dark')
                else:
                    fr, gl = steel_window(x0, x1, z0, zs, 0.3, 0.18, seed=rnd.randint(0, 999), broken=0.3)
                    fr_all.add(fr)
                    gl_all.add(gl)
                    trim.box(x0, 0.32, z0, x1, 0.34, zs + 0.3, 'steel_dark')
    if kind == 'door':
        x0, x1, z1 = 1.0, 5.0, 3.6
        cut(ob, opening_cutter([(x0, -0.1), (x1, -0.1), (x1, z1), (x0, z1)], -0.3, 0.45))
        trim.box(x0 - 0.3, -0.15, z1, x1 + 0.3, 0.1, z1 + 0.45, 'rust')
        # a rusted roller shutter, closed
        for k in range(int(z1 / 0.12)):
            z = k * 0.12
            trim.box(x0, 0.2, z, x1, 0.25 + (0.015 if k % 2 else 0), z + 0.11, 'corrugated')
        trim.box(x0 - 0.1, 0.05, 0, x0, 0.35, z1, 'rust')
        trim.box(x1, 0.05, 0, x1 + 0.1, 0.35, z1, 'rust')
    if kind == 'blank':
        # ghost of a painted sign and a downpipe
        trim.box(0.9, -0.01, 6.0, 5.1, 0.0, 8.2, 'concrete_light')
    trim.cyl((W - 0.7, -0.15, 0.1), (W - 0.7, -0.15, H - 1.0), 0.07, 'rust', seg=10)
    for z in (2.0, 6.0, 10.0):
        trim.box(W - 0.78, -0.2, z, W - 0.62, 0.0, z + 0.06, 'rust')
    trim.finish(bevel=0.01, dirt_height=0.0)
    fr_all.finish(dirt_height=0.0)
    gl_all.finish(dirt_height=0.0)
    if boards.bm.verts:
        boards.finish(bevel=0.005, dirt_height=0.0)
    col.box(0, -0.1, 0, W, Dp, H)
    export_module(name, surface='concrete', description='三层砖仓库的一段立面，6 米宽、13 米高，后面带 4 米深的墙体和女儿墙。原点在地面上、外墙面的起点，沿 +X 伸出，立面朝 +Z。', collision=col)


# --- the lift bridge -------------------------------------------------------------------------------
def lattice_column(m, x, y, z0, z1, w, mat='rust'):
    """A square lattice column of four angles with zig-zag lacing."""
    for dx in (-w / 2, w / 2):
        for dy in (-w / 2, w / 2):
            m.box(x + dx - 0.08, y + dy - 0.08, z0, x + dx + 0.08, y + dy + 0.08, z1, mat)
    n = int((z1 - z0) / 0.9)
    for k in range(n):
        za, zb = z0 + k * (z1 - z0) / n, z0 + (k + 1) * (z1 - z0) / n
        for side in range(4):
            if side == 0:
                a, b = (x - w / 2, y - w / 2), (x + w / 2, y - w / 2)
            elif side == 1:
                a, b = (x + w / 2, y - w / 2), (x + w / 2, y + w / 2)
            elif side == 2:
                a, b = (x + w / 2, y + w / 2), (x - w / 2, y + w / 2)
            else:
                a, b = (x - w / 2, y + w / 2), (x - w / 2, y - w / 2)
            p, q = (a, b) if k % 2 == 0 else (b, a)
            m.beam((p[0], p[1], za), (q[0], q[1], zb), 0.06, 0.06, mat)


def lift_towers():
    """Two steel towers of the vertical-lift bridge with the overhead truss between them.
    Origin at the middle of the bridge at quay level; the towers stand at X = +-9.5."""
    reset()
    m = Mesh('lift_towers')
    col = Collision()
    H = 22.0
    for s in (-1, 1):
        cx = s * 9.6
        # four lattice legs
        for dy in (-3.5, 3.5):
            for dx in (-0.9, 0.9):
                lattice_column(m, cx + dx, dy, 0, H, 0.7)
        # bracing panels between the legs every 4.4 m
        for k in range(6):
            z = k * 4.4 + 0.5
            for dx in (-0.9, 0.9):
                m.beam((cx + dx, -3.5, z), (cx + dx, 3.5, z), 0.2, 0.3, 'rust')
                m.beam((cx + dx, -3.5, z), (cx + dx, 3.5, z + 4.4), 0.12, 0.12, 'rust')
            m.beam((cx - 0.9, -3.5, z), (cx + 0.9, -3.5, z), 0.2, 0.3, 'rust')
            m.beam((cx - 0.9, 3.5, z), (cx + 0.9, 3.5, z), 0.2, 0.3, 'rust')
        # concrete footings
        for dy in (-3.5, 3.5):
            m.box(cx - 1.5, dy - 0.7, -0.6, cx + 1.5, dy + 0.7, 0.4, 'concrete')
        # sheave wheels and machinery house on top
        m.box(cx - 1.4, -4.1, H, cx + 1.4, 4.1, H + 0.4, 'plates')
        for dy in (-2.0, 2.0):
            m.cyl((cx - 0.3, dy, H + 1.4), (cx + 0.3, dy, H + 1.4), 1.2, 'steel_dark', seg=28)
            m.cyl((cx - 0.4, dy, H + 1.4), (cx + 0.4, dy, H + 1.4), 0.2, 'steel_dark', seg=12)
            m.box(cx - 0.35, dy - 0.3, H + 0.4, cx + 0.35, dy + 0.3, H + 1.4, 'rust')
        m.box(cx - 1.2, -1.0, H + 0.4, cx + 1.2, 1.0, H + 2.4, 'corrugated')
        m.box(cx - 1.3, -1.1, H + 2.4, cx + 1.3, 1.1, H + 2.55, 'plates')
        # ladder up a leg, warning lamps hang from the top
        for k in range(int(H / 0.3)):
            m.box(cx + s * 1.25 - 0.2, -3.5 - 0.02, k * 0.3 + 0.2, cx + s * 1.25 + 0.2, -3.5 + 0.02, k * 0.3 + 0.23, 'rust')
        col.box(cx - 1.6, -4.2, 0, cx + 1.6, -3.0, H)
        col.box(cx - 1.6, 3.0, 0, cx + 1.6, 4.2, H)
    # overhead truss connecting the towers
    for dy in (-3.5, 3.5):
        m.beam((-8.7, dy, H - 0.2), (8.7, dy, H - 0.2), 0.3, 0.4, 'rust')
        m.beam((-8.7, dy, H - 3.0), (8.7, dy, H - 3.0), 0.3, 0.4, 'rust')
        for k in range(9):
            xa = -8.7 + k * 17.4 / 9
            xb = xa + 17.4 / 9
            m.beam((xa, dy, H - 3.0), (xa, dy, H - 0.2), 0.14, 0.14, 'rust')
            m.beam((xa, dy, H - 3.0) if k % 2 == 0 else (xa, dy, H - 0.2), (xb, dy, H - 0.2) if k % 2 == 0 else (xb, dy, H - 3.0), 0.12, 0.12, 'rust')
    for k in range(10):
        x = -8.7 + k * 17.4 / 9
        m.beam((x, -3.5, H - 0.2), (x, 3.5, H - 0.2), 0.12, 0.2, 'rust')
    # hoisting ropes from the sheaves down to where the deck hangs (they stop at the raised deck)
    for s in (-1, 1):
        for dy in (-2.0, 2.0):
            for dx in (-0.12, 0.12):
                m.cyl((s * 9.6 + dx - s * 1.0, dy, H + 1.4), (s * 9.6 + dx - s * 1.0, dy, 14.0), 0.025, 'steel_dark', seg=6)
                m.cyl((s * 9.6 + dx + s * 1.0, dy, H + 1.4), (s * 9.6 + dx + s * 1.0, dy, 4.0), 0.025, 'steel_dark', seg=6)
    m.finish(bevel=0.0, dirt_height=0.0)
    export_module('lift_towers', folder='architecture', surface='metal', description='升降桥的两座钢塔和塔顶的连接桁架，22 米高。原点在桥中线的岸面高度，两座塔分别站在 X = ±9.6。', collision=col)


def lift_deck():
    """The lifting span: plate girders with a Pratt truss on each side and a plank deck. Origin at
    the deck surface centre."""
    reset()
    m = Mesh('lift_deck')
    col = Collision()
    L, W = 17.6, 6.0
    m.box(-L / 2, -W / 2 + 0.3, -0.12, L / 2, W / 2 - 0.3, 0.0, 'planks')
    for y in (-W / 2 + 0.3, W / 2 - 0.3):
        i_beam(m, (-L / 2, y, -0.7), (L / 2, y, -0.7), 1.1, 0.4, mat='teal_paint')
    for k in range(12):
        x = -L / 2 + 0.3 + k * (L - 0.6) / 11
        m.box(x - 0.1, -W / 2 + 0.3, -0.75, x + 0.1, W / 2 - 0.3, -0.12, 'teal_paint')
    # side trusses
    for y in (-W / 2, W / 2):
        m.beam((-L / 2, y, 0.0), (L / 2, y, 0.0), 0.3, 0.3, 'teal_paint')
        m.beam((-L / 2 + 2.2, y, 3.2), (L / 2 - 2.2, y, 3.2), 0.3, 0.3, 'teal_paint')
        m.beam((-L / 2, y, 0.0), (-L / 2 + 2.2, y, 3.2), 0.3, 0.3, 'teal_paint')
        m.beam((L / 2, y, 0.0), (L / 2 - 2.2, y, 3.2), 0.3, 0.3, 'teal_paint')
        n = 6
        for k in range(n + 1):
            x = -L / 2 + 2.2 + k * (L - 4.4) / n
            m.beam((x, y, 0.0), (x, y, 3.2), 0.18, 0.18, 'teal_paint')
            if k < n:
                xn = x + (L - 4.4) / n
                if x < 0:
                    m.beam((x, y, 3.2), (xn, y, 0.0), 0.12, 0.12, 'teal_paint')
                else:
                    m.beam((x, y, 0.0), (xn, y, 3.2), 0.12, 0.12, 'teal_paint')
        # railing on the inside of the truss
        m.beam((-L / 2, y * 0.93, 1.05), (L / 2, y * 0.93, 1.05), 0.05, 0.05, 'teal_paint')
    # portal bracing over the deck and lifting points
    for x in (-L / 2 + 2.2, L / 2 - 2.2):
        m.beam((x, -W / 2, 3.2), (x, W / 2, 3.2), 0.25, 0.35, 'teal_paint')
    for s in (-1, 1):
        for y in (-2.0, 2.0):
            m.box(s * L / 2 - 0.3, y - 0.3, 0.0, s * L / 2 + 0.3, y + 0.3, 0.6, 'steel_dark')
    # hazard paint on the ends where the deck meets the quay
    for s in (-1, 1):
        m.box(s * L / 2 - 0.3 * (1 + s) / 2 - 0.0, -W / 2 + 0.3, -0.005, s * L / 2 + 0.3 * (1 - s) / 2 - 0.3, W / 2 - 0.3, 0.005, 'hazard')
    m.finish(bevel=0.0, dirt_height=0.0)
    col.box(-L / 2, -W / 2, -0.8, L / 2, W / 2, 0)
    for y in (-W / 2, W / 2):
        col.box(-L / 2, y - 0.15, 0, L / 2, y + 0.15, 1.2)
    export_module('lift_deck', folder='', surface='metal', collision=col)


def counterweight():
    reset()
    m = Mesh('counterweight')
    m.box(-0.8, -2.2, 0, 0.8, 2.2, 3.0, 'concrete')
    m.box(-0.85, -2.25, 2.8, 0.85, 2.25, 3.05, 'rust')
    for y in (-2.0, 2.0):
        m.cyl((0, y, 3.05), (0, y, 3.6), 0.12, 'steel_dark', seg=10)
    m.finish(bevel=0.02, dirt_height=0.0)
    export_module('counterweight', folder='', surface='concrete')


# --- buildings and boats -----------------------------------------------------------------------------
def control_house():
    """The bridge keeper's brick hut with a hipped roof. Origin at the floor centre; the door faces
    Godot +X (toward the bridge), the long window faces Godot -Z (north, over the bridge)."""
    reset()
    m = Mesh('control_house')
    col = Collision()
    W, D, H, t = 6.0, 5.0, 3.0, 0.3
    x0, x1, y0, y1 = -W / 2, W / 2, -D / 2, D / 2
    m.box(x0 - 0.15, y0 - 0.15, -0.3, x1 + 0.15, y1 + 0.15, 0.0, 'concrete')
    m.box(x0, y0, 0, x1, y0 + t, H, 'brick')
    m.box(x0, y1 - t, 0, x1, y1, H, 'brick')
    m.box(x0, y0, 0, x0 + t, y1, H, 'brick')
    m.box(x1 - t, y0, 0, x1, y1, H, 'brick')
    m.box(x0 - 0.05, y0 - 0.05, H - 0.3, x1 + 0.05, y1 + 0.05, H, 'concrete')
    # hipped roof
    rh = 1.6
    m.prism([(x0 - 0.4, y0 - 0.4), (x1 + 0.4, y0 - 0.4), (x1 + 0.4, y1 + 0.4), (x0 - 0.4, y1 + 0.4)], H, H + 0.12, 'planks')
    roof = Mesh('roof')
    a = Vector((x0 - 0.4, y0 - 0.4, H + 0.12)); b = Vector((x1 + 0.4, y0 - 0.4, H + 0.12))
    c = Vector((x1 + 0.4, y1 + 0.4, H + 0.12)); d = Vector((x0 - 0.4, y1 + 0.4, H + 0.12))
    r0 = Vector((x0 + 1.4, 0, H + 0.12 + rh)); r1 = Vector((x1 - 1.4, 0, H + 0.12 + rh))
    for quad in ((a, b, r1, r0), (b, c, r1), (c, d, r0, r1), (d, a, r0)):
        vs = [roof.bm.verts.new(v) for v in quad]
        roof._tag([roof.bm.faces.new(vs)], 'roof_tiles')
    roof.beam(r0, r1, 0.2, 0.15, 'concrete')
    # chimney
    roof.box(x0 + 1.0, y1 - 1.3, H, x0 + 1.5, y1 - 0.8, H + rh + 0.9, 'brick')
    roof.finish(dirt_height=0.0)
    ob = m.finish(bevel=0.01, dirt_height=0.6)
    # door on +X, a window either side; the wide window on -Y (north)
    door = Mesh('door_cut')
    door.box(x1 - 0.5, -0.5, 0.002, x1 + 0.5, 0.5, 2.1, 'brick')
    cut(ob, door)
    win = Mesh('win_cut')
    win.box(x0 + 0.8, y1 - 0.5, 1.0, x1 - 0.8, y1 + 0.5, 2.3, 'brick')
    cut(ob, win)
    win2 = Mesh('win2_cut')
    win2.box(x1 - 0.5, 0.9, 1.0, x1 + 0.5, 2.0, 2.3, 'brick')
    cut(ob, win2)
    trim = Mesh('trim')
    trim.box(x1 - 0.05, -0.56, 0, x1 + 0.08, -0.5, 2.16, 'teal_paint')
    trim.box(x1 - 0.05, 0.5, 0, x1 + 0.08, 0.56, 2.16, 'teal_paint')
    trim.box(x1 - 0.05, -0.56, 2.1, x1 + 0.08, 0.56, 2.16, 'teal_paint')
    trim.box(x0 + 0.7, y1 - 0.05, 0.9, x1 - 0.7, y1 + 0.12, 1.0, 'concrete_light')
    trim.box(x1 - 0.12, 0.8, 0.9, x1 + 0.12, 2.1, 1.0, 'concrete_light')
    trim.finish(bevel=0.005, dirt_height=0.0)
    fr, gl = Mesh('frames'), Mesh('glass')
    rnd = random.Random(4)
    from hall_rooms import window_band
    window_band(fr, gl, x0 + 0.8, x1 - 0.8, y1 - t / 2, 1.0, 2.3, 4, rnd, broken=0.25, along='x')
    window_band(fr, gl, 0.9, 2.0, x1 - t / 2, 1.0, 2.3, 1, rnd, broken=0.0, along='y')
    fr.finish(dirt_height=0.0)
    gl.finish(dirt_height=0.0)
    col.box(x0 - 0.15, y0 - 0.15, -0.3, x1 + 0.15, y1 + 0.15, 0)
    col.box(x0, y0, 0, x1, y0 + t, H)
    col.box(x0, y1 - t, 0, x1, y1, H)
    col.box(x0, y0, 0, x0 + t, y1, H)
    col.box(x1 - t, y0, 0, x1, -0.5, H)
    col.box(x1 - t, 0.5, 0, x1, y1, H)
    col.box(x1 - t, -0.5, 2.1, x1, 0.5, H)
    col.box(x0 - 0.4, y0 - 0.4, H, x1 + 0.4, y1 + 0.4, H + 0.3)
    export_module('control_house', surface='concrete', description='桥头的砖砌值班小屋，6×5 米，四坡瓦屋顶。原点在地面中心，门朝 +X（桥的方向），北面（-Z）是一排长窗，正对着桥。门洞宽 1 米、高 2.1 米。', collision=col)


def barge():
    """A steel canal barge with a cargo hold under tarpaulins and a wheelhouse at the stern.
    Origin at the waterline centre; bow toward Godot +Z, stern (wheelhouse) toward -Z. Deck at +1.2."""
    reset()
    m = Mesh('barge')
    col = Collision()
    L, W = 18.0, 4.8
    fb = 1.2
    # hull: a box with a raked bow and a rounded stern, black paint worn to rust
    prof = []
    for i in range(9):
        t = i / 8
        prof.append((W / 2 * (0.55 + 0.45 * math.sin(t * math.pi / 2)), -L / 2 + 1.4 * t))
    hull_pts = [(x, y) for x, y in prof] + [(W / 2, L / 2 - 2.0), (W / 2 * 0.4, L / 2)] + \
               [(-W / 2 * 0.4, L / 2), (-W / 2, L / 2 - 2.0)] + [(-x, y) for x, y in reversed(prof)]
    m.prism(hull_pts, -1.4, fb, 'rust_heavy')
    m.prism([(x * 1.01, y * 1.003) for x, y in hull_pts], fb - 0.25, fb + 0.06, 'steel_dark')
    # hold: coaming and tarpaulins over hoops
    # the hold leaves a metre-wide walkway down each side and room to stand in front of the wheelhouse door
    hx, hy0, hy1 = W / 2 - 1.0, -L / 2 + 5.6, L / 2 - 2.5
    m.box(-hx, hy0, fb, hx, hy0 + 0.15, fb + 0.6, 'rust')
    m.box(-hx, hy1 - 0.15, fb, hx, hy1, fb + 0.6, 'rust')
    m.box(-hx, hy0, fb, -hx + 0.15, hy1, fb + 0.6, 'rust')
    m.box(hx - 0.15, hy0, fb, hx, hy1, fb + 0.6, 'rust')
    tarp = Mesh('tarp')
    n = 10
    for k in range(n):
        ya = hy0 + 0.15 + k * (hy1 - hy0 - 0.3) / n
        yb = ya + (hy1 - hy0 - 0.3) / n
        for j in range(8):
            a0, a1 = math.pi * j / 8, math.pi * (j + 1) / 8
            sag = 0.08 * math.sin(math.pi * (k + 0.5) / n)
            p = lambda a, y: Vector((-hx * math.cos(a), y, fb + 0.6 + 0.7 * math.sin(a) - sag * math.sin(a)))
            tarp.quad(p(a0, ya), p(a1, ya), p(a1, yb), p(a0, yb), 'cloth')
    tarp.finish(dirt_height=0.0)
    # deck walkways along the sides (gunwales)
    for s in (-1, 1):
        m.box(s * (W / 2 - 0.5) - 0.38, -L / 2 + 0.5, fb - 0.02, s * (W / 2 - 0.5) + 0.38, L / 2 - 1.0, fb, 'diamond')
    # wheelhouse at the stern
    cy0, cy1 = -L / 2 + 1.0, -L / 2 + 4.2
    cx = W / 2 - 0.9
    m.box(-cx, cy0, fb, cx, cy1, fb + 2.4, 'teal_paint')
    m.box(-cx - 0.15, cy0 - 0.15, fb + 2.4, cx + 0.15, cy1 + 0.15, fb + 2.55, 'steel_dark')
    m.cyl((cx - 0.5, cy0 + 0.6, fb + 2.55), (cx - 0.5, cy0 + 0.6, fb + 3.6), 0.16, 'steel_dark', seg=12)
    ob = m.finish(bevel=0.01, dirt_height=0.0)
    door = Mesh('door')
    door.box(-0.45, cy1 - 0.3, fb + 0.002, 0.45, cy1 + 0.3, fb + 2.0, 'teal_paint')
    cut(ob, door)
    hollow = Mesh('hollow')
    hollow.box(-cx + 0.12, cy0 + 0.12, fb + 0.002, cx - 0.12, cy1 - 0.12, fb + 2.3, 'teal_paint')
    cut(ob, hollow)
    for side in (-1, 1):
        w = Mesh('w')
        w.box(side * cx - 0.3, cy0 + 0.8, fb + 1.2, side * cx + 0.3, cy1 - 0.8, fb + 1.9, 'teal_paint')
        cut(ob, w)
    w = Mesh('wf')
    w.box(-cx + 0.4, cy1 - 0.3, fb + 1.2, -0.65, cy1 + 0.3, fb + 1.9, 'teal_paint')
    cut(ob, w)
    w = Mesh('wf2')
    w.box(0.65, cy1 - 0.3, fb + 1.2, cx - 0.4, cy1 + 0.3, fb + 1.9, 'teal_paint')
    cut(ob, w)
    inner = Mesh('inside')
    inner.box(-cx + 0.12, cy0 + 0.12, fb - 0.02, cx - 0.12, cy1 - 0.12, fb + 0.0, 'planks')
    # a bench and a shelf where the fuse waits
    inner.box(-cx + 0.15, cy0 + 0.15, fb, -cx + 0.65, cy1 - 0.4, fb + 0.45, 'planks')
    inner.box(cx - 0.45, cy0 + 0.6, fb + 1.0, cx - 0.12, cy0 + 2.0, fb + 1.03, 'planks')
    inner.box(cx - 0.6, cy0 + 0.15, fb, cx - 0.12, cy0 + 0.6, fb + 1.0, 'steel_dark')
    # wheel
    inner.cyl((0, cy0 + 0.5, fb + 1.1), (0, cy0 + 0.45, fb + 1.1), 0.35, 'planks', seg=16)
    inner.box(-0.4, cy0 + 0.15, fb, 0.4, cy0 + 0.45, fb + 1.0, 'teal_paint')
    inner.finish(dirt_height=0.0)
    gl = Mesh('glass')
    for side in (-1, 1):
        gl.quad((side * cx, cy0 + 0.8, fb + 1.2), (side * cx, cy1 - 0.8, fb + 1.2), (side * cx, cy1 - 0.8, fb + 1.9), (side * cx, cy0 + 0.8, fb + 1.9), 'glass_dirty')
    gl.finish(dirt_height=0.0)
    # tyre fenders along the hull
    f = Mesh('fenders')
    for k in range(5):
        y = -L / 2 + 3 + k * 3.2
        for s in (-1, 1):
            f.cyl((s * (W / 2 + 0.05), y, 0.4), (s * (W / 2 + 0.3), y, 0.4), 0.35, 'rubber', seg=14)
    f.finish(dirt_height=0.0)
    col.box(-W / 2, -L / 2, -1.4, W / 2, L / 2, fb)
    col.box(-hx, hy0, fb, hx, hy1, fb + 1.2)
    col.box(-cx, cy0, fb + 2.3, cx, cy1, fb + 2.55)
    col.box(-cx, cy0, fb, -cx + 0.12, cy1, fb + 2.4)
    col.box(cx - 0.12, cy0, fb, cx, cy1, fb + 2.4)
    col.box(-cx, cy0, fb, cx, cy0 + 0.12, fb + 2.4)
    col.box(-cx, cy1 - 0.12, fb, -0.45, cy1, fb + 2.4)
    col.box(0.45, cy1 - 0.12, fb, cx, cy1, fb + 2.4)
    col.box(-cx + 0.15, cy0 + 0.15, fb, -cx + 0.65, cy1 - 0.4, fb + 0.45)
    col.box(cx - 0.6, cy0 + 0.15, fb, cx - 0.12, cy0 + 0.6, fb + 1.0)
    col.box(cx - 0.45, cy0 + 0.6, fb + 0.98, cx - 0.12, cy0 + 2.0, fb + 1.03)
    export_module('barge', surface='metal', description='停在运河里的铁驳船，18 米长、4.8 米宽。原点在吃水线中心，甲板比原点高 1.2 米，船头朝 +Z，船尾的驾驶舱朝 -Z，舱门朝船头。', collision=col)


def fence(gate=False):
    """3 m of chain-link fence with barbed wire. Origin at the ground at the first post; runs +X."""
    reset()
    name = 'fence_gate' if gate else 'fence'
    m = Mesh(name)
    mesh = Mesh(name + '_mesh')
    col = Collision()
    L, H = 3.0, 2.4
    for x in (0.0, L):
        m.cyl((x, 0, 0), (x, 0, H + 0.1), 0.045, 'steel_dark', seg=8)
        m.beam((x, 0, H + 0.1), (x, -0.35, H + 0.45), 0.04, 0.04, 'steel_dark')
    m.cyl((0, 0, H), (L, 0, H), 0.025, 'steel_dark', seg=6)
    m.cyl((0, 0, 0.1), (L, 0, 0.1), 0.02, 'steel_dark', seg=6)
    for k in range(3):
        z = H + 0.15 + k * 0.12
        y = -0.12 - k * 0.1
        pts = [(x * L / 20, y + 0.015 * math.sin(x * 2.1), z + 0.01 * math.sin(x * 3.7)) for x in range(21)]
        m.sweep([(0.008 * math.cos(t * math.pi / 2), 0.008 * math.sin(t * math.pi / 2)) for t in range(4)], pts, 'steel_dark')
        for x in range(1, 20, 2):
            p = Vector(pts[x])
            m.beam(p - Vector((0.03, 0.03, 0.03)), p + Vector((0.03, 0.03, 0.03)), 0.006, 0.006, 'steel_dark')
    if gate:
        # the gate: a framed panel, chained and padlocked to the next post
        m.box(0.08, -0.03, 0.08, L - 0.1, 0.03, 0.13, 'steel_dark')
        m.box(0.08, -0.03, H - 0.13, L - 0.1, 0.03, H - 0.08, 'steel_dark')
        m.box(0.08, -0.03, 0.08, 0.13, 0.03, H - 0.08, 'steel_dark')
        m.box(L - 0.15, -0.03, 0.08, L - 0.1, 0.03, H - 0.08, 'steel_dark')
        m.beam((0.1, 0, 0.1), (L - 0.12, 0, H - 0.1), 0.04, 0.04, 'steel_dark')
        for k in range(10):
            a = k * math.pi / 5
            m.cyl((L - 0.05 + 0.07 * math.cos(a), -0.06, 1.1 + 0.07 * math.sin(a)), (L - 0.05 + 0.07 * math.cos(a), -0.02, 1.1 + 0.07 * math.sin(a)), 0.012, 'steel_dark', seg=6)
        m.box(L - 0.1, -0.12, 0.92, L + 0.0, -0.07, 1.02, 'paint_yellow')
    mesh.box(0.0, -0.004, 0.1, L, 0.004, H, 'fence')
    m.finish(dirt_height=0.0)
    mesh.finish(dirt_height=0.0)
    col.box(0, -0.06, 0, L, 0.06, H + 0.5)
    export_module(name, surface='metal', description=('锁着的铁丝网门，铁链和挂锁缠在门边的柱子上。' if gate else '3 米长的铁丝网，顶上有三道带刺铁丝。') + '原点在第一根柱子的地面上，沿 +X 伸出，刺网朝 +Z 一侧斜出去。', collision=col)


def water_tower():
    """Riveted steel water tank on eight lattice legs, about 34 m tall. Origin at the ground centre."""
    reset()
    m = Mesh('water_tower')
    col = Collision()
    Ht = 24.0
    R = 5.5
    for k in range(8):
        a = 2 * math.pi * k / 8
        p0 = Vector((math.cos(a) * 6.5, math.sin(a) * 6.5, 0))
        p1 = Vector((math.cos(a) * 4.6, math.sin(a) * 4.6, Ht))
        m.beam(p0, p1, 0.45, 0.45, 'rust')
        m.box(p0.x - 0.8, p0.y - 0.8, -0.5, p0.x + 0.8, p0.y + 0.8, 0.5, 'concrete')
        col.box(p0.x - 0.8, p0.y - 0.8, 0, p0.x + 0.8, p0.y + 0.8, 3.0)
    for lv in range(4):
        z = 4 + lv * 5.5
        t = z / Ht
        r = 6.5 + (4.6 - 6.5) * t
        for k in range(8):
            a0, a1 = 2 * math.pi * k / 8, 2 * math.pi * (k + 1) / 8
            m.beam((math.cos(a0) * r, math.sin(a0) * r, z), (math.cos(a1) * r, math.sin(a1) * r, z), 0.2, 0.25, 'rust')
            z2 = z + 5.5
            r2 = 6.5 + (4.6 - 6.5) * min(z2 / Ht, 1)
            m.beam((math.cos(a0) * r, math.sin(a0) * r, z), (math.cos(a1) * r2, math.sin(a1) * r2, min(z2, Ht)), 0.08, 0.08, 'rust')
    # central riser pipe
    m.cyl((0, 0, 0), (0, 0, Ht), 0.6, 'rust', seg=16)
    # tank: cylinder with a cone roof and a balcony
    m.cyl((0, 0, Ht), (0, 0, Ht + 0.6), 3.0, 'rust_heavy', seg=32, r1=R)
    m.cyl((0, 0, Ht + 0.6), (0, 0, Ht + 7.0), R, 'rust_heavy', seg=40)
    for z in (Ht + 2.2, Ht + 3.8, Ht + 5.4):
        m.cyl((0, 0, z - 0.04), (0, 0, z + 0.04), R + 0.04, 'rust_heavy', seg=40)
    m.cyl((0, 0, Ht + 7.0), (0, 0, Ht + 9.0), R + 0.2, 'rust_heavy', seg=40, r1=0.5)
    m.cyl((0, 0, Ht + 0.5), (0, 0, Ht + 0.65), R + 1.2, 'grating', seg=40)
    for k in range(24):
        a = 2 * math.pi * k / 24
        m.beam((math.cos(a) * (R + 1.15), math.sin(a) * (R + 1.15), Ht + 0.6), (math.cos(a) * (R + 1.15), math.sin(a) * (R + 1.15), Ht + 1.7), 0.04, 0.04, 'rust')
    for k in range(48):
        a0, a1 = 2 * math.pi * k / 48, 2 * math.pi * (k + 1) / 48
        m.beam((math.cos(a0) * (R + 1.15), math.sin(a0) * (R + 1.15), Ht + 1.7), (math.cos(a1) * (R + 1.15), math.sin(a1) * (R + 1.15), Ht + 1.7), 0.05, 0.05, 'rust')
    # a ladder up one leg and a faded painted band on the tank
    m.cyl((0, 0, Ht + 9.0), (0, 0, Ht + 9.8), 0.08, 'steel_dark', seg=8)
    m.finish(bevel=0.0, dirt_height=0.0)
    b = Mesh('Bulb')
    b.cyl((0, 0, Ht + 9.8), (0, 0, Ht + 10.1), 0.18, 'lamp_red', seg=12)
    b.finish(dirt_height=0.0)
    col.cylinder(0, 0, 0, Ht, 0.7)
    export_module('water_tower', surface='metal', description='铆接钢板的水塔，8 根格构支腿，连塔顶的红灯约 34 米高。整章的地标。原点在地面中心。', collision=col)


def street_block(seed=1, w=24.0, d=14.0, h=20.0):
    """Distant city block silhouette with window rows; only meant to be seen from far away."""
    reset()
    rnd = random.Random(seed)
    name = 'city_block_%d' % seed
    m = Mesh(name)
    m.box(-w / 2, -d / 2, 0, w / 2, d / 2, h, 'concrete_dark')
    m.box(-w / 2 - 0.3, -d / 2 - 0.3, h, w / 2 + 0.3, d / 2 + 0.3, h + 0.6, 'concrete')
    # roof clutter: water tanks, stair house, antenna
    m.box(-w / 4, -2, h + 0.6, -w / 4 + 3, 2, h + 3.4, 'concrete')
    m.cyl((w / 4, 0, h + 0.6), (w / 4, 0, h + 3.0), 1.2, 'rust', seg=12)
    m.cyl((0, 1, h + 0.6), (0, 1, h + 8.0), 0.05, 'steel_dark', seg=4)
    ob = m.finish(dirt_height=0.0)
    lit = Mesh('windows')
    for face in range(4):
        L = w if face % 2 == 0 else d
        for fl in range(int(h / 3) - 1):
            for k in range(int(L / 2.5)):
                x = -L / 2 + 1.25 + k * 2.5
                z0 = 2 + fl * 3
                mat = 'lamp_warm' if rnd.random() < 0.06 else 'steel_dark'
                if face == 0:
                    lit.quad((x - 0.5, -d / 2 - 0.02, z0), (x + 0.5, -d / 2 - 0.02, z0), (x + 0.5, -d / 2 - 0.02, z0 + 1.4), (x - 0.5, -d / 2 - 0.02, z0 + 1.4), mat)
                elif face == 2:
                    lit.quad((x + 0.5, d / 2 + 0.02, z0), (x - 0.5, d / 2 + 0.02, z0), (x - 0.5, d / 2 + 0.02, z0 + 1.4), (x + 0.5, d / 2 + 0.02, z0 + 1.4), mat)
                elif face == 1:
                    lit.quad((w / 2 + 0.02, x - 0.5, z0), (w / 2 + 0.02, x + 0.5, z0), (w / 2 + 0.02, x + 0.5, z0 + 1.4), (w / 2 + 0.02, x - 0.5, z0 + 1.4), mat)
                else:
                    lit.quad((-w / 2 - 0.02, x + 0.5, z0), (-w / 2 - 0.02, x - 0.5, z0), (-w / 2 - 0.02, x - 0.5, z0 + 1.4), (-w / 2 - 0.02, x + 0.5, z0 + 1.4), mat)
    lit.finish(dirt_height=0.0)
    export_module(name, folder='', surface=None)


def smokestack():
    reset()
    m = Mesh('smokestack')
    m.cyl((0, 0, 0), (0, 0, 45), 2.6, 'brick', seg=24, r1=1.6)
    for z in (12, 24, 36, 44):
        r = 2.6 + (1.6 - 2.6) * z / 45
        m.cyl((0, 0, z - 0.3), (0, 0, z + 0.3), r + 0.15, 'concrete', seg=24)
    m.box(-4, -4, 0, 4, 4, 5, 'brick')
    m.finish(dirt_height=0.0)
    b = Mesh('Bulb')
    b.cyl((1.75, 0, 44.6), (1.95, 0, 44.6), 0.2, 'lamp_red', seg=8)
    b.finish(dirt_height=0.0)
    export_module('smokestack', folder='', surface=None)


if __name__ == '__main__':
    w = args()[0]
    table = {
        'canal_wall': canal_wall, 'canal_wall_outlet': lambda: canal_wall(True), 'canal_ledge': canal_ledge,
        'quay_cobble': quay, 'quay_asphalt': lambda: quay(width=15.0, mat='asphalt', name='quay_asphalt'),
        'bollard': bollard, 'warehouse_bay': lambda: warehouse('windows', 1), 'warehouse_door': lambda: warehouse('door', 2),
        'warehouse_blank': lambda: warehouse('blank', 3), 'lift_towers': lift_towers, 'lift_deck': lift_deck,
        'counterweight': counterweight, 'control_house': control_house, 'barge': barge, 'fence': fence,
        'fence_gate': lambda: fence(True), 'water_tower': water_tower, 'city_block_1': lambda: street_block(1),
        'city_block_2': lambda: street_block(2, 18, 18, 28), 'city_block_3': lambda: street_block(3, 30, 12, 14),
        'smokestack': smokestack, 'stair_steel_2_5': lambda: stair_steel(2.5, 1.1, 'stair_steel_2_5'),
    }
    table[w]()

