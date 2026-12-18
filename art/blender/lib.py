"""Shared helpers for the model scripts in this folder.

Each script builds one model in Blender, saves the .blend next to itself and
exports a glTF into kit/models/. Run one with:
    blender -b --factory-startup --python art/blender/push_button.py
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
TEX = os.path.join(REPO, 'art', 'textures')
OUT = os.path.join(REPO, 'kit', 'models')


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'


def _img(path, non_color):
    img = bpy.data.images.load(path, check_existing=True)
    if non_color:
        img.colorspace_settings.name = 'Non-Color'
    return img


def material(name, tex=None, color=(0.8, 0.8, 0.8), metallic=0.0, roughness=0.5,
             emission=None, alpha=1.0, normal=1.0, use_color_map=True):
    """A PBR material. tex is a texture set in art/textures: <tex>_col/_nrm/_rgh/_met.jpg.
    Name a material Paint... to let Godot tint it with the node's color."""
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*color, 1.0)
    b.inputs['Metallic'].default_value = metallic
    b.inputs['Roughness'].default_value = roughness
    y = 300
    if tex:
        p = lambda s: os.path.join(TEX, f'{tex}_{s}.jpg')
        if use_color_map and os.path.exists(p('col')):
            n = nt.nodes.new('ShaderNodeTexImage'); n.image = _img(p('col'), False); n.location = (-600, y)
            nt.links.new(n.outputs['Color'], b.inputs['Base Color'])
        if os.path.exists(p('rgh')):
            n = nt.nodes.new('ShaderNodeTexImage'); n.image = _img(p('rgh'), True); n.location = (-600, y - 300)
            nt.links.new(n.outputs['Color'], b.inputs['Roughness'])
        if use_color_map and os.path.exists(p('met')) and metallic > 0:
            n = nt.nodes.new('ShaderNodeTexImage'); n.image = _img(p('met'), True); n.location = (-600, y - 600)
            nt.links.new(n.outputs['Color'], b.inputs['Metallic'])
        if os.path.exists(p('nrm')) and normal > 0:
            n = nt.nodes.new('ShaderNodeTexImage'); n.image = _img(p('nrm'), True); n.location = (-900, y - 900)
            nm = nt.nodes.new('ShaderNodeNormalMap'); nm.location = (-300, y - 900)
            nm.inputs['Strength'].default_value = normal
            nt.links.new(n.outputs['Color'], nm.inputs['Color'])
            nt.links.new(nm.outputs['Normal'], b.inputs['Normal'])
    if emission:
        b.inputs['Emission Color'].default_value = (*emission, 1.0)
        b.inputs['Emission Strength'].default_value = 1.0
    if alpha < 1.0:
        b.inputs['Alpha'].default_value = alpha
        m.blend_method = 'BLEND'
    return m


def new_object(name, bm, mats=(), parent=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    for m in mats:
        me.materials.append(m)
    if parent:
        ob.parent = parent
    return ob


def empty(name, parent=None, location=(0, 0, 0)):
    ob = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = location
    if parent:
        ob.parent = parent
    return ob


def select_only(ob):
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def _auto_smooth(me, angle):
    # Blender 4.1 replaced the mesh's auto smooth setting with sharp edges.
    if hasattr(me, 'use_auto_smooth'):
        me.use_auto_smooth = True
        me.auto_smooth_angle = math.radians(angle)
    else:
        me.set_sharp_from_angle(angle=math.radians(angle))


def bevel(ob, width, segments=2, angle=40, limit='ANGLE', profile=0.5, clamp=True):
    _auto_smooth(ob.data, angle)
    mod = ob.modifiers.new('Bevel', 'BEVEL')
    mod.width = width
    mod.segments = segments
    mod.limit_method = limit
    mod.angle_limit = math.radians(angle)
    mod.profile = profile
    mod.use_clamp_overlap = clamp
    mod.harden_normals = True
    apply_mods(ob)


def subsurf(ob, levels=2):
    mod = ob.modifiers.new('Subsurf', 'SUBSURF')
    mod.levels = levels
    mod.render_levels = levels
    apply_mods(ob)


def apply_mods(ob):
    select_only(ob)
    for mod in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def smooth(ob, angle=35):
    me = ob.data
    for p in me.polygons:
        p.use_smooth = True
    _auto_smooth(me, angle)


def flat(ob):
    for p in ob.data.polygons:
        p.use_smooth = False


def cube_uv(ob, tile=1.0):
    """Box-projects UVs so one texture repeat covers `tile` metres on every side."""
    select_only(ob)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.cube_project(cube_size=tile, correct_aspect=True, clip_to_bounds=False, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    # cube_project works in object space; move by object scale
    return ob


def smart_uv(ob, tile=1.0, angle=60):
    """Unwraps by islands, then scales the UVs so the texture is `tile` metres across."""
    select_only(ob)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=0.02, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    # Bring the islands to world scale: area-weighted ratio of 3D to UV size.
    me = ob.data
    uv = me.uv_layers.active.data
    a3 = sum(p.area for p in me.polygons)
    a2 = 0.0
    for p in me.polygons:
        pts = [uv[i].uv for i in p.loop_indices]
        for i in range(1, len(pts) - 1):
            a2 += abs((pts[i] - pts[0]).cross(pts[i + 1] - pts[0])) * 0.5
    if a2 > 0:
        s = math.sqrt(a3 / a2) / tile
        for l in uv:
            l.uv = l.uv * s
    return ob


def assign(ob, mat_index, faces_pred):
    for p in ob.data.polygons:
        if faces_pred(p):
            p.material_index = mat_index


def export(name, keep_blend=True):
    os.makedirs(OUT, exist_ok=True)
    if keep_blend:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, name + '.blend'), relative_remap=True, compress=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT, name + '.gltf'), export_format='GLTF_SEPARATE',
        export_texture_dir='textures', export_apply=True, export_yup=True,
        export_cameras=False, export_lights=False, export_extras=False,
        export_animations=True, export_image_format='AUTO', use_selection=False)
    print('EXPORTED', name)


def preview(name, size=420, dist=1.6, elev=22, azim=35, target=None, samples=24, fit=None):
    """Renders a quick look at the scene to /tmp/prev_<name>.png."""
    sc = bpy.context.scene
    obs = [o for o in sc.objects if o.type == 'MESH']
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in obs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    center = target or (lo + hi) * 0.5
    radius = (hi - lo).length * 0.5
    cam_d = bpy.data.cameras.new('PrevCam'); cam_d.lens = 50
    cam = bpy.data.objects.new('PrevCam', cam_d); sc.collection.objects.link(cam)
    e, a = math.radians(elev), math.radians(azim)
    d = radius * dist * 2.2 if fit is None else fit
    cam.location = center + Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))) * d
    cam.rotation_euler = (center - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.camera = cam
    sun_d = bpy.data.lights.new('PrevSun', 'SUN'); sun_d.energy = 3.0
    sun = bpy.data.objects.new('PrevSun', sun_d); sc.collection.objects.link(sun)
    sun.rotation_euler = (math.radians(50), math.radians(10), math.radians(40))
    world = bpy.data.worlds.new('PrevWorld'); world.use_nodes = True
    world.node_tree.nodes['Background'].inputs['Color'].default_value = (0.35, 0.37, 0.4, 1)
    world.node_tree.nodes['Background'].inputs['Strength'].default_value = 0.8
    sc.world = world
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    sc.render.resolution_x = sc.render.resolution_y = size
    sc.render.filepath = f'/tmp/prev_{name}.png'
    bpy.ops.render.render(write_still=True)
    for o in (cam, sun):
        bpy.data.objects.remove(o)
    sc.world = None


# --- small modelling helpers -------------------------------------------------
_AXIS_ROT = {'Z': None, 'X': ('Y', 90), 'Y': ('X', 90)}


def join(dst, src):
    """Moves everything in bmesh src into bmesh dst."""
    me = bpy.data.meshes.new('_tmp')
    src.to_mesh(me)
    src.free()
    dst.from_mesh(me)
    bpy.data.meshes.remove(me)
    return dst


def add_box(bm, size, center=(0, 0, 0)):
    """Adds a box of `size` (x, y, z) centred at `center` and returns its new faces."""
    b = bmesh.new()
    bmesh.ops.create_cube(b, size=1.0)
    bmesh.ops.scale(b, vec=size, verts=b.verts)
    bmesh.ops.translate(b, vec=center, verts=b.verts)
    join(bm, b)


def add_cyl(bm, r, depth, center=(0, 0, 0), axis='Z', segs=16, r2=None):
    """Adds a closed cylinder (or cone when r2 is given) along `axis`."""
    b = bmesh.new()
    bmesh.ops.create_cone(b, cap_ends=True, segments=segs, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    rot = _AXIS_ROT[axis]
    if rot:
        bmesh.ops.rotate(b, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(rot[1]), 3, rot[0]), verts=b.verts)
    bmesh.ops.translate(b, vec=center, verts=b.verts)
    join(bm, b)


def add_profile_x(bm, pts, x0, x1, closed=True):
    """Extrudes a 2D profile of (y, z) points along X from x0 to x1, capping the ends."""
    b = bmesh.new()
    a = [b.verts.new((x0, y, z)) for y, z in pts]
    c = [b.verts.new((x1, y, z)) for y, z in pts]
    n = len(pts)
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        b.faces.new((a[i], a[j], c[j], c[i]))
    if closed:
        b.faces.new(list(reversed(a)))
        b.faces.new(c)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    join(bm, b)


def fracture(ob, pieces=20, noise=0.6, seed=1, margin=0.0005, inner_mat=1, points=None):
    """Breaks a mesh object into Voronoi cells with Blender's Cell Fracture add-on.
    Returns the new piece objects (the original is removed). Inner faces get material
    slot `inner_mat`. `points` (object-space) overrides the random seed points."""
    import random
    bpy.ops.preferences.addon_enable(module='object_fracture_cell')
    random.seed(seed)
    me = ob.data
    lo = Vector([min(v.co[i] for v in me.vertices) for i in range(3)])
    hi = Vector([max(v.co[i] for v in me.vertices) for i in range(3)])
    if points is None:
        points = [tuple(lo[i] + random.random() * (hi[i] - lo[i]) for i in range(3)) for _ in range(pieces)]
    pts = bpy.data.meshes.new('_pts')
    pts.from_pydata(points, [], [])
    po = bpy.data.objects.new('_pts', pts)
    bpy.context.scene.collection.objects.link(po)
    po.parent = ob
    before = set(bpy.data.objects)
    select_only(ob)
    bpy.ops.object.add_fracture_cell_objects(source={'VERT_CHILD'}, source_limit=0, source_noise=noise,
                                             margin=margin, material_index=inner_mat, use_recenter=True,
                                             use_remove_original=False, use_sharp_edges=True,
                                             use_sharp_edges_apply=True, use_smooth_faces=False,
                                             collection_name='')
    new = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    bpy.data.objects.remove(po)
    bpy.data.objects.remove(ob)
    return new
