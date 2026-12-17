class_name KitUtil
## 模板里各个节点共用的小工具。一般不需要直接使用它。

## 按钮、触发区等节点通知目标时用的动作。
## Toggle：在打开和关闭之间切换。Activate：打开或启动。Deactivate：关闭或停止。
enum Action { TOGGLE, ACTIVATE, DEACTIVATE }

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_PROPS := 4

static var _material_cache := {}


## Sends an action to every target.
## Targets with activate()/deactivate()/toggle() methods get those called.
## Sound players play or stop, particles start or stop, an AnimationPlayer plays or pauses.
## Any other Node3D, CanvasItem or light just gets shown or hidden,
## so a button can switch a lamp on and off with no code at all.
static func send(targets: Array, action: Action) -> void:
	for target in targets:
		if target == null or not is_instance_valid(target):
			continue
		var method := ""
		match action:
			Action.TOGGLE: method = "toggle"
			Action.ACTIVATE: method = "activate"
			Action.DEACTIVATE: method = "deactivate"
		if target.has_method(method):
			target.call(method)
		elif target is AudioStreamPlayer or target is AudioStreamPlayer3D:
			# Sounds play and stop.
			var on: bool = not target.playing if action == Action.TOGGLE else action == Action.ACTIVATE
			if on:
				target.play()
			else:
				target.stop()
		elif target is GPUParticles3D or target is CPUParticles3D:
			# Particles start and stop. One-shot particles fire again.
			var on: bool = not target.emitting if action == Action.TOGGLE else action == Action.ACTIVATE
			if on and target.one_shot:
				target.restart()
			target.emitting = on
		elif target is AnimationPlayer:
			# Plays the animation set as Autoplay, or the first one.
			var on: bool = not target.is_playing() if action == Action.TOGGLE else action == Action.ACTIVATE
			if not on:
				target.pause()
			elif target.current_animation != "":
				target.play()
			else:
				var anim: String = target.autoplay
				if anim == "":
					for name in target.get_animation_list():
						if name != "RESET":
							anim = name
							break
				if anim != "":
					target.play(anim)
		elif "visible" in target:
			match action:
				Action.TOGGLE: target.visible = not target.visible
				Action.ACTIVATE: target.visible = true
				Action.DEACTIVATE: target.visible = false
		else:
			push_warning("%s does not know how to %s." % [target.name, method])


## A plain colored material, shared between nodes that use the same color.
static func color_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.75
	if color.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.no_depth_test = false
	_material_cache[key] = mat
	return mat


## Returns the player in the current scene, or null.
static func find_player(tree: SceneTree) -> Node:
	if tree == null:
		return null
	return tree.get_first_node_in_group("player")


## Returns the key name bound to an input action, like "E".
## Where to put short-lived things like debris, sounds and marks: the level the node is in.
## Usually that is the current scene. If the level was added some other way,
## it is the node's topmost parent under the root, so they still go away with the level.
static func level_of(node: Node) -> Node:
	var tree := node.get_tree()
	var scene := tree.current_scene
	if scene and (scene == node or scene.is_ancestor_of(node)):
		return scene
	var top := node
	while top.get_parent() and top.get_parent() != tree.root:
		top = top.get_parent()
	return top


static func key_name(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return "?"
	for event in InputMap.action_get_events(action_name):
		if event is InputEventKey:
			var code: Key = event.keycode
			if code == KEY_NONE:
				code = event.physical_keycode
			if code == KEY_SPACE:
				return "空格"
			return OS.get_keycode_string(code)
		if event is InputEventMouseButton:
			match event.button_index:
				MOUSE_BUTTON_LEFT: return "左键"
				MOUSE_BUTTON_RIGHT: return "右键"
				MOUSE_BUTTON_MIDDLE: return "中键"
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN: return "滚轮"
	return "?"


## Adds a generated child that is hidden from the scene tree and never saved.
static func add_internal(parent: Node, child: Node) -> Node:
	parent.add_child(child, false, Node.INTERNAL_MODE_BACK)
	return child


## True when the user added their own mesh or collision shape as a child.
## Nodes that build their own shape skip it in that case.
static func has_custom_shape(node: Node) -> bool:
	for child in node.get_children(false):
		if child is MeshInstance3D or child is CollisionShape3D or child is CSGShape3D:
			return true
	return false


## Puts a copy of a model under parent as a generated child that is hidden from the
## scene tree and never saved. The kit's own models live in res://kit/models/.
static func add_model(parent: Node, scene: PackedScene) -> Node3D:
	return add_internal(parent, scene.instantiate()) as Node3D


## Finds a named part of a model, like the cap of a button. null when there is none.
static func find_part(model: Node, part: String) -> Node3D:
	if model == null:
		return null
	return model.find_child(part, true, false) as Node3D


## Takes a part out of its model so it can be moved under another node.
static func take_part(part: Node) -> Node:
	part.get_parent().remove_child(part)
	part.owner = null
	for child in part.find_children("*", "", true, false):
		child.owner = null
	return part


## Gives the painted parts of a model a color.
## In the kit's Blender files, a material whose name starts with "Paint" is painted;
## wood, bolts, glass edges and the like keep their own look.
static func paint(model: Node, color: Color) -> void:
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
	var key := "paint%d/%s" % [mat.get_instance_id(), color.to_html()]
	if _material_cache.has(key):
		return _material_cache[key]
	var copy: BaseMaterial3D = mat.duplicate()
	var tint := color
	if mat.albedo_texture:
		# A textured surface is darker than its color, so the tint is lifted to match.
		tint = Color(minf(color.r * 1.7, 1.0), minf(color.g * 1.7, 1.0), minf(color.b * 1.7, 1.0))
	tint.a = mat.albedo_color.a
	copy.albedo_color = tint
	_material_cache[key] = copy
	return copy


## Scales and moves a model so its bounding box exactly fills a box of this size,
## centered on the parent's origin.
static func fit_model(node: Node3D, target: Vector3) -> void:
	node.scale = Vector3.ONE
	node.position = Vector3.ZERO
	var box := local_bounds(node, Transform3D.IDENTITY)
	if box.size.x <= 0.0 or box.size.y <= 0.0 or box.size.z <= 0.0:
		return
	var s := target / box.size
	node.scale = s
	node.position = -(box.position + box.size * 0.5) * s


## The bounding box of every mesh under a node, in that node's own space.
static func local_bounds(node: Node, xform: Transform3D) -> AABB:
	var box := AABB()
	var found := false
	for child in node.get_children():
		if not child is Node3D:
			continue
		var t: Transform3D = xform * child.transform
		var b := AABB()
		var has := false
		if child is VisualInstance3D:
			b = t * child.get_aabb()
			has = true
		var inner := local_bounds(child, t)
		if inner.size != Vector3.ZERO:
			b = b.merge(inner) if has else inner
			has = true
		if has:
			box = box.merge(b) if found else b
			found = true
	return box
