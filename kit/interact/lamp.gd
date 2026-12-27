@tool
@icon("res://kit/icons/lamp.svg")
class_name Lamp
extends Node3D
## 灯。关着时灯泡还在，只是暗着；打开时会先闪几下再亮稳，像老旧的灯管。
##
## 想换灯具，把 Model 换成别的模型就行，模型里叫 Bulb 的部分会跟着灯一起发光。

## 亮起时。
signal turned_on
## 熄灭时。
signal turned_off

const INPUTS: Array[StringName] = [&"turn_on", &"turn_off", &"toggle", &"blink"]
# Light bounced off the floor and walls, as a share of the lamp's brightness.
# It keeps the ceiling above a shade from going pitch black.
const BOUNCE_SHARE := 0.2

## 灯现在是不是亮着。
@export var on := true:
	set(value):
		on = value
		if is_node_ready():
			_show(on)
## 灯光和灯泡的颜色。
@export var color := Color(1.0, 0.86, 0.65):
	set(value):
		color = value
		if is_node_ready():
			_light.light_color = color
			if _bounce:
				_bounce.light_color = color
			_show(_light.visible)
## 灯光有多亮。
@export_range(0.0, 16.0, 0.05, "or_greater") var brightness := 2.0:
	set(value):
		brightness = value
		if is_node_ready():
			_light.light_energy = brightness
			if _bounce:
				_bounce.light_energy = brightness * BOUNCE_SHARE
## 灯光能照多远，单位是米。
@export_range(0.5, 40.0, 0.1, "or_greater", "suffix:m") var reach := 9.0:
	set(value):
		reach = value
		if is_node_ready():
			_light.set(&"omni_range" if _light is OmniLight3D else &"spot_range", reach)
			if _bounce:
				_bounce.omni_range = reach
## 灯光会不会投下影子。影子很好看，但每盏投影的灯都要多画好几遍场景，
## 同一处挤着好几盏灯时，只给最显眼的一两盏留着就够了。
@export var casts_shadows := true:
	set(value):
		casts_shadows = value
		if is_node_ready():
			_light.shadow_enabled = casts_shadows
## 勾选后，打开时先闪几下再亮稳。
@export var flicker_on := true
## 连线：灯打开或关上时，让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

@onready var _light: Light3D = find_child("Light") as Light3D
@onready var _bounce: OmniLight3D = _light.get_node_or_null(^"Bounce") as OmniLight3D
@onready var _sound: AudioStreamPlayer3D = get_node_or_null(^"SwitchSound")

var _bulb_material: StandardMaterial3D
var _flicker: Tween


func _ready() -> void:
	var model := find_child("Model")
	var bulb := model.find_child("Bulb") as MeshInstance3D if model else null
	if bulb:
		# Each lamp glows on its own, so its bulb gets a material of its own.
		var source := bulb.get_active_material(0) as StandardMaterial3D
		_bulb_material = source.duplicate() if source else StandardMaterial3D.new()
		bulb.material_override = _bulb_material
		# The light sits inside the bulb; the bulb must not block it.
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	color = color
	brightness = brightness
	reach = reach
	casts_shadows = casts_shadows
	_show(on)


## 开灯。
func turn_on() -> void:
	if on:
		return
	on = true
	_play_switch()
	if flicker_on:
		_blink(randi_range(3, 5), 0.03, 0.12)
	turned_on.emit()


## 关灯。
func turn_off() -> void:
	if not on:
		return
	if _flicker:
		_flicker.kill()
	on = false
	_play_switch()
	turned_off.emit()


## 切换开关：亮着就关，关着就开。
func toggle() -> void:
	if on:
		turn_off()
	else:
		turn_on()


## 闪一下，像电线被碰到了。
func blink() -> void:
	if on and not (_flicker and _flicker.is_running()):
		_blink(4, 0.04, 0.08)


func _blink(times: int, shortest: float, longest: float) -> void:
	if _flicker:
		_flicker.kill()
	_flicker = create_tween()
	var lit := false
	for i in times:
		_flicker.tween_callback(_show.bind(lit))
		_flicker.tween_interval(randf_range(shortest, longest))
		lit = not lit
	_flicker.tween_callback(_show.bind(true))


# Shows the lamp lit or dark, with no sound.
func _show(lit: bool) -> void:
	_light.visible = lit
	if _bulb_material:
		_bulb_material.albedo_color = color.lerp(Color.WHITE, 0.5) if lit else Color(0.35, 0.35, 0.33)
		_bulb_material.emission_enabled = lit
		_bulb_material.emission = color
		_bulb_material.emission_energy_multiplier = 4.0


func _play_switch() -> void:
	if _sound and not Engine.is_editor_hint():
		_sound.pitch_scale = randf_range(0.95, 1.05)
		_sound.play()


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if find_child("Light") == null:
		problems.append("需要一个叫 Light 的灯光子节点。")
	return problems
