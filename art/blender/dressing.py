"""Lamps and set dressing for chapter 1: the things that make the rooms look used.

    blender -b --python art/blender/dressing.py -- lamp_pendant
Names: lamp_pendant, lamp_cage, lamp_desk, lamp_street, cable_tray, locker, shelf, chair, radio,
       wall_clock, pallet, cable_reel, extinguisher, papers, junction_box, mug, desk
"""
import random, math, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from arch_lib import *


def revolve(m, prof, mat, seg=24, center=(0, 0, 0)):
    """Revolves a profile [(r, z)] around Z."""
    c = Vector(center)
    rings = []
    for k in range(seg):
        a = 2 * math.pi * k / seg
        rings.append([m.bm.verts.new(c + Vector((r * math.cos(a), r * math.sin(a), z))) for r, z in prof])
    fs = []
    for k in range(seg):
        r0, r1 = rings[k], rings[(k + 1) % seg]
        for j in range(len(prof) - 1):
            fs.append(m.bm.faces.new((r0[j], r1[j], r1[j + 1], r0[j + 1])))
    m._tag(fs, mat)


def lamp_pendant(cord=2.0):
    """Enamel factory shade on a conduit. Origin at the ceiling mount; the shade hangs `cord` below."""
    reset()
    m = Mesh('lamp_pendant')
    z = -cord
    m.cyl((0, 0, 0), (0, 0, z + 0.12), 0.015, 'steel_dark', seg=8)
    m.cyl((0, 0, -0.02), (0, 0, 0), 0.07, 'steel_dark', seg=12)
    m.cyl((0, 0, z + 0.12), (0, 0, z + 0.2), 0.05, 'steel_dark', seg=12)
    outside = [(0.06, z + 0.12), (0.1, z + 0.06), (0.22, z - 0.04), (0.34, z - 0.16), (0.36, z - 0.2)]
    inside = [(0.355, z - 0.198), (0.33, z - 0.155), (0.21, z - 0.035), (0.095, z + 0.055), (0.06, z + 0.1)]
    revolve(m, outside, 'teal_paint')
    revolve(m, inside, 'concrete_light')
    m.finish(dirt_height=0.0)
    b = Mesh('Bulb')
    revolve(b, [(0.0, z - 0.03), (0.05, z - 0.04), (0.06, z - 0.1), (0.04, z - 0.15), (0.0, z - 0.16)], 'lamp_warm', seg=12)
    b.finish(dirt_height=0.0)
    export_module('lamp_pendant', folder='')


def lamp_cage():
    """Caged emergency lamp on a wall bracket. Origin on the wall, faces Godot +Z."""
    reset()
    m = Mesh('lamp_cage')
    m.box(-0.08, -0.02, -0.12, 0.08, 0, 0.12, 'steel_dark')
    m.cyl((0, 0, 0), (0, -0.12, 0), 0.075, 'steel_dark', seg=16)
    for k in range(6):
        a = 2 * math.pi * k / 6
        m.sweep([(0.007 * math.cos(t * math.pi / 3), 0.007 * math.sin(t * math.pi / 3)) for t in range(6)],
                [(0.08 * math.cos(a), -0.12, 0.08 * math.sin(a)), (0.09 * math.cos(a), -0.2, 0.09 * math.sin(a)), (0.05 * math.cos(a), -0.27, 0.05 * math.sin(a)), (0, -0.29, 0)],
                'steel_dark', up=Vector((0, 0, 1)))
    m.finish(dirt_height=0.0)
    b = Mesh('Bulb')
    b.cyl((0, -0.12, 0), (0, -0.2, 0), 0.07, 'lamp_red', seg=16)
    b.cyl((0, -0.2, 0), (0, -0.25, 0), 0.07, 'lamp_red', seg=16, r1=0.035)
    b.finish(dirt_height=0.0)
    export_module('lamp_cage', folder='')


def lamp_desk():
    """Desk lamp with a heavy base. Origin under the base; the shade points Godot -Z and down."""
    reset()
    m = Mesh('lamp_desk')
    m.cyl((0, 0, 0), (0, 0, 0.03), 0.09, 'steel_dark', seg=20)
    m.cyl((0, 0, 0.03), (0, 0.05, 0.32), 0.012, 'steel_dark', seg=8)
    m.cyl((0, 0.05, 0.32), (0, 0.22, 0.4), 0.012, 'steel_dark', seg=8)
    m.finish(dirt_height=0.0)
    # rebuild shade at the right spot
    sh = Mesh('Shade')
    rot = Matrix.Translation((0, 0.25, 0.38)) @ Matrix.Rotation(math.radians(-35), 4, 'X')
    tmp = Mesh('tmp')
    revolve(tmp, [(0.02, 0.0), (0.04, -0.02), (0.08, -0.1), (0.085, -0.13)], 'teal_paint', seg=16)
    bmesh.ops.transform(tmp.bm, matrix=rot, verts=tmp.bm.verts)
    sh.add(tmp)
    sh.finish(dirt_height=0.0)
    b = Mesh('Bulb')
    tmpb = Mesh('tmpb')
    tmpb.cyl((0, 0, -0.05), (0, 0, -0.09), 0.03, 'lamp_warm', seg=10)
    bmesh.ops.transform(tmpb.bm, matrix=rot, verts=tmpb.bm.verts)
    b.add(tmpb)
    b.finish(dirt_height=0.0)
    export_module('lamp_desk', folder='')


def lamp_street():
    """Old quay lamp post with a sodium lantern. Origin at the foot."""
    reset()
    m = Mesh('lamp_street')
    col = Collision()
    revolve(m, [(0.16, 0), (0.16, 0.4), (0.11, 0.5), (0.09, 0.6), (0.07, 3.8), (0.06, 4.2)], 'teal_paint', seg=16)
    m.sweep([(0.03 * math.cos(t * math.pi / 4), 0.03 * math.sin(t * math.pi / 4)) for t in range(8)],
            [(0, 0, 4.15), (0, -0.15, 4.5), (0, -0.5, 4.65), (0, -0.85, 4.6)], 'teal_paint', up=Vector((1, 0, 0)))
    revolve(m, [(0.0, 4.75), (0.14, 4.7), (0.26, 4.52), (0.27, 4.48)], 'teal_paint', seg=16, center=(0, -0.85, -0.05))
    m.finish(dirt_height=0.6)
    b = Mesh('Bulb')
    revolve(b, [(0.0, 4.48), (0.2, 4.47), (0.17, 4.33), (0.0, 4.3)], 'lamp_warm', seg=16)
    bmesh.ops.translate(b.bm, vec=(0, -0.85, -0.05), verts=b.bm.verts)
    b.finish(dirt_height=0.0)
    col.cylinder(0, 0, 0, 4.2, 0.12)
    export_module('lamp_street', folder='', collision=col)


def cable_tray(L=6.0):
    """Ladder cable tray with a bundle of cables, hung on wall brackets. Origin on the wall,
    runs +X, sticks out toward Godot +Z."""
    reset()
    m = Mesh('cable_tray')
    for y in (-0.05, -0.45):
        m.box(0, y - 0.015, -0.1, L, y + 0.015, 0.0, 'steel_dark')
    for k in range(int(L / 0.3) + 1):
        x = k * 0.3
        m.box(x - 0.015, -0.45, -0.1, x + 0.015, -0.05, -0.08, 'steel_dark')
    for x in (0.3, L / 2, L - 0.3):
        m.box(x - 0.03, -0.5, -0.12, x + 0.03, 0, -0.1, 'rust')
        m.beam((x, -0.02, -0.1), (x, -0.02, -0.5), 0.04, 0.04, 'rust')
        m.beam((x, -0.45, -0.12), (x, -0.02, -0.45), 0.03, 0.03, 'rust')
    rnd = random.Random(4)
    for k in range(7):
        y = -0.1 - k * 0.05
        r = rnd.uniform(0.015, 0.03)
        pts = [(x * L / 12, y + rnd.uniform(-0.01, 0.01), -0.08 + r + (0.02 if k % 2 else 0)) for x in range(13)]
        m.sweep([(r * math.cos(t * math.pi / 3), r * math.sin(t * math.pi / 3)) for t in range(6)], pts, 'rubber')
    m.finish(dirt_height=0.0)
    export_module('cable_tray', folder='')


def locker():
    """Double steel locker, one door ajar. Origin at the floor against the wall, faces Godot +Z."""
    reset()
    m = Mesh('locker')
    col = Collision()
    W, D, H = 0.9, 0.5, 1.85
    m.box(-W / 2, -D, 0.08, W / 2, 0, H, 'teal_paint')
    m.box(-W / 2 + 0.02, -D, 0, W / 2 - 0.02, -0.05, 0.08, 'steel_dark')
    # left door closed, right door ajar
    m.box(-W / 2 + 0.02, -D - 0.02, 0.12, -0.01, -D, H - 0.04, 'teal_paint')
    for k in range(4):
        z = H - 0.15 - k * 0.04
        m.box(-W / 2 + 0.08, -D - 0.025, z, -0.07, -D - 0.02, z + 0.015, 'steel_dark')
    m.box(-0.08, -D - 0.05, 0.9, -0.05, -D - 0.02, 1.05, 'steel_dark')
    door = Mesh('door_ajar')
    door.box(0, -0.02, 0.12, W / 2 - 0.03, 0, H - 0.04, 'teal_paint')
    bmesh.ops.rotate(door.bm, verts=door.bm.verts, cent=(W / 2 - 0.02, 0, 0), matrix=Matrix.Rotation(math.radians(55), 3, 'Z'))
    bmesh.ops.translate(door.bm, vec=(0, -D, 0), verts=door.bm.verts)
    m.add(door)
    # dark interior visible through the open door, a jacket hanging inside
    m.box(0.0, -D + 0.02, 0.12, W / 2 - 0.03, -0.03, H - 0.04, 'steel_dark')
    m.box(0.12, -0.32, 0.85, 0.36, -0.12, 1.55, 'cloth')
    m.finish(bevel=0.004, dirt_height=0.4)
    col.box(-W / 2, -D, 0, W / 2, 0, H)
    export_module('locker', folder='dressing', surface='metal', description='双门铁皮柜，右门半开，里面挂着一件工作服。原点在地面上、靠墙一侧的中点，正面朝 +Z。', collision=col)


def shelf():
    """Steel shelving with boxes and binders. Origin at the floor against the wall, faces Godot +Z."""
    reset()
    rnd = random.Random(9)
    m = Mesh('shelf')
    col = Collision()
    W, D, H = 1.8, 0.5, 2.0
    for x in (-W / 2 + 0.02, W / 2 - 0.02):
        for y in (-0.02, -D + 0.02):
            m.box(x - 0.02, y - 0.02, 0, x + 0.02, y + 0.02, H, 'steel_dark')
    for z in (0.1, 0.55, 1.0, 1.45, 1.9):
        m.box(-W / 2, -D, z, W / 2, 0, z + 0.025, 'teal_paint')
        x = -W / 2 + 0.05
        while x < W / 2 - 0.15:
            kind = rnd.random()
            if kind < 0.45:
                w = rnd.uniform(0.3, 0.5)
                h = rnd.uniform(0.2, 0.36)
                m.box(x, -D + 0.05, z + 0.025, min(x + w, W / 2 - 0.05), -0.05, z + 0.025 + h, 'planks' if rnd.random() < 0.2 else 'paper')
                x += w + 0.04
            elif kind < 0.8:
                for k in range(rnd.randint(3, 8)):
                    if x > W / 2 - 0.12:
                        break
                    h = rnd.uniform(0.28, 0.32)
                    m.box(x, -D + 0.1, z + 0.025, x + 0.06, -0.08, z + 0.025 + h, rnd.choice(['paint_red', 'teal_paint', 'steel_dark', 'cloth']))
                    x += 0.065
                x += 0.05
            else:
                x += rnd.uniform(0.15, 0.4)
    m.finish(bevel=0.003, dirt_height=0.3)
    col.box(-W / 2, -D, 0, W / 2, 0, H)
    export_module('shelf', folder='dressing', surface='metal', description='铁货架，上面堆着纸箱和文件夹。原点在地面上、靠墙一侧的中点，正面朝 +Z。', collision=col)


def chair():
    """Old tubular steel chair with a wooden seat. Origin at the floor under the seat's centre."""
    reset()
    m = Mesh('chair')
    s = 0.45
    for x in (-0.2, 0.2):
        for y in (-0.2, 0.2):
            m.cyl((x, y, 0), (x * 0.95, y * 0.95, s), 0.012, 'steel_dark', seg=8)
        m.cyl((x, 0.2, s), (x, 0.24, s + 0.42), 0.012, 'steel_dark', seg=8)
    m.box(-0.22, -0.22, s, 0.22, 0.22, s + 0.03, 'planks')
    m.box(-0.21, 0.22, s + 0.22, 0.21, 0.25, s + 0.42, 'planks')
    m.finish(bevel=0.003, dirt_height=0.0)
    export_module('chair', folder='')


def radio():
    """Valve shortwave receiver with a big dial. Origin under the case, faces Godot +Z."""
    reset()
    m = Mesh('radio')
    m.box(-0.25, -0.18, 0, 0.25, 0.08, 0.3, 'planks')
    m.box(-0.23, -0.185, 0.03, 0.23, -0.18, 0.27, 'steel_dark')
    m.box(-0.2, -0.19, 0.15, 0.06, -0.185, 0.25, 'paper')
    for x in (-0.15, 0.13, 0.19):
        m.cyl((x, -0.19, 0.08), (x, -0.22, 0.08), 0.022, 'rubber', seg=12)
    m.box(0.09, -0.19, 0.13, 0.22, -0.185, 0.25, 'cloth')
    m.cyl((0.2, 0.05, 0.3), (0.32, 0.05, 0.75), 0.004, 'steel_dark', seg=6)
    m.finish(bevel=0.004, dirt_height=0.0)
    export_module('radio', folder='')


def wall_clock():
    reset()
    m = Mesh('wall_clock')
    m.cyl((0, 0, 0), (0, -0.05, 0), 0.17, 'steel_dark', seg=32)
    m.cyl((0, -0.05, 0), (0, -0.052, 0), 0.15, 'paper', seg=32)
    for k in range(12):
        a = 2 * math.pi * k / 12
        m.box(0.13 * math.cos(a) - 0.004, -0.055, 0.13 * math.sin(a) - 0.004, 0.13 * math.cos(a) + 0.004, -0.052, 0.13 * math.sin(a) + 0.004, 'rubber')
    # stopped at twenty to four
    for (a, L, w) in ((math.radians(90 - 3 * 30 - 20), 0.08, 0.008), (math.radians(90 - 40 * 6), 0.12, 0.005)):
        m.beam((0, -0.056, 0), (L * math.cos(a), -0.056, L * math.sin(a)), w, 0.003, 'rubber', up=Vector((0, 1, 0)))
    m.finish(dirt_height=0.0)
    export_module('wall_clock', folder='')


def pallet():
    reset()
    m = Mesh('pallet')
    for y in (-0.5, 0, 0.5):
        m.box(-0.6, y - 0.05, 0, 0.6, y + 0.05, 0.1, 'planks')
    for x in [-0.55 + k * 0.1833 for k in range(7)]:
        m.box(x - 0.045, -0.55, 0.1, x + 0.045, 0.55, 0.125, 'planks')
    m.finish(bevel=0.003, dirt_height=0.0)
    export_module('pallet', folder='')


def cable_reel():
    reset()
    m = Mesh('cable_reel')
    col = Collision()
    r, w = 0.6, 0.5
    for y in (-w / 2, w / 2):
        m.cyl((0, y - 0.025, r), (0, y + 0.025, r), r, 'planks', seg=24)
    m.cyl((0, -w / 2, r), (0, w / 2, r), 0.42, 'rubber', seg=24)
    m.cyl((0, -w / 2 - 0.03, r), (0, w / 2 + 0.03, r), 0.08, 'steel_dark', seg=12)
    m.finish(bevel=0.003, dirt_height=0.0)
    col.box(-r, -w / 2 - 0.03, 0, r, w / 2 + 0.03, 2 * r)
    export_module('cable_reel', folder='dressing', surface='wood', description='绕着电缆的木线轴，1.2 米高。原点在地面上的中心。', collision=col)


def extinguisher():
    reset()
    m = Mesh('extinguisher')
    m.box(-0.08, -0.01, 0.2, 0.08, 0, 0.6, 'steel_dark')
    revolve(m, [(0.0, 0.1), (0.08, 0.1), (0.085, 0.14), (0.085, 0.52), (0.06, 0.58), (0.02, 0.6)], 'paint_red', seg=16, center=(0, -0.1, 0))
    m.cyl((0, -0.1, 0.6), (0, -0.1, 0.66), 0.018, 'steel_dark', seg=8)
    m.beam((0, -0.1, 0.65), (0.08, -0.1, 0.68), 0.02, 0.01, 'steel_dark')
    m.sweep([(0.01 * math.cos(t * math.pi / 3), 0.01 * math.sin(t * math.pi / 3)) for t in range(6)],
            [(0.0, -0.12, 0.62), (0.07, -0.18, 0.55), (0.09, -0.19, 0.3)], 'rubber')
    m.finish(dirt_height=0.0)
    export_module('extinguisher', folder='')


def papers():
    reset()
    rnd = random.Random(1)
    m = Mesh('papers')
    for k in range(9):
        x, y = rnd.uniform(-0.6, 0.6), rnd.uniform(-0.4, 0.4)
        a = rnd.uniform(0, math.pi)
        c, s = math.cos(a), math.sin(a)
        w, h = 0.105, 0.148
        z = 0.001 + k * 0.0006
        pts = [(x + c * dx - s * dy, y + s * dx + c * dy) for dx, dy in ((-w, -h), (w, -h), (w, h), (-w, h))]
        m.quad(*[(px, py, z) for px, py in pts], 'paper')
    m.finish(dirt_height=0.0)
    export_module('papers', folder='')


def junction_box():
    reset()
    m = Mesh('junction_box')
    m.box(-0.2, -0.15, -0.25, 0.2, 0, 0.25, 'teal_paint')
    m.box(-0.18, -0.16, -0.23, 0.18, -0.15, 0.23, 'teal_paint')
    m.box(-0.07, -0.17, 0.05, 0.07, -0.16, 0.15, 'paint_yellow')
    for x in (-0.1, 0.0, 0.1):
        m.cyl((x, -0.07, 0.25), (x, -0.07, 0.6), 0.02, 'steel_dark', seg=8)
    m.finish(bevel=0.003, dirt_height=0.0)
    export_module('junction_box', folder='')


def mug():
    reset()
    m = Mesh('mug')
    revolve(m, [(0.0, 0.0), (0.04, 0.0), (0.042, 0.1), (0.036, 0.1), (0.034, 0.01), (0.0, 0.01)], 'concrete_light', seg=16)
    m.sweep([(0.006 * math.cos(t * math.pi / 3), 0.006 * math.sin(t * math.pi / 3)) for t in range(6)],
            [(0.04, 0, 0.08), (0.07, 0, 0.07), (0.07, 0, 0.03), (0.04, 0, 0.02)], 'concrete_light', up=Vector((0, 1, 0)))
    m.finish(dirt_height=0.0)
    export_module('mug', folder='')


def cable_hanging(L=8.6):
    """A heavy cable torn off a lamp, hanging down with a frayed end. Origin at the top."""
    reset()
    m = Mesh('cable_hanging')
    pts = []
    for i in range(25):
        t = i / 24
        pts.append((0.5 * math.sin(t * math.pi * 0.9) + 0.15 * t, 0.12 * math.sin(t * 5.0), -L * t))
    m.sweep([(0.025 * math.cos(k * math.pi / 4), 0.025 * math.sin(k * math.pi / 4)) for k in range(8)], pts, 'rubber', up=Vector((0, 1, 0)))
    end = Vector(pts[-1])
    rnd = random.Random(3)
    for k in range(7):
        d = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), -1.4)).normalized()
        m.cyl(end, end + d * rnd.uniform(0.08, 0.16), 0.004, 'rust', seg=4)
    # the broken lamp fitting it hangs from
    m.box(-0.12, -0.12, -0.05, 0.12, 0.12, 0.05, 'steel_dark')
    m.cyl((0, 0, -0.05), (0, 0, -0.2), 0.08, 'teal_paint', seg=12, r1=0.18)
    m.finish(dirt_height=0.0)
    export_module('cable_hanging', folder='')


if __name__ == '__main__':
    w = args()[0]
    globals()[w]()
