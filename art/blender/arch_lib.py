"""Helpers for the architecture and set-dressing models of chapter 1.

Unlike the props in lib.py, these models carry no textures of their own. Each face only names a
material (brick, plaster, rust ...); kit/materials/arch/<name>.tres supplies the look in Godot, so
every model shares one set of textures. UVs are box-projected in metres, and the vertex colour
holds baked dirt that collects near the ground and in corners.

export_module() writes three files:
    kit/models/arch/<name>.glb        the mesh
    kit/models/arch/<name>.glb.import import settings that map the material names to the .tres
    kit/<folder>/<name>.tscn          a StaticBody3D with the model and box collision shapes

Coordinates are Blender's (Z up). Godot gets X, Z, -Y: Blender's -Y faces Godot's +Z.
"""
import bpy, bmesh, math, os, sys, json
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
MODELS = os.path.join(REPO, 'kit', 'models', 'arch')
MATDIR = 'res://kit/materials/arch'

# Viewport colours, only for previews in Blender.
PREVIEW = {
    'brick': (0.35, 0.16, 0.12), 'plaster': (0.7, 0.68, 0.62), 'concrete': (0.5, 0.5, 0.48), 'concrete_indoor': (0.52, 0.52, 0.5),
    'concrete_dark': (0.3, 0.3, 0.3), 'concrete_light': (0.68, 0.68, 0.66), 'cobble': (0.4, 0.38, 0.35),
    'asphalt': (0.22, 0.22, 0.22), 'rust': (0.45, 0.25, 0.15), 'rust_heavy': (0.5, 0.22, 0.1),
    'plates': (0.3, 0.3, 0.32), 'teal_paint': (0.2, 0.45, 0.4), 'corrugated': (0.5, 0.52, 0.55),
    'diamond': (0.4, 0.4, 0.42), 'planks': (0.3, 0.22, 0.15), 'tiles': (0.75, 0.82, 0.82),
    'grating': (0.2, 0.2, 0.2), 'fence': (0.6, 0.6, 0.6), 'glass_dirty': (0.4, 0.5, 0.5),
    'glass_frosted': (0.8, 0.8, 0.8), 'lamp_warm': (1, 0.8, 0.5), 'lamp_red': (1, 0.2, 0.1),
    'screen_green': (0.2, 0.8, 0.4), 'rubber': (0.05, 0.05, 0.05), 'steel_dark': (0.15, 0.15, 0.16),
    'paint_yellow': (0.75, 0.55, 0.08), 'paint_red': (0.5, 0.08, 0.06), 'cloth': (0.22, 0.2, 0.17),
    'paper': (0.8, 0.8, 0.72), 'hazard': (0.7, 0.55, 0.1), 'stone_wall': (0.45, 0.42, 0.35), 'roof_tiles': (0.4, 0.25, 0.2), 'yellow_paint': (0.75, 0.6, 0.15),
}

# Which Surface each structure gets (footsteps and impact sounds).
SURFACES = {'concrete', 'metal', 'wood', 'glass', 'rubber'}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.unit_settings.system = 'METRIC'


def material(name):
    m = bpy.data.materials.get(name)
    if m:
        return m
    m = bpy.data.materials.new(name)
    c = PREVIEW.get(name, (0.6, 0.6, 0.6))
    m.diffuse_color = (*c, 1.0)
    m.use_nodes = True
    b = m.node_tree.nodes.get('Principled BSDF')
    if b:
        b.inputs['Base Color'].default_value = (*c, 1.0)
    return m


class Mesh:
    """Collects geometry for one object. Every primitive names its material."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.mats = []

    def mi(self, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        return self.mats.index(mat)

    def _tag(self, faces, mat):
        i = self.mi(mat)
        for f in faces:
            f.material_index = i

    # --- primitives -----------------------------------------------------------------------
    def box(self, x0, y0, z0, x1, y1, z1, mat):
        """Axis-aligned box between two corners."""
        return self.box_m(Matrix.Translation(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)),
                          (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), mat)

    def box_m(self, matrix, size, mat):
        r = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = r['verts']
        bmesh.ops.scale(self.bm, vec=Vector(size), verts=verts)
        bmesh.ops.transform(self.bm, matrix=matrix, verts=verts)
        faces = list({f for v in verts for f in v.link_faces})
        self._tag(faces, mat)
        return verts

    def beam(self, p0, p1, w, h, mat, up=Vector((0, 0, 1)), roll=0.0):
        """A box from p0 to p1 with cross-section w (sideways) by h (up)."""
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        L = d.length
        x = d.normalized()
        u = Vector(up)
        if abs(x.dot(u)) > 0.99:
            u = Vector((0, 1, 0)) if abs(x.y) < 0.9 else Vector((1, 0, 0))
        y = u.cross(x).normalized()
        z = x.cross(y).normalized()
        m = Matrix((x, y, z)).transposed().to_4x4()
        m = m @ Matrix.Rotation(roll, 4, 'X')
        m.translation = (p0 + p1) / 2
        return self.box_m(m, (L, w, h), mat)

    def cyl(self, p0, p1, r, mat, seg=16, cap=True, r1=None):
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        r1 = r if r1 is None else r1
        res = bmesh.ops.create_cone(self.bm, cap_ends=cap, cap_tris=False, segments=seg,
                                    radius1=r, radius2=r1, depth=d.length)
        verts = res['verts']
        rot = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        rot.translation = (p0 + p1) / 2
        bmesh.ops.transform(self.bm, matrix=rot, verts=verts)
        faces = list({f for v in verts for f in v.link_faces})
        self._tag(faces, mat)
        return verts

    def prism(self, pts, z0, z1, mat, matrix=Matrix()):
        """Extrudes a 2D outline (x, y) from height z0 to z1, then applies matrix."""
        vb = [self.bm.verts.new(matrix @ Vector((x, y, z0))) for x, y in pts]
        vt = [self.bm.verts.new(matrix @ Vector((x, y, z1))) for x, y in pts]
        faces = [self.bm.faces.new(list(reversed(vb))), self.bm.faces.new(vt)]
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            faces.append(self.bm.faces.new((vb[i], vb[j], vt[j], vt[i])))
        self._tag(faces, mat)
        return vb + vt

    def sweep(self, profile, path, mat, closed_profile=True, closed_path=False, cap=True, up=Vector((0, 0, 1)), scales=None):
        """Sweeps a 2D profile [(u, v)] along a list of 3D points. u is sideways, v is up."""
        path = [Vector(p) for p in path]
        rings = []
        n = len(path)
        for i, p in enumerate(path):
            if closed_path:
                t = (path[(i + 1) % n] - path[i - 1]).normalized()
            elif i == 0:
                t = (path[1] - path[0]).normalized()
            elif i == n - 1:
                t = (path[-1] - path[-2]).normalized()
            else:
                t = ((path[i + 1] - path[i]).normalized() + (path[i] - path[i - 1]).normalized()).normalized()
            u = Vector(up)
            if abs(t.dot(u)) > 0.98:
                u = Vector((1, 0, 0))
            side = t.cross(u).normalized()
            vup = side.cross(t).normalized()
            s = scales[i] if scales else 1.0
            rings.append([self.bm.verts.new(p + side * a * s + vup * b * s) for a, b in profile])
        faces = []
        m = len(profile)
        segs = n if closed_path else n - 1
        for i in range(segs):
            r0, r1 = rings[i], rings[(i + 1) % n]
            for j in range(m if closed_profile else m - 1):
                k = (j + 1) % m
                faces.append(self.bm.faces.new((r0[j], r0[k], r1[k], r1[j])))
        if cap and closed_profile and not closed_path:
            faces.append(self.bm.faces.new(list(reversed(rings[0]))))
            faces.append(self.bm.faces.new(rings[-1]))
        self._tag(faces, mat)
        return [v for r in rings for v in r]

    def quad(self, a, b, c, d, mat):
        f = self.bm.faces.new([self.bm.verts.new(Vector(p)) for p in (a, b, c, d)])
        self._tag([f], mat)
        return f

    def add(self, other):
        """Merges another Mesh into this one (materials remapped by name)."""
        me = bpy.data.meshes.new('tmp')
        other.bm.to_mesh(me)
        remap = [self.mi(m) for m in other.mats]
        for p in me.polygons:
            p.material_index = remap[p.material_index] if p.material_index < len(remap) else 0
        self.bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        other.bm.free()

    # --- finishing ------------------------------------------------------------------------
    def finish(self, bevel=0.0, smooth=35, dirt_height=0.8, dirt_from=None, parent=None, weld=True, recalc=True):
        """recalc=False keeps the faces turned the way they were built, for open single sheets
        (a ceiling lining under a roof) whose facing can't be worked out from the shape."""
        if weld:
            bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=0.0005)
        if recalc:
            bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        for m in self.mats:
            me.materials.append(material(m))
        if parent:
            ob.parent = parent
        if bevel > 0:
            select_only(ob)
            mod = ob.modifiers.new('Bevel', 'BEVEL')
            mod.width = bevel
            mod.segments = 1
            mod.limit_method = 'ANGLE'
            mod.angle_limit = math.radians(40)
            mod.use_clamp_overlap = True
            mod.harden_normals = True
            bpy.ops.object.modifier_apply(modifier=mod.name)
        for p in me.polygons:
            p.use_smooth = True
        me.set_sharp_from_angle(angle=math.radians(smooth))
        uv_box(ob)
        bake_dirt(ob, dirt_height, dirt_from)
        return ob


def select_only(ob):
    bpy.ops.object.select_all(action='DESELECT')
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def cut(ob, cutter_mesh, keep_cutter=False):
    """Boolean-subtracts a Mesh (or object) from ob."""
    if isinstance(cutter_mesh, Mesh):
        cutter = cutter_mesh.finish(weld=False)
    else:
        cutter = cutter_mesh
    select_only(ob)
    mod = ob.modifiers.new('Cut', 'BOOLEAN')
    mod.operation = 'DIFFERENCE'
    mod.solver = 'EXACT'
    mod.object = cutter
    bpy.ops.object.modifier_apply(modifier=mod.name)
    if not keep_cutter:
        bpy.data.objects.remove(cutter, do_unlink=True)
    uv_box(ob)
    return ob


def uv_box(ob):
    """Box-projects UVs in metres. Walls keep Z as V, so brick courses stay level."""
    me = ob.data
    if not me.uv_layers:
        me.uv_layers.new(name='UVMap')
    uv = me.uv_layers.active.data
    mw = ob.matrix_world
    for p in me.polygons:
        n = p.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            co = mw @ me.vertices[me.loops[li].vertex_index].co
            if ax == 2:
                u, v = co.x, co.y * (1 if n.z > 0 else -1)
            elif ax == 0:
                u, v = co.y * (1 if n.x > 0 else -1), co.z
            else:
                u, v = co.x * (-1 if n.y > 0 else 1), co.z
            uv[li].uv = (u, v)


def bake_dirt(ob, height=0.8, base=None):
    """Vertex colour R: 1 = clean, darker near the object's lowest point (or base) and in creases."""
    me = ob.data
    for a in list(me.color_attributes):
        me.color_attributes.remove(a)
    attr = me.color_attributes.new('Color', 'BYTE_COLOR', 'CORNER')
    zs = [v.co.z for v in me.vertices]
    if not zs:
        return
    z0 = min(zs) if base is None else base
    for p in me.polygons:
        for li in p.loop_indices:
            z = me.vertices[me.loops[li].vertex_index].co.z - z0
            t = min(max(z / height, 0.0), 1.0) if height > 0 else 1.0
            c = 0.25 + 0.75 * (t * t * (3 - 2 * t))
            attr.data[li].color = (c, c, c, 1.0)
    me.color_attributes.active_color = attr


# --- collision and export ------------------------------------------------------------------
class Collision:
    def __init__(self):
        self.boxes = []      # (center, size, rot_z_degrees) in Blender coordinates
        self.cylinders = []  # (center, radius, height) vertical

    def box(self, x0, y0, z0, x1, y1, z1, rot=0.0):
        self.boxes.append((((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), rot))

    def box_c(self, center, size, rot=0.0):
        self.boxes.append((tuple(center), tuple(size), rot))

    def box_m(self, matrix, size):
        """A box of size (x, y, z) placed by a Blender matrix (rotation and translation)."""
        self.boxes.append((tuple(matrix.translation), tuple(size), matrix.to_3x3()))

    def beam(self, p0, p1, w, h, up=Vector((0, 0, 1))):
        """Collision for Mesh.beam with the same arguments."""
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        x = d.normalized()
        u = Vector(up)
        if abs(x.dot(u)) > 0.99:
            u = Vector((0, 1, 0)) if abs(x.y) < 0.9 else Vector((1, 0, 0))
        y = u.cross(x).normalized()
        z = x.cross(y).normalized()
        m = Matrix((x, y, z)).transposed().to_4x4()
        m.translation = (p0 + p1) / 2
        self.box_m(m, (d.length, w, h))

    def cylinder(self, x, y, z0, z1, r):
        self.cylinders.append(((x, y, (z0 + z1) / 2), r, abs(z1 - z0)))


def _g(v):
    """Blender point to Godot point."""
    return (v[0], v[2], -v[1])


def _f(x):
    return ('%.4f' % x).rstrip('0').rstrip('.') if abs(x) > 1e-6 else '0'


def export_module(name, folder='architecture', surface='concrete', description='', collision=None,
                  root_type='StaticBody3D', script='res://kit/architecture/structure.gd', extra_nodes=''):
    os.makedirs(MODELS, exist_ok=True)
    path = os.path.join(MODELS, name + '.glb')
    bpy.ops.export_scene.gltf(
        filepath=path, export_format='GLB', export_image_format='NONE', export_apply=True,
        export_yup=True, export_cameras=False, export_lights=False, export_extras=False,
        export_vertex_color='ACTIVE', export_animations=False, use_selection=False)
    mats = sorted({m.name for o in bpy.context.scene.objects if o.type == 'MESH' for m in o.data.materials if m})
    _write_import(path, mats)
    if folder:
        _write_tscn(name, folder, surface, description, collision or Collision(), root_type, script, extra_nodes)
    blend_dir = os.path.join(HERE, 'arch')
    os.makedirs(blend_dir, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(blend_dir, name + '.blend'), compress=True)
    print('EXPORTED', name, mats)


def _write_import(path, mats):
    rel = 'res://' + os.path.relpath(path, REPO)
    sub = ', '.join('"%s": {"use_external/enabled": true, "use_external/path": "%s/%s.tres"}' % (m, MATDIR, m) for m in mats)
    old_uid = ''
    ip = path + '.import'
    if os.path.exists(ip):
        for line in open(ip):
            if line.startswith('uid='):
                old_uid = line
    with open(ip, 'w') as f:
        f.write('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n')
        if old_uid:
            f.write(old_uid)
        f.write('\n[deps]\n\nsource_file="%s"\n\n[params]\n\n' % rel)
        f.write('nodes/root_type=""\nnodes/root_name=""\nmeshes/ensure_tangents=true\nmeshes/generate_lods=true\n')
        f.write('meshes/create_shadow_meshes=true\nmeshes/light_baking=1\nanimation/import=false\n')
        f.write('_subresources={"materials": {%s}}\n' % sub)


def _write_tscn(name, folder, surface, description, col, root_type, script, extra_nodes):
    out_dir = os.path.join(REPO, 'kit', folder)
    os.makedirs(out_dir, exist_ok=True)
    cls = ''.join(w.capitalize() for w in name.split('_'))
    lines = ['[gd_scene format=3]', '',
             '[ext_resource type="PackedScene" path="res://kit/models/arch/%s.glb" id="1_model"]' % name]
    if script:
        lines.append('[ext_resource type="Script" path="%s" id="2_script"]' % script)
    if surface:
        lines.append('[ext_resource type="Resource" path="res://kit/physics/surfaces/%s.tres" id="3_surface"]' % surface)
    lines.append('')
    for i, (c, s, r) in enumerate(col.boxes):
        lines += ['[sub_resource type="BoxShape3D" id="Box_%d"]' % i, 'size = Vector3(%s, %s, %s)' % (_f(s[0]), _f(s[2]), _f(s[1])), '']
    for i, (c, r, h) in enumerate(col.cylinders):
        lines += ['[sub_resource type="CylinderShape3D" id="Cyl_%d"]' % i, 'height = %s' % _f(h), 'radius = %s' % _f(r), '']
    lines.append('[node name="%s" type="%s"]' % (cls, root_type))
    if description:
        lines.append('editor_description = "%s"' % description.replace('"', '\\"'))
    if script:
        lines.append('script = ExtResource("2_script")')
    if surface:
        lines.append('surface = ExtResource("3_surface")')
    lines += ['', '[node name="Model" parent="." instance=ExtResource("1_model")]', '']
    for i, (c, s, r) in enumerate(col.boxes):
        g = _g(c)
        if isinstance(r, Matrix):
            # Godot basis = C R C^-1 with C: (x, y, z) -> (x, z, -y)
            C = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))
            G = C @ r @ C.inverted()
            # Transform3D lists the basis row by row
            basis = tuple(G[i][j] for i in range(3) for j in range(3))
        else:
            a = math.radians(r)
            ca, sa = math.cos(a), math.sin(a)
            # Blender rotation about Z is a rotation about Godot's Y by the same angle.
            basis = (ca, 0, sa, 0, 1, 0, -sa, 0, ca)
        lines += ['[node name="Shape%d" type="CollisionShape3D" parent="."]' % i,
                  'transform = Transform3D(%s, %s, %s, %s)' % (', '.join(_f(b) for b in basis), _f(g[0]), _f(g[1]), _f(g[2])),
                  'shape = SubResource("Box_%d")' % i, '']
    for i, (c, r, h) in enumerate(col.cylinders):
        g = _g(c)
        lines += ['[node name="Round%d" type="CollisionShape3D" parent="."]' % i,
                  'transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, %s, %s, %s)' % (_f(g[0]), _f(g[1]), _f(g[2])),
                  'shape = SubResource("Cyl_%d")' % i, '']
    if extra_nodes:
        lines.append(extra_nodes)
    with open(os.path.join(out_dir, name + '.tscn'), 'w') as f:
        f.write('\n'.join(lines).rstrip() + '\n')


def args():
    return sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []


# --- shapes used by many pieces --------------------------------------------------------------
def arch_outline(x0, x1, z0, z_spring, rise, seg=12):
    """Outline (x, z) of an opening with a segmental arch on top."""
    w = (x1 - x0) / 2
    cx = (x0 + x1) / 2
    if rise <= 0:
        return [(x0, z0), (x1, z0), (x1, z_spring), (x0, z_spring)]
    R = (w * w + rise * rise) / (2 * rise)
    cz = z_spring + rise - R
    a0 = math.asin(w / R)
    pts = [(x0, z0), (x1, z0)]
    for i in range(seg + 1):
        a = -a0 + 2 * a0 * i / seg
        pts.append((cx + R * math.sin(a), cz + R * math.cos(a)))
    pts = pts[:2] + pts[2:][::-1][::-1]
    # right side up, arch from right to left
    out = [(x0, z0), (x1, z0)]
    for i in range(seg + 1):
        a = a0 - 2 * a0 * i / seg
        out.append((cx + R * math.sin(a), cz + R * math.cos(a)))
    return out


def opening_cutter(outline, y0, y1, name='cutter'):
    """A prism through a wall (wall plane is XZ, thickness along Y) from an (x, z) outline."""
    m = Mesh(name)
    rot = Matrix.Rotation(math.radians(90), 4, 'X')  # (x, y, z) -> (x, -z, y)
    pts = [(x, z) for x, z in outline]
    # prism extrudes along local z; rotate so local y becomes world z and local z becomes -world y
    m.prism(pts, -y1, -y0, 'brick', matrix=rot)
    return m
