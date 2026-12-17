"""Debris pieces that broken props and panels throw around. Each piece fits a
1 x 1 x 1 box centred on its origin, so the game can scale it to the size of the
piece it spawns:
  Wood0..2      splintered board chunks (grain along X)
  Glass0..2     thin glass shards (thin along Z)
  Concrete0..3  rough chunks, broken off a block with Cell Fracture
  Metal0..1     bent, torn sheet steel"""
import sys, os, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import *

reset()
random.seed(9)
wood = material('Wood', 'wood_planks', roughness=0.8)
glass = material('PaintGlass', None, color=(0.7, 0.85, 0.95), roughness=0.06, alpha=0.35)
conc = material('Concrete', 'concrete_rough', roughness=0.9)
conc_in = material('ConcreteInside', 'concrete', color=(0.45, 0.43, 0.41), roughness=1.0, use_color_map=False)
metal = material('PaintMetal', 'metal_dark', color=(0.45, 0.48, 0.5), metallic=0.6, roughness=0.5, use_color_map=False)
root = empty('Debris')
made = []


def normalise(ob):
    """Moves and scales the mesh so it exactly fills a unit box centred on the origin."""
    me = ob.data
    lo = Vector([min(v.co[i] for v in me.vertices) for i in range(3)])
    hi = Vector([max(v.co[i] for v in me.vertices) for i in range(3)])
    c, s = (lo + hi) / 2, hi - lo
    for v in me.vertices:
        v.co = Vector(((v.co.x - c.x) / s.x, (v.co.y - c.y) / s.y, (v.co.z - c.z) / s.z))
    made.append(ob)


# Wood: a board chunk, subdivided along its length, its ends pulled into splinters
for k in range(3):
    bm = bmesh.new()
    add_box(bm, (1.0, 0.3, 0.12), (0, 0, 0))
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) > 0.1], cuts=5)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.x - e.verts[1].co.x) > 0.5], cuts=2)
    for v in bm.verts:
        if abs(v.co.x) > 0.49:
            v.co.x += math.copysign(random.uniform(-0.25, 0.15), v.co.x)
    o = new_object(f'Wood{k}', bm, [wood], root)
    smooth(o, 30)
    me = o.data
    uvl = me.uv_layers.new(name='UV')
    row = random.randrange(9)
    for p in me.polygons:
        for li in p.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            uvl.data[li].uv = (co.x / 4 + random.random() * 0, (row + 0.5) / 9 + (co.y if abs(p.normal.z) > 0.5 else co.z) * 0.3)
    normalise(o)

# Glass: random convex shards in the XY plane, thin in Z
for k in range(3):
    bm = bmesh.new()
    n = random.randint(3, 5)
    angs = sorted(random.uniform(0, math.tau) for _ in range(n))
    pts = [(math.cos(a) * random.uniform(0.5, 1.0), math.sin(a) * random.uniform(0.5, 1.0)) for a in angs]
    top = [bm.verts.new((x, y, 0.03)) for x, y in pts]
    bot = [bm.verts.new((x, y, -0.03)) for x, y in pts]
    bm.faces.new(top); bm.faces.new(list(reversed(bot)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = new_object(f'Glass{k}', bm, [glass], root)
    flat(o)
    cube_uv(o, 1.0)
    normalise(o)

# Concrete: fracture a block and keep four good-sized chunks
bm = bmesh.new()
add_box(bm, (1, 1, 1), (0, 0, 0))
block = new_object('Block', bm, [conc, conc_in], root)
pieces = fracture(block, pieces=9, noise=0.4, margin=0.0)
pieces.sort(key=lambda o: -len(o.data.vertices))
for k, o in enumerate(pieces[:4]):
    o.name = f'Concrete{k}'
    o.parent = root
    o.location = (0, 0, 0)
    cube_uv(o, 0.6)
    normalise(o)
for o in pieces[4:]:
    bpy.data.objects.remove(o)

# Metal: a sheet with a fold and a torn edge
for k in range(2):
    bm = bmesh.new()
    bmesh.ops.create_grid(bm, x_segments=8, y_segments=6, size=0.5)
    for v in bm.verts:
        x, y = v.co.x, v.co.y
        v.co.z = 0.25 * max(0.0, x - 0.05 * k) ** 1.2 * (1.5 if k else 1.0) + 0.04 * math.sin(y * 9 + k)
        if abs(y) > 0.49:
            v.co.y += math.copysign(random.uniform(-0.08, 0.0), y)
    o = new_object(f'Metal{k}', bm, [metal], root)
    mod = o.modifiers.new('Thick', 'SOLIDIFY'); mod.thickness = 0.03
    apply_mods(o)
    smooth(o, 40)
    cube_uv(o, 0.6)
    normalise(o)

# preview: lay them out in a row
for i, o in enumerate(made):
    o.location = ((i % 6) * 1.5, (i // 6) * 1.5, 0)
preview('debris', azim=20, elev=40)
for o in made:
    o.location = (0, 0, 0)
export('debris')
