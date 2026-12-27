"""Brick walls of the pump hall: 6 m bays with piers that carry the crane runway.

    blender -b --python art/blender/arch_walls.py -- brick_bay_window
Names: brick_bay, brick_bay_window, brick_bay_door, brick_wall_portal, brick_gable, brick_corner

A bay runs along +X from its origin, the inside face is at Y = 0 facing -Y (Godot +Z) and the
wall is 0.5 m thick behind it. Half a pier sits at each end, so bays side by side make whole piers.
"""
import random, math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from arch_lib import *

H = 11.0       # eaves
T = 0.5        # wall thickness
PIER = 0.3     # half pier width
PD = 0.38      # pier depth into the room
CORBEL = 8.7   # top of the brick pier, where the concrete corbel starts


def wall_slab(m, x0, x1, h=H):
    m.box(x0, 0, 0.9, x1, T, h - 0.6, 'brick')
    # plinth and ring beam in concrete, a little proud of the brick
    m.box(x0, -0.03, 0, x1, T + 0.03, 0.9, 'concrete_dark')
    m.box(x0, -0.08, h - 0.6, x1, T + 0.05, h, 'concrete')
    m.box(x0, -0.12, h - 0.6, x1, -0.08, h - 0.5, 'concrete')


def pier(m, x0, x1, col):
    m.box(x0, -PD, 0.9, x1, 0, CORBEL, 'brick')
    m.box(x0 - 0.02, -PD - 0.03, 0, x1 + 0.02, 0, 0.9, 'concrete_dark')
    # stepped concrete corbel under the runway beam
    m.box(x0, -PD - 0.05, CORBEL, x1, 0, CORBEL + 0.25, 'concrete')
    m.box(x0, -0.75, CORBEL + 0.25, x1, 0, CORBEL + 0.55, 'concrete')
    col.box(x0, -PD, 0, x1, 0, CORBEL)
    col.box(x0, -0.75, CORBEL, x1, 0, CORBEL + 0.55)


def steel_window(x0, x1, z0, z_spring, rise, depth, seed=1, broken=0.18):
    """Frame, glazing bars and panes of an industrial arched window, as separate meshes."""
    rnd = random.Random(seed)
    outline = arch_outline(x0, x1, z0, z_spring, rise, seg=16)
    frame = Mesh('WindowFrame')
    glass = Mesh('WindowGlass')
    y = depth
    # outer frame following the outline
    pts = [(x, z) for x, z in outline]
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        frame.beam((a[0], y, a[1]), (b[0], y, b[1]), 0.07, 0.09, 'teal_paint', up=Vector((0, 1, 0)))
    # glazing grid
    cols = 6
    rows = 7
    w = x1 - x0
    top = z_spring + rise
    for i in range(1, cols):
        x = x0 + w * i / cols
        # height of the arch at x
        zt = _arch_z(x, x0, x1, z_spring, rise)
        bw = 0.05 if i % 3 else 0.07
        frame.beam((x, y, z0), (x, y, zt), bw, 0.06, 'teal_paint', up=Vector((0, 1, 0)))
    hrow = (z_spring - z0) / (rows - 1)
    for j in range(1, rows):
        z = z0 + hrow * j
        if z > z_spring + 0.01:
            break
        bw = 0.06 if j % 3 else 0.08
        frame.beam((x0, y, z), (x1, y, z), bw, 0.06, 'teal_paint', up=Vector((0, 1, 0)))
    # one opening casement, tilted inward
    # panes: one quad per cell, some missing, some cracked darker
    for i in range(cols):
        xa = x0 + w * i / cols
        xb = x0 + w * (i + 1) / cols
        for j in range(rows + 2):
            za = z0 + hrow * j
            if za >= top - 0.02:
                break
            zb = za + hrow
            ta = _arch_z(xa, x0, x1, z_spring, rise)
            tb = _arch_z(xb, x0, x1, z_spring, rise)
            if za >= min(ta, tb):
                continue
            if rnd.random() < broken:
                continue
            zba, zbb = min(zb, ta), min(zb, tb)
            glass.quad((xa, y + 0.005, za), (xb, y + 0.005, za), (xb, y + 0.005, zbb), (xa, y + 0.005, zba), 'glass_dirty')
    return frame, glass


def _arch_z(x, x0, x1, z_spring, rise):
    w = (x1 - x0) / 2
    cx = (x0 + x1) / 2
    if rise <= 0:
        return z_spring
    R = (w * w + rise * rise) / (2 * rise)
    cz = z_spring + rise - R
    dx = min(abs(x - cx), w)
    return cz + math.sqrt(max(R * R - dx * dx, 0))


def arch_ring(m, x0, x1, z_spring, rise, depth0, depth1, thick=0.28, mat='concrete_light'):
    """A band of stone around the top of an arched opening."""
    outer = arch_outline(x0 - thick, x1 + thick, 0, z_spring, rise + thick * 0.6, seg=16)[2:]
    inner = arch_outline(x0, x1, 0, z_spring, rise, seg=16)[2:]
    for k in range(len(inner) - 1):
        a, b = inner[k], inner[k + 1]
        c, d = outer[k + 1], outer[k]
        for yy0, yy1 in ((depth0, depth1),):
            vs = [Vector((p[0], yy0, p[1])) for p in (a, b, c, d)] + [Vector((p[0], yy1, p[1])) for p in (a, b, c, d)]
            bv = [m.bm.verts.new(v) for v in vs]
            f = [m.bm.faces.new((bv[0], bv[1], bv[2], bv[3])), m.bm.faces.new((bv[7], bv[6], bv[5], bv[4])),
                 m.bm.faces.new((bv[0], bv[4], bv[5], bv[1])), m.bm.faces.new((bv[2], bv[6], bv[7], bv[3]))]
            m._tag(f, mat)
    # side faces at the springing
    for p, q in ((inner[0], outer[0]), (inner[-1], outer[-1])):
        vs = [(p[0], depth0, p[1]), (q[0], depth0, q[1]), (q[0], depth1, q[1]), (p[0], depth1, p[1])]
        m.quad(*vs, mat)


def bay(name, window=False, door=False, seed=1):
    reset()
    m = Mesh(name)
    col = Collision()
    W = 6.0
    wall_slab(m, 0, W)
    pier(m, 0, PIER, col)
    pier(m, W - PIER, W, col)
    col.box(0, 0, 0, W, T, H)
    ob = m.finish(bevel=0.012, dirt_height=1.4)
    if window:
        x0, x1, z0, zs, rise = 1.4, 4.6, 5.0, 8.0, 0.55
        cutter = opening_cutter(arch_outline(x0, x1, z0, zs, rise), -0.2, T + 0.2)
        cut(ob, cutter)
        trim = Mesh('Trim')
        # sloping concrete sill inside and out
        trim.box(x0 - 0.12, -0.12, z0 - 0.16, x1 + 0.12, 0.25, z0, 'concrete_light')
        trim.prism([(x0 - 0.1, 0.25), (x1 + 0.1, 0.25), (x1 + 0.1, T + 0.12), (x0 - 0.1, T + 0.12)], z0 - 0.18, z0 - 0.05, 'concrete_light')
        arch_ring(trim, x0, x1, zs, rise, -0.04, T + 0.04)
        # reveal: plaster the inside of the opening so the cut brick does not show its texture sideways
        trim.box(x0 - 0.02, 0.0, z0, x0, T, zs, 'concrete')
        trim.box(x1, 0.0, z0, x1 + 0.02, T, zs, 'concrete')
        trim.finish(bevel=0.01, dirt_height=0.0)
        fr, gl = steel_window(x0, x1, z0, zs, rise, 0.32, seed=seed)
        fr.finish(bevel=0.0, dirt_height=0.0)
        gl.finish(dirt_height=0.0)
    if door:
        # a doorway at gallery height (floor 4.5) leading out of the hall
        x0, x1, z0, z1 = 2.3, 3.7, 4.5, 6.85
        cutter = opening_cutter([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], -0.2, T + 0.2)
        cut(ob, cutter)
        trim = Mesh('Trim')
        trim.box(x0 - 0.25, -0.06, z1, x1 + 0.25, T + 0.06, z1 + 0.3, 'concrete')
        trim.box(x0, -0.02, z0 - 0.02, x1, T + 0.02, z0 + 0.02, 'plates')
        trim.box(x0 - 0.02, 0, z0, x0, T, z1, 'concrete')
        trim.box(x1, 0, z0, x1 + 0.02, T, z1, 'concrete')
        trim.finish(bevel=0.01, dirt_height=0.0)
        col.boxes.pop()  # replace the full wall box with boxes around the door
        col.box(0, 0, 0, x0, T, H)
        col.box(x1, 0, 0, W, T, H)
        col.box(x0, 0, 0, x1, T, z0)
        col.box(x0, 0, z1, x1, T, H)
    if not window and not door:
        # a recessed blind panel keeps the plain bays from looking empty
        cutter = opening_cutter(arch_outline(1.2, 4.8, 1.6, 8.0, 0.55), -0.2, 0.12)
        cut(ob, cutter)
        trim = Mesh('Trim')
        arch_ring(trim, 1.2, 4.8, 8.0, 0.55, -0.03, 0.12)
        trim.box(1.08, -0.1, 1.45, 4.92, 0.12, 1.6, 'concrete_light')
        trim.finish(bevel=0.01, dirt_height=0.0)
    desc = '6 米宽、11 米高的砖墙段，两头各有半根砖柱，几段并排就是一面带柱子的墙。原点在墙内侧面的左下角，墙沿 +X 方向伸出，内侧朝 +Z。'
    if window:
        desc = '带拱形钢窗的砖墙段，6 米宽、11 米高。' + desc[desc.index('两头'):]
    if door:
        desc = '走道高度（4.5 米）开了一扇门洞的砖墙段，6 米宽、11 米高。' + desc[desc.index('两头'):]
    export_module(name, surface='concrete', description=desc, collision=col)


def portal():
    """12 m wide end wall with the culvert arch at the floor and a round window high up."""
    reset()
    name = 'brick_wall_portal'
    W = 12.0
    m = Mesh(name)
    col = Collision()
    wall_slab(m, 0, W)
    pier(m, 0, PIER, col)
    pier(m, W - PIER, W, col)
    ob = m.finish(bevel=0.012, dirt_height=1.4)
    cx = W / 2
    # culvert opening: round arch, 4 m wide, 4.4 m high
    cutter = opening_cutter(arch_outline(cx - 2.0, cx + 2.0, -0.5, 2.4, 2.0, seg=20), -0.5, T + 0.5)
    cut(ob, cutter)
    # round window
    circ = [(cx + 1.3 * math.cos(a * math.pi / 16), 8.6 + 1.3 * math.sin(a * math.pi / 16)) for a in range(32)]
    cut(ob, opening_cutter(circ, -0.2, T + 0.2))
    trim = Mesh('Trim')
    arch_ring(trim, cx - 2.0, cx + 2.0, 2.4, 2.0, -0.12, T + 0.04, thick=0.45, mat='concrete')
    trim.box(cx - 2.0, -0.12, 0, cx - 1.98, T, 2.4, 'concrete')
    trim.box(cx + 1.98, -0.12, 0, cx + 2.0, T, 2.4, 'concrete')
    # stone ring and spokes of the round window
    ring_out = [(1.6 * math.cos(a * math.pi / 16), 1.6 * math.sin(a * math.pi / 16)) for a in range(33)]
    ring_in = [(1.3 * math.cos(a * math.pi / 16), 1.3 * math.sin(a * math.pi / 16)) for a in range(33)]
    for k in range(32):
        a, b, c, d = ring_in[k], ring_in[k + 1], ring_out[k + 1], ring_out[k]
        trim.prism([a, b, c, d], -0.05, T + 0.04, 'concrete_light', matrix=Matrix.Translation((cx, 0, 8.6)) @ Matrix.Rotation(math.radians(90), 4, 'X') @ Matrix.Translation((0, 0, 0)))
    trim.finish(bevel=0.008, dirt_height=0.0)
    fr = Mesh('RoundFrame')
    gl = Mesh('RoundGlass')
    rnd = random.Random(5)
    y = 0.3
    for k in range(32):
        a = k * math.pi / 16
        b = (k + 1) * math.pi / 16
        fr.beam((cx + 1.3 * math.cos(a), y, 8.6 + 1.3 * math.sin(a)), (cx + 1.3 * math.cos(b), y, 8.6 + 1.3 * math.sin(b)), 0.06, 0.08, 'teal_paint', up=Vector((0, 1, 0)))
    for k in range(8):
        a = k * math.pi / 4
        fr.beam((cx, y, 8.6), (cx + 1.3 * math.cos(a), y, 8.6 + 1.3 * math.sin(a)), 0.05, 0.06, 'teal_paint', up=Vector((0, 1, 0)))
    fr.cyl((cx, y - 0.04, 8.6), (cx, y + 0.04, 8.6), 0.35, 'teal_paint', seg=24)
    for k in range(32):
        a = k * math.pi / 16
        b = (k + 1) * math.pi / 16
        fr.beam((cx + 0.6 * math.cos(a), y, 8.6 + 0.6 * math.sin(a)), (cx + 0.6 * math.cos(b), y, 8.6 + 0.6 * math.sin(b)), 0.045, 0.05, 'teal_paint', up=Vector((0, 1, 0)))
    for k in range(8):
        if rnd.random() < 0.25:
            continue
        a = k * math.pi / 4
        b = (k + 1) * math.pi / 4
        pts = [(cx + r * math.cos(t), 8.6 + r * math.sin(t)) for r, t in ((0.35, a), (1.3, a), (1.3, (a + b) / 2), (1.3, b), (0.35, b))]
        vs = [gl.bm.verts.new((x, y + 0.005, z)) for x, z in pts]
        f = gl.bm.faces.new(vs)
        gl._tag([f], 'glass_dirty')
    fr.finish(dirt_height=0.0)
    gl.finish(dirt_height=0.0)
    col.box(0, 0, 0, cx - 2.0, T, H)
    col.box(cx + 2.0, 0, 0, W, T, H)
    col.box(cx - 2.0, 0, 4.4, cx + 2.0, T, H)
    export_module(name, surface='concrete', description='12 米宽的砖墙，地面上开着涵洞的拱门，高处有一扇圆窗。原点在墙内侧面的左下角，墙沿 +X 方向伸出，内侧朝 +Z。拱门宽 4 米、高 4.4 米，中心在 X = 6。', collision=col)


def gable(width=24.0, rise=3.6):
    """Brick triangle above the eaves of an end wall, up to the ridge."""
    reset()
    name = 'brick_gable'
    m = Mesh(name)
    pts = [(0, H), (width, H), (width / 2, H + rise)]
    rot = Matrix.Rotation(math.radians(90), 4, 'X')
    m.prism(pts, -T, 0, 'brick', matrix=rot)
    # coping along the slopes
    for a, b in (((0, H), (width / 2, H + rise)), ((width / 2, H + rise), (width, H))):
        m.beam((a[0], T / 2, a[1] + 0.12), (b[0], T / 2, b[1] + 0.12), T + 0.2, 0.25, 'concrete', up=Vector((0, 0, 1)))
    ob = m.finish(bevel=0.01, dirt_height=0.0)
    # small louvred vent in the middle
    cut(ob, opening_cutter([(width / 2 - 0.6, H + 0.8), (width / 2 + 0.6, H + 0.8), (width / 2 + 0.6, H + 2.0), (width / 2 - 0.6, H + 2.0)], -0.2, T + 0.2))
    v = Mesh('Vent')
    for k in range(6):
        z = H + 0.9 + k * 0.2
        v.beam((width / 2 - 0.6, T / 2, z), (width / 2 + 0.6, T / 2, z), 0.04, 0.18, 'rust', up=Vector((0, 1, 0.6)))
    v.finish(dirt_height=0.0)
    col = Collision()
    export_module(name, surface='concrete', description='端墙顶上的三角形砖山墙，24 米宽、3.6 米高，坐在 11 米高的墙顶上。原点和下面的墙段一样在墙内侧面的左下角（地面高度）。', collision=col)


def corner():
    reset()
    name = 'brick_corner'
    m = Mesh(name)
    col = Collision()
    # a full square pier for inside corners of the hall
    m.box(-PD, -PD, 0.9, 0, 0, CORBEL, 'brick')
    m.box(-PD - 0.03, -PD - 0.03, 0, 0, 0, 0.9, 'concrete_dark')
    m.box(-PD - 0.05, -PD - 0.05, CORBEL, 0, 0, CORBEL + 0.25, 'concrete')
    m.finish(bevel=0.012, dirt_height=1.4)
    col.box(-PD, -PD, 0, 0, 0, CORBEL)
    export_module(name, surface='concrete', description='墙角的方砖柱，原点在两面墙内侧面的交线上（地面高度）。', collision=col)


if __name__ == '__main__':
    which = args()[0] if args() else 'brick_bay'
    if which == 'brick_bay':
        bay('brick_bay')
    elif which == 'brick_bay_window':
        bay('brick_bay_window', window=True, seed=3)
    elif which == 'brick_bay_door':
        bay('brick_bay_door', door=True)
    elif which == 'brick_wall_portal':
        portal()
    elif which == 'brick_gable':
        gable()
    elif which == 'brick_corner':
        corner()
