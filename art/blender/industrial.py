"""Industrial wall and ceiling details: pipes, a fuse box, a vent and a hazard stripe.
Run with one name:  blender -b --factory-startup --python art/blender/industrial.py -- pipe_straight

  pipe_straight  1 m of 0.12 m pipe along +X from the origin, flanges at both ends.
  pipe_elbow     A 90 degree bend: comes in along +X, leaves upward. Origin where the straight run ends.
  pipe_bracket   A wall clamp. The back plate sits on the wall at the origin, the pipe axis is 0.14 m out.
  fuse_box       A painted steel box, 0.5 x 0.7 x 0.2 m, with a conduit going up. Back centre at the origin.
  wall_vent      A louvred vent, 0.6 x 0.35 m. Back centre at the origin.
  hazard_stripe  A 1 m long strip of yellow and black diagonal stripes, 0.12 m tall, laid flat on a wall.

Wall pieces face Blender -Y, which is Godot +Z, so their backs sit on a wall behind them."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

name = sys.argv[sys.argv.index('--') + 1]
reset()
pipe_paint = material('PaintPipe', 'metal_dark', color=(0.33, 0.36, 0.33), metallic=0.4, roughness=0.6)
steel = material('Steel', 'metal_brushed', metallic=1.0)
box_paint = material('PaintBox', 'metal_dark', color=(0.42, 0.45, 0.42), metallic=0.35, roughness=0.55)
dark = material('Dark', 'metal_dark', color=(0.03, 0.03, 0.03), metallic=0.5, roughness=0.7, use_color_map=False)
yellow = material('HazardYellow', 'metal_dark', color=(0.85, 0.62, 0.06), metallic=0.2, roughness=0.6, use_color_map=False)
black = material('HazardBlack', 'metal_dark', color=(0.035, 0.035, 0.03), metallic=0.2, roughness=0.65, use_color_map=False)
R = 0.06          # pipe radius
SEGS = 20


def flange(bm, x, axis='X', center=(0, 0, 0)):
    c = list(center)
    i = 'XYZ'.index(axis)
    c[i] = x
    add_cyl(bm, R * 1.55, 0.025, tuple(c), axis=axis, segs=SEGS)
    # Bolt heads around the flange
    for k in range(6):
        a = math.tau * k / 6 + 0.3
        o = [0, 0, 0]
        o[(i + 1) % 3] = math.cos(a) * R * 1.3
        o[(i + 2) % 3] = math.sin(a) * R * 1.3
        p = [c[j] + o[j] for j in range(3)]
        p[i] = x
        add_cyl(bm, 0.009, 0.04, tuple(p), axis=axis, segs=6)


root = empty(name)

if name == 'pipe_straight':
    bm = bmesh.new()
    add_cyl(bm, R, 1.0, (0.5, 0, 0), axis='X', segs=SEGS)
    p = new_object('Pipe', bm, [pipe_paint], root)
    smooth(p, 40)
    smart_uv(p, 1.0)
    bm = bmesh.new()
    flange(bm, 0.0125)
    flange(bm, 0.9875)
    f = new_object('Flanges', bm, [steel], root)
    bevel(f, 0.003, 1, angle=35)
    smooth(f, 40)
    cube_uv(f, 0.3)

elif name == 'pipe_elbow':
    # A swept torus quarter: centre of the bend at (0, 0, BEND).
    BEND = 0.2
    bm = bmesh.new()
    rings = []
    steps = 12
    for s in range(steps + 1):
        t = math.pi / 2 * s / steps
        centre = Vector((BEND * math.sin(t), 0, BEND - BEND * math.cos(t)))
        tangent = Vector((math.cos(t), 0, math.sin(t)))
        side = Vector((0, 1, 0))
        up = tangent.cross(side)
        ring = []
        for k in range(SEGS):
            a = math.tau * k / SEGS
            ring.append(bm.verts.new(centre + (side * math.cos(a) + up * math.sin(a)) * R))
        rings.append(ring)
    for s in range(steps):
        for k in range(SEGS):
            j = (k + 1) % SEGS
            bm.faces.new((rings[s][k], rings[s][j], rings[s + 1][j], rings[s + 1][k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p = new_object('Pipe', bm, [pipe_paint], root)
    smooth(p, 60)
    smart_uv(p, 1.0)
    bm = bmesh.new()
    flange(bm, 0.0125)
    flange(bm, BEND - 0.0125, axis='Z', center=(BEND, 0, 0))
    f = new_object('Flanges', bm, [steel], root)
    bevel(f, 0.003, 1, angle=35)
    smooth(f, 40)
    cube_uv(f, 0.3)

elif name == 'pipe_bracket':
    OUT = 0.14
    bm = bmesh.new()
    add_box(bm, (0.1, 0.012, 0.16), (0, -0.006, 0))                    # plate on the wall
    add_box(bm, (0.035, OUT - R - 0.01, 0.03), (0, -(OUT - R) / 2 - 0.005, 0))   # arm out to the pipe
    plate = new_object('Plate', bm, [steel], root)
    bevel(plate, 0.002, 1, angle=35)
    smooth(plate, 40)
    cube_uv(plate, 0.3)
    # The clamp: a band round a pipe that runs along X
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, segments=SEGS, radius1=R + 0.004, radius2=R + 0.004, depth=0.035)
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, 'Y'), verts=bm.verts)
    bmesh.ops.translate(bm, vec=(0, -OUT, 0), verts=bm.verts)
    band = new_object('Band', bm, [steel], root)
    sol = band.modifiers.new('Solid', 'SOLIDIFY')
    sol.thickness = 0.007
    sol.offset = 1.0
    apply_mods(band)
    smooth(band, 40)
    cube_uv(band, 0.3)
    bm = bmesh.new()
    for z in (-0.055, 0.055):
        add_cyl(bm, 0.01, 0.012, (0, -0.018, z), axis='Y', segs=6)
    add_cyl(bm, 0.008, 0.03, (0, -OUT, R + 0.02), axis='Z', segs=6)
    bolts = new_object('Bolts', bm, [steel], root)
    smooth(bolts, 40)

elif name == 'fuse_box':
    W, H, D = 0.5, 0.7, 0.2
    bm = bmesh.new()
    add_box(bm, (W, D - 0.02, H), (0, -D / 2 + 0.01 - 0.0, 0))
    body = new_object('Body', bm, [box_paint], root)
    body.location = (0, 0, 0)
    bevel(body, 0.01, 2, angle=30)
    smooth(body, 30)
    cube_uv(body, 1.0)
    # The door: a slightly smaller panel standing proud of the front, with a gap all round
    bm = bmesh.new()
    add_box(bm, (W - 0.03, 0.018, H - 0.03), (0, -D + 0.0, 0))
    door = new_object('Door', bm, [box_paint], root)
    bevel(door, 0.006, 2, angle=30)
    smooth(door, 30)
    cube_uv(door, 1.0)
    # Hinges, handle and lock
    bm = bmesh.new()
    for z in (-0.22, 0.22):
        add_cyl(bm, 0.012, 0.09, (-W / 2 + 0.01, -D - 0.005, z), axis='Z', segs=10)
    add_box(bm, (0.03, 0.03, 0.12), (W / 2 - 0.06, -D - 0.022, 0))
    add_cyl(bm, 0.018, 0.02, (W / 2 - 0.06, -D - 0.02, 0.1), axis='Y', segs=12)
    hw = new_object('Hardware', bm, [steel], root)
    bevel(hw, 0.003, 1, angle=35)
    smooth(hw, 35)
    cube_uv(hw, 0.3)
    # Warning sign: a yellow triangle with a black lightning bolt
    bm = bmesh.new()
    tri = [bm.verts.new((x, -D - 0.0105, z)) for x, z in ((-0.08, 0.12), (0.08, 0.12), (0.0, 0.26))]
    bm.faces.new(tri)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.y > 0:
            f.normal_flip()
    sign = new_object('Sign', bm, [yellow], root)
    bm = bmesh.new()
    bolt = [(0.012, 0.235), (-0.025, 0.175), (0.0, 0.175), (-0.015, 0.135), (0.028, 0.19), (0.003, 0.19), (0.02, 0.235)]
    vs = [bm.verts.new((x, -D - 0.0115, z)) for x, z in bolt]
    bm.faces.new(vs)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    for f in bm.faces:
        f.normal_update()
        if f.normal.y > 0:
            f.normal_flip()
    new_object('SignBolt', bm, [black], root)
    # Conduit going up from the top into the ceiling
    bm = bmesh.new()
    add_cyl(bm, 0.022, 1.0, (0.12, -0.06, H / 2 + 0.5), axis='Z', segs=12)
    add_cyl(bm, 0.03, 0.04, (0.12, -0.06, H / 2 + 0.02), axis='Z', segs=8)
    for z in (0.45, 0.95):
        add_box(bm, (0.07, 0.065, 0.02), (0.12, -0.035, H / 2 + z))
    c = new_object('Conduit', bm, [steel], root)
    smooth(c, 40)
    cube_uv(c, 0.3)

elif name == 'wall_vent':
    W, H = 0.6, 0.35
    bm = bmesh.new()
    # Frame: four bars round the opening
    t = 0.035
    add_box(bm, (W, 0.03, t), (0, -0.015, H / 2 - t / 2))
    add_box(bm, (W, 0.03, t), (0, -0.015, -H / 2 + t / 2))
    add_box(bm, (t, 0.03, H - 2 * t), (-W / 2 + t / 2, -0.015, 0))
    add_box(bm, (t, 0.03, H - 2 * t), (W / 2 - t / 2, -0.015, 0))
    n = 7
    gh = H - 2 * t
    for i in range(n):
        z = -gh / 2 + gh * (i + 0.5) / n
        b = bmesh.new()
        add_box(b, (W - 2 * t, 0.04, 0.004), (0, 0, 0))
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(-40), 3, 'X'), verts=b.verts)
        bmesh.ops.translate(b, vec=(0, -0.02, z), verts=b.verts)
        join(bm, b)
    fr = new_object('Frame', bm, [box_paint], root)
    bevel(fr, 0.003, 1, angle=30)
    smooth(fr, 30)
    cube_uv(fr, 0.6)
    bm = bmesh.new()
    add_box(bm, (W - 2 * t, 0.01, H - 2 * t), (0, -0.002, 0))
    new_object('Back', bm, [dark], root)
    bm = bmesh.new()
    for sx in (-1, 1):
        for sz in (-1, 1):
            add_cyl(bm, 0.007, 0.006, (sx * (W / 2 - t / 2), -0.032, sz * (H / 2 - t / 2)), axis='Y', segs=8)
    sc = new_object('Screws', bm, [steel], root)
    smooth(sc, 40)

elif name == 'hazard_stripe':
    L, H, T = 1.0, 0.12, 0.006
    bm = bmesh.new()
    add_box(bm, (L, T, H), (L / 2, -T / 2, 0))
    # Cut the plate along diagonal lines, then paint every other band.
    STRIPE = 0.07
    k = -1
    while k * STRIPE < L + H:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=(k * STRIPE, 0, 0), plane_no=(1, 0, -1))
        k += 1
    ob = new_object('Stripe', bm, [yellow, black], root)
    for p in ob.data.polygons:
        c = p.center
        band = math.floor((c.x - c.z) / STRIPE)
        p.material_index = band % 2
    flat(ob)

export(name)
if '--preview' in sys.argv:
    preview(name, azim=-150, elev=18)
