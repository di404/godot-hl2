@tool
@icon("res://kit/icons/lamp.svg")
class_name Lamp
extends Node3D
## 灯。一个会发光的灯泡，可以用按钮、触发区或演出开关。
##
## 和直接放一个 OmniLight3D 相比，它关着的时候灯泡还在，只是暗着；打开时会先闪几下再亮稳，
## 像老旧的灯管一样，演出里“灯亮起来”会更有感觉。
## 想换成自己的灯具模型，把 MeshInstance3D 作为子节点加进来，自带的灯泡就会消失。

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
## 开关时的声音。
@export var switch_sound: AudioStream = preload("res://kit/sounds/lamp.wav")

var _light: OmniLight3D
var _bulb: MeshInstance3D
var _bulb_material: StandardMaterial3D
var _parts: Node3D
var _audio: AudioStreamPlayer3D
var _flicker: Tween


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _parts:
		_parts.queue_free()
	_parts = KitUtil.add_internal(self, Node3D.new())
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.light_energy = brightness
	_light.omni_range = light_range
	_light.shadow_enabled = shadows
	_parts.add_child(_light)
	_bulb = null
	_bulb_material = null
	if not _has_custom_mesh():
		_bulb_material = StandardMaterial3D.new()
		_bulb = MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.12
		sphere.height = 0.24
		_bulb.mesh = sphere
		_bulb.material_override = _bulb_material
		# The bulb itself should not block its own light.
		_bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parts.add_child(_bulb)
		var cap := MeshInstance3D.new()
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.05
		cap_mesh.bottom_radius = 0.08
		cap_mesh.height = 0.12
		cap.mesh = cap_mesh
		cap.position.y = 0.14
		cap.material_override = KitUtil.color_material(Color(0.2, 0.2, 0.22))
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parts.add_child(cap)
	_apply(on)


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
