class_name Paint
## 给模型上色。模型里名字以 Paint 开头的材质会被染成指定的颜色，
## 木头、螺丝、玻璃边之类的零件保持原样。

static var _cache := {}


## Tints the painted parts of every mesh under `model`.
static func apply(model: Node, color: Color) -> void:
	if model == null:
		return
	var meshes := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for mesh: MeshInstance3D in meshes:
		if mesh.mesh == null:
			continue
		for i in mesh.mesh.get_surface_count():
			var mat := mesh.mesh.surface_get_material(i)
			if mat is BaseMaterial3D and mat.resource_name.begins_with("Paint"):
				mesh.set_surface_override_material(i, _painted(mat, color))


static func _painted(mat: BaseMaterial3D, color: Color) -> BaseMaterial3D:
	var key := "%d/%s" % [mat.get_instance_id(), color.to_html()]
	if _cache.has(key):
		return _cache[key]
	var copy: BaseMaterial3D = mat.duplicate()
	var tint := color
	if mat.albedo_texture:
		# A textured surface reads darker than its color, so the tint is lifted to match.
		tint = Color(minf(color.r * 1.7, 1.0), minf(color.g * 1.7, 1.0), minf(color.b * 1.7, 1.0))
	tint.a = mat.albedo_color.a
	copy.albedo_color = tint
	_cache[key] = copy
	return copy

