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


## A wooden crate material: a frame and boards on every face of a box of this size.
static func crate_material(color: Color, size: Vector3) -> ShaderMaterial:
	var key := "crate%s%s" % [color.to_html(), size]
	if _material_cache.has(key):
		return _material_cache[key]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://kit/materials/crate.gdshader")
	mat.set_shader_parameter("albedo", color)
	mat.set_shader_parameter("box_size", size)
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
