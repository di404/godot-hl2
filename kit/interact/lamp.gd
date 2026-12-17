@tool
@icon("res://kit/icons/lamp.svg")
class_name Lamp
extends Node3D
## 灯。一个会发光的灯泡，可以用按钮、触发区或演出开关。
##
## 和直接放一个 OmniLight3D 相比，它关着的时候灯泡还在，只是暗着；打开时会先闪几下再亮稳，
## 像老旧的灯管一样，演出里“灯亮起来”会更有感觉。
## 自带的灯具是一盏搪瓷灯罩的吊灯（在 Blender 里做的模型）。
## 想换成自己的灯具模型，把 MeshInstance3D 作为子节点加进来，自带的灯具就会消失。
## 把 Hang Length 设成大于 0，灯就会用一根电线吊在节点下面，被东西碰到时会晃来晃去。

## 灯现在是不是亮着。
@export var on := true:
	set(value):
		on = value
		_apply(on)
## 灯光的颜色。
@export var color := Color(1.0, 0.86, 0.65):
	set(value):
		color = value
		_rebuild()
## 亮度。
@export_range(0.0, 16.0, 0.1) var brightness := 2.0:
	set(value):
		brightness = value
		_rebuild()
## 灯光能照多远（米）。
@export_range(0.5, 60.0, 0.5, "suffix:m") var light_range := 8.0:
	set(value):
		light_range = value
		_rebuild()
## 是否投下影子。影子好看，但灯多了会变卡。
@export var shadows := true:
	set(value):
		shadows = value
		_rebuild()
## 勾选后，打开时会先闪几下再亮稳。
@export var flicker_when_turned_on := true
## 大于 0 时，灯用这么长的电线吊着：节点放在天花板上，灯泡在它下面这么远的地方。
## 扔东西砸它、推它或者附近爆炸，它都会晃起来，影子也跟着晃。设成 0 就是固定不动的灯。
## 吊着的灯总是用自带的灯具，自己加进来的模型会留在天花板上，可以当灯座。
@export_range(0.0, 10.0, 0.05, "suffix:m") var hang_length := 0.0:
	set(value):
		hang_length = value
		_rebuild()
## 开关时的声音。
@export var switch_sound: AudioStream = preload("res://kit/sounds/lamp.wav")

var _light: OmniLight3D
const MODEL := preload("res://kit/models/lamp.gltf")
# How far above the bulb's middle the cord starts, in the Blender file.
const CORD_TOP := 0.2

var _bulb: MeshInstance3D
var _bulb_material: StandardMaterial3D
var _parts: Node3D
var _audio: AudioStreamPlayer3D
var _flicker: Tween
var _bob: RigidBody3D
var _cord: MeshInstance3D
var _next_bump_ms := 0


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _parts:
		_parts.queue_free()
	_parts = KitUtil.add_internal(self, Node3D.new())
	var holder: Node3D = _parts
	_bob = null
	_cord = null
	if hang_length > 0.0:
		holder = _make_hanging()
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.light_energy = brightness
	_light.omni_range = light_range
	_light.shadow_enabled = shadows
	holder.add_child(_light)
	_bulb = null
	_bulb_material = null
	if _bob or not _has_custom_mesh():
		var fixture := MODEL.instantiate()
		holder.add_child(fixture)
		_bulb = KitUtil.find_part(fixture, "Bulb") as MeshInstance3D
		# The bulb glows with the light's color, so it gets a material of its own.
		_bulb_material = StandardMaterial3D.new()
		_bulb_material.roughness = 0.2
		for part: MeshInstance3D in fixture.find_children("*", "MeshInstance3D", true, false):
			# The bulb and its socket should not block the bulb's own light.
			if part.name in ["Bulb", "BulbBase", "Socket", "Collar", "Cord"]:
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _bulb:
			_bulb.material_override = _bulb_material
		var cord := KitUtil.find_part(fixture, "Cord") as MeshInstance3D
		if cord and _bob:
			# A hanging lamp's cord is stretched from the ceiling to the lamp every frame.
			KitUtil.take_part(cord)
			_parts.add_child(cord)
			_cord = cord
			_update_cord()
		elif cord:
			# A fixed lamp keeps a short piece of cord above it.
			cord.scale = Vector3(1, 0.5, 1)
			cord.position = Vector3(0, CORD_TOP + 0.25, 0)
	_apply(on)


# The lamp hangs from a cord: a small rigid body pinned to the node's origin.
# Returns the node that the light and bulb go under.
func _make_hanging() -> Node3D:
	_bob = RigidBody3D.new()
	_bob.mass = 4.0
	_bob.linear_damp = 0.35
	_bob.angular_damp = 1.0
	_bob.collision_layer = KitUtil.LAYER_PROPS
	_bob.collision_mask = KitUtil.LAYER_WORLD | KitUtil.LAYER_PLAYER | KitUtil.LAYER_PROPS
	_bob.set_meta("can_pick_up", false)
	_bob.contact_monitor = true
	_bob.max_contacts_reported = 2
	_bob.body_entered.connect(_on_bumped)
	_bob.position = Vector3(0, -hang_length, 0)
	_bob.freeze = Engine.is_editor_hint()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.14
	shape.shape = sphere
	_bob.add_child(shape)
	_parts.add_child(_bob)
	var pin := PinJoint3D.new()
	_parts.add_child(pin)
	pin.node_b = pin.get_path_to(_bob)
	return _bob


func _process(_delta: float) -> void:
	if _cord:
		_update_cord()


# Stretches the cord from the ceiling to the top of the bulb.
func _update_cord() -> void:
	var top := global_position
	var bottom := _bob.global_position + _bob.global_basis.y * CORD_TOP
	var length := maxf(top.distance_to(bottom), 0.01)
	var up := (top - bottom) / length
	var side := up.cross(Vector3.FORWARD)
	if side.length() < 0.1:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	_cord.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3(1, length, 1)), (top + bottom) * 0.5)


## Pushes a hanging lamp so it swings. Does nothing for a fixed lamp.
func swing(push: Vector3) -> void:
	if _bob:
		_bob.apply_central_impulse(push)


# A knock makes a lit lamp blink for a moment.
func _on_bumped(_body: Node) -> void:
	if not on or Engine.is_editor_hint() or Time.get_ticks_msec() < _next_bump_ms:
		return
	_next_bump_ms = Time.get_ticks_msec() + 800
	if _flicker and _flicker.is_running():
		return
	_flicker = create_tween()
	_flicker.tween_callback(_apply.bind(false))
	_flicker.tween_interval(0.05)
	_flicker.tween_callback(_apply.bind(true))
	_flicker.tween_interval(0.08)
	_flicker.tween_callback(_apply.bind(false))
	_flicker.tween_interval(0.04)
	_flicker.tween_callback(_apply.bind(true))


func _has_custom_mesh() -> bool:
	for child in get_children():
		if child is MeshInstance3D:
			return true
	return false


# Shows the lamp as lit or dark, without sound or flicker.
func _apply(lit: bool) -> void:
	if _light == null:
		return
	_light.visible = lit
	if _bulb_material:
		_bulb_material.albedo_color = color.lerp(Color.WHITE, 0.5) if lit else Color(0.35, 0.35, 0.33)
		_bulb_material.emission_enabled = lit
		_bulb_material.emission = color
		_bulb_material.emission_energy_multiplier = 4.0


## Turns the lamp on. Called by buttons, triggers and scenes.
func activate() -> void:
	if on:
		return
	on = true
	_play_switch()
	if flicker_when_turned_on and not Engine.is_editor_hint():
		_start_flicker()


## Turns the lamp off.
func deactivate() -> void:
	if not on:
		return
	if _flicker:
		_flicker.kill()
	on = false
	_play_switch()


func toggle() -> void:
	if on:
		deactivate()
	else:
		activate()


func is_on() -> bool:
	return on


# A few quick blinks before the light settles, like an old tube light warming up.
func _start_flicker() -> void:
	if _flicker:
		_flicker.kill()
	_flicker = create_tween()
	var lit := false
	for i in randi_range(3, 5):
		_flicker.tween_callback(_apply.bind(lit))
		_flicker.tween_interval(randf_range(0.03, 0.12))
		lit = not lit
	_flicker.tween_callback(_apply.bind(true))


func _play_switch() -> void:
	if switch_sound == null or not is_inside_tree() or Engine.is_editor_hint():
		return
	if _audio == null:
		_audio = KitUtil.add_internal(self, AudioStreamPlayer3D.new())
	_audio.stream = switch_sound
	_audio.volume_db = -6.0
	_audio.pitch_scale = randf_range(0.95, 1.05)
	_audio.play()
