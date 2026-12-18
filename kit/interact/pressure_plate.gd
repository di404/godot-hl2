@tool
@icon("res://kit/icons/pressure_plate.svg")
class_name PressurePlate
extends StaticBody3D
## 压力板：上面的东西够重时被压下，拿走以后弹起来。玩家站上去也算。
##
## 子节点 Sensor 是称重的范围，它比踏板高一些，所以叠起来的箱子也算数。

## 被压下时。
signal pressed
## 弹起时。
signal released

## 至少要多重（千克）才能压下去。
@export_range(1.0, 500.0, 1.0, "suffix:kg") var required_mass := 20.0
## 玩家站上去算不算。玩家按 70 千克算。
@export var count_player := true
## 勾选后压下一次就一直保持压下。
@export var stay_pressed := false
## 踏板防滑面的颜色。
@export var color := Color(0.85, 0.65, 0.15):
	set(value):
		color = value
		if is_node_ready():
			Paint.apply($Model, color)
## 连线：压下或弹起时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

const PLAYER_MASS := 70.0
const PAD_UP := 0.06
const PAD_DOWN := 0.02

var is_pressed := false

@onready var _pad: Node3D = $Model.find_child("Pad")
@onready var _sensor: Area3D = $Sensor
@onready var _sound: AudioStreamPlayer3D = $ClickSound

var _tween: Tween


func _ready() -> void:
	Paint.apply($Model, color)
	set_physics_process(false)
	if Engine.is_editor_hint():
		return
	_sensor.body_entered.connect(_wake.unbind(1))
	Output.bind_all(self, outputs)


## The weight resting on the plate right now, in kilograms.
## Something the player is carrying does not count.
func get_weight() -> float:
	var total := 0.0
	var held: Node = Kit.player.hands.held if Kit.player else null
	for body in _sensor.get_overlapping_bodies():
		if body is RigidBody3D:
			if body != held:
				total += body.mass
		elif body is Player and count_player:
			total += PLAYER_MASS
	return total


# Weighs only while something is on it, so an empty plate costs nothing.
func _physics_process(_delta: float) -> void:
	var heavy := get_weight() >= required_mass
	if heavy and not is_pressed:
		_set_pressed(true)
	elif not heavy and is_pressed and not stay_pressed:
		_set_pressed(false)
	if not _sensor.has_overlapping_bodies():
		set_physics_process(false)


func _wake() -> void:
	set_physics_process(true)


func _set_pressed(on: bool) -> void:
	is_pressed = on
	_sound.pitch_scale = 1.0 if on else 1.25
	_sound.play()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_pad, "position:y", PAD_DOWN if on else PAD_UP, 0.15)
	(pressed if on else released).emit()


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if outputs.is_empty():
		problems.append("还没有连线：比如把“被压下”连到一扇门的“打开”上，再把“弹起”连到“关上”。")
	return problems
