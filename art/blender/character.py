"""The Actor's default character: Quaternius' CC0 "Superhero Male" body with four
clips from Quaternius' CC0 Universal Animation Library (Idle, Walk, Talk, Hit),
joined in Blender and exported as one .glb with 1K textures.
Sources (not in the repo): Superhero_Male_FullBody.gltf and UAL1_Standard.glb.
The body ships wearing only shorts, so the script models work clothes on it: a shirt,
trousers and boots cut from the body's own surface (they keep its skin weights, so they
move with every animation) and a hard hat on the head bone.
Run with: blender -b --factory-startup --python character.py -- <folder with the sources>"""
import sys, os, bpy, bmesh, math
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lib import REPO, TEX, material, smart_uv, smooth, select_only, preview

SRC = sys.argv[sys.argv.index('--') + 1]
OUT = os.path.join(REPO, 'kit', 'models', 'character')
os.makedirs(OUT, exist_ok=True)
CLIPS = {'Idle_Loop': 'Idle', 'Walk_Loop': 'Walk', 'Idle_Talking_Loop': 'Talk', 'Hit_Chest': 'Hit'}

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, 'Superhero_Male_FullBody.gltf'))
hero = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
hero.name = 'Character'
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, 'UAL1_Standard.glb'))
for o in set(bpy.data.objects) - before:
    bpy.data.objects.remove(o, do_unlink=True)
# the helper sphere that ships with the body is not part of the character
for o in list(bpy.data.objects):
    if o.type == 'MESH' and o.name.startswith('Icosphere'):
        bpy.data.objects.remove(o, do_unlink=True)

keep = []
for act in list(bpy.data.actions):
    base = act.name.rsplit('_Armature', 1)[0]
    if base in CLIPS:
        act.name = CLIPS[base]
        keep.append(act)
    else:
        bpy.data.actions.remove(act)
hero.animation_data_create()
for act in keep:
    tr = hero.animation_data.nla_tracks.new()
    tr.name = act.name
    tr.strips.new(act.name, int(act.frame_range[0]), act)
    tr.mute = True
hero.animation_data.action = None


# --- Work clothes -------------------------------------------------------------
body = bpy.data.objects['SuperHero_Male']
GROUP = {g.index: g.name for g in body.vertex_groups}
TO_BODY = body.matrix_world.inverted() @ hero.matrix_world


def bone(name, tail=False):
    b = hero.data.bones[name]
    return TO_BODY @ (b.tail_local if tail else b.head_local)


def face_part(f, deform):
    """The bone that most of a face's corners follow."""
    votes = {}
    for v in f.verts:
        w = v[deform]
        if w:
            g = max(w.items(), key=lambda kv: kv[1])[0]
            votes[GROUP[g]] = votes.get(GROUP[g], 0) + 1
    return max(votes.items(), key=lambda kv: kv[1])[0] if votes else None


UP = Vector((0, 0, 1))
TORSO = {'pelvis', 'spine_01', 'spine_02', 'spine_03', 'neck_01'}
ARMS = {'clavicle_l', 'clavicle_r', 'upperarm_l', 'upperarm_r', 'lowerarm_l', 'lowerarm_r', 'hand_l', 'hand_r'}
LEGS = {'pelvis', 'thigh_l', 'thigh_r', 'calf_l', 'calf_r', 'foot_l', 'foot_r', 'ball_l', 'ball_r'}
waist = bone('pelvis') + UP * 0.05
neck = bone('neck_01') + UP * 0.03
ankle = (bone('foot_l') + bone('foot_r')) * 0.5


def wrist_cut(side):
    d = (bone('hand_' + side) - bone('lowerarm_' + side)).normalized()
    return ({'lowerarm_' + side, 'hand_' + side}, bone('hand_' + side) - d * 0.035, -d)


# Each garment: the bones whose skin it covers, then cuts (bones, point, normal):
# the cut trims those bones' part of the garment, keeping the side the normal points to.
GARMENTS = {
    'Shirt': (TORSO | ARMS, [(TORSO, waist, UP),
                             (TORSO | {'clavicle_l', 'clavicle_r'}, neck, Vector((0, 0.45, -1)).normalized()),
                             wrist_cut('l'), wrist_cut('r')]),
    'Trousers': (LEGS, [(LEGS, waist + UP * 0.05, -UP), (LEGS, ankle + UP * 0.05, UP)]),
    'Boots': ({'calf_l', 'calf_r', 'foot_l', 'foot_r', 'ball_l', 'ball_r'}, [
        ({'calf_l', 'calf_r', 'foot_l', 'foot_r', 'ball_l', 'ball_r'}, ankle + UP * 0.09, -UP)]),
}


def inside(name, co, part, margin):
    bones, cuts = GARMENTS[name]
    if part not in bones:
        return False
    return all(part not in cb or (co - pt).dot(no) >= margin for cb, pt, no in cuts)


def garment(name, mat, offset, thickness, tile, hull=False):
    bones, cuts = GARMENTS[name]
    ob = body.copy()
    ob.data = body.data.copy()
    ob.name = ob.data.name = name
    body.users_collection[0].objects.link(ob)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    deform = bm.verts.layers.deform.active
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if face_part(f, deform) not in bones], context='FACES')
    # Straight hems: slice each cut through its part of the garment and drop the far side.
    for cut_bones, pt, no in cuts:
        faces = [f for f in bm.faces if face_part(f, deform) in cut_bones]
        geom = set(faces)
        for f in faces:
            geom.update(f.edges)
            geom.update(f.verts)
        bmesh.ops.bisect_plane(bm, geom=list(geom), dist=1e-6, plane_co=pt, plane_no=no, clear_inner=True)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * offset
    if hull:
        # A boot is one closed shell around each foot, without toes.
        keep = set()
        for side in (-1, 1):
            verts = [v for v in bm.verts if v.co.x * side > 0]
            out = bmesh.ops.convex_hull(bm, input=verts)
            keep.update(g for g in out['geom'] if isinstance(g, bmesh.types.BMFace))
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep], context='FACES')
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    smart_uv(ob, tile, angle=50)
    if hull:
        smooth(ob, 50)
        return ob
    mod = ob.modifiers.new('Solidify', 'SOLIDIFY')
    mod.thickness = thickness
    mod.offset = -1.0
    mod.use_rim = True
    select_only(ob)
    while ob.modifiers[0] != mod:
        bpy.ops.object.modifier_move_up(modifier=mod.name)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    smooth(ob, 60)
    return ob


shirt = material('Shirt', 'plaster', color=(0.20, 0.27, 0.35), roughness=0.95, use_color_map=False, normal=0.25)
trousers = material('Trousers', 'plaster', color=(0.11, 0.12, 0.15), roughness=0.95, use_color_map=False, normal=0.25)
boots = material('Boots', 'leather', color=(0.16, 0.11, 0.08), roughness=0.6, use_color_map=False, normal=1.0)
garment('Shirt', shirt, 0.012, 0.014, 0.3)
garment('Trousers', trousers, 0.008, 0.014, 0.3)
garment('Boots', boots, 0.012, 0.0, 0.2, hull=True)

# The skin under the clothes is never seen; removing it stops it poking through.
bm = bmesh.new()
bm.from_mesh(body.data)
deform = bm.verts.layers.deform.active
bmesh.ops.delete(bm, context='FACES', geom=[
    f for f in bm.faces
    if any(inside(g, f.calc_center_median(), face_part(f, deform), 0.02) for g in GARMENTS)])
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
bm.to_mesh(body.data)
bm.free()

# Hard hat: a dome with a peak and a rim, sized to the head and bound to the head bone.
hg = [g.index for g in body.vertex_groups if g.name == 'Head'][0]
head = [body.matrix_world @ v.co for v in body.data.vertices
        if v.groups and max(v.groups, key=lambda g: g.weight).group == hg]
lo = Vector((min(p.x for p in head), min(p.y for p in head), min(p.z for p in head)))
hi = Vector((max(p.x for p in head), max(p.y for p in head), max(p.z for p in head)))
rx, ry = (hi.x - lo.x) * 0.5 * 1.02, (hi.y - lo.y) * 0.5 * 1.02
base_z = hi.z - (hi.z - lo.z) * 0.33
cx, cy = (lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5
bm = bmesh.new()
SEG, RINGS = 32, 8
rings = []
for r in range(RINGS + 1):
    a = r / RINGS * math.pi * 0.5
    ring = []
    for s in range(SEG):
        t = s / SEG * math.tau
        k = math.cos(a)
        ring.append(bm.verts.new((cx + math.cos(t) * rx * k, cy + math.sin(t) * ry * k,
                                  base_z + math.sin(a) * (hi.z - base_z + 0.025))))
    rings.append(ring)
for r in range(RINGS):
    for s in range(SEG):
        a, b = rings[r][s], rings[r][(s + 1) % SEG]
        c, d = rings[r + 1][(s + 1) % SEG], rings[r + 1][s]
        bm.faces.new((a, b, c, d))
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
# Rim all round, wider at the front (the body faces -Y in Blender)
rim = []
for v in rings[0]:
    d = Vector((v.co.x - cx, v.co.y - cy, 0))
    front = max(0.0, -d.normalized().y)
    grow = 0.018 + 0.035 * front ** 2
    rim.append(bm.verts.new(v.co + d.normalized() * grow + Vector((0, 0, -0.004 - 0.01 * front))))
for s in range(SEG):
    bm.faces.new((rings[0][(s + 1) % SEG], rings[0][s], rim[s], rim[(s + 1) % SEG]))
# A ridge over the top, front to back
bm.normal_update()
for v in bm.verts:
    if abs(v.co.x - cx) < rx * 0.12 and v.co.z > base_z + 0.02:
        v.co += v.normal * 0.006
hat_me = bpy.data.meshes.new('HardHat')
bm.to_mesh(hat_me)
bm.free()
hat = bpy.data.objects.new('HardHat', hat_me)
body.users_collection[0].objects.link(hat)
hat.data.materials.append(material('HardHat', None, color=(0.85, 0.62, 0.08), roughness=0.35))
mod = hat.modifiers.new('Solidify', 'SOLIDIFY'); mod.thickness = 0.006; mod.offset = 1.0
select_only(hat)
bpy.ops.object.modifier_apply(modifier='Solidify')
smooth(hat, 50)
vg = hat.vertex_groups.new(name='Head')
vg.add(range(len(hat.data.vertices)), 1.0, 'REPLACE')
hat.parent = hero
arm = hat.modifiers.new('Armature', 'ARMATURE'); arm.object = hero

# 1K textures are plenty for a character the player sees across a room
for img in bpy.data.images:
    if bpy.path.abspath(img.filepath).startswith(TEX):
        continue   # our own clothing textures, already small
    if img.size[0] > 1024:
        img.scale(1024, 1024)
    img.filepath_raw = ''

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)), 'character.blend'), compress=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, 'character.glb'), export_format='GLB',
                          export_image_format='JPEG', export_jpeg_quality=85,
                          export_animation_mode='NLA_TRACKS', export_cameras=False, export_lights=False)
print('EXPORTED character', [a.name for a in keep])
if '--preview' in sys.argv:
    preview('character', azim=-30, elev=10, size=600)
