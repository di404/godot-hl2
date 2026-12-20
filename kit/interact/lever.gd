@tool
@icon("res://kit/icons/lever.svg")
class_name Lever
extends StaticBody3D
## 拉杆：玩家看着它按 E 就扳到另一边，再按一次扳回来。适合当电闸和机器的开关。
##
## 模型里叫 Handle 的部分会转动。扳上去是“开”，扳下来是“关”。

## 扳到“开”时。
signal switched_on
## 扳到“关”时。
signal switched_off

const INPUTS: Array[StringName] = [&"switch_on", &"switch_off", &"toggle", &"lock", &"unlock"]

## 关卡开始时拉杆就在“开”的位置。
@export var on := false
## 勾选后只能扳一次，扳过去就回不来了。
@export var one_shot := false
## 锁住的拉杆扳不动，看着它时提示“扳不动”。
@export var locked := false
## 拉杆从“关”到“开”转多少度。
@export_range(10.0, 180.0, 1.0, "suffix:°") var throw_angle := 70.0
## 连线：扳到“开”或“关”时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

@onready var _handle: Node3D = find_child("Handle")
@onready var _sound: AudioStreamPlayer3D = $Sound

var _used := false
var _rest := Basis.IDENTITY
var _tween: Tween


func _ready() -> void:
	if _handle:
		_rest = _handle.basis
		_handle.basis = _handle_basis(on)


func can_interact(_player: Player) -> bool:
	return not (one_shot and _used)


func get_interact_prompt() -> String:
	if locked:
		return "扳不动"
	return "扳下去" if on else "扳上去"


func interact(_player: Player) -> void:
	if locked:
		_sound.pitch_scale = 0.7
		_sound.play()
		return
	toggle()


## 扳到“开”。
func switch_on() -> void:
	_throw(true)


## 扳到“关”。
func switch_off() -> void:
	_throw(false)


## 扳到另一边。
func toggle() -> void:
	_throw(not on)


## 锁住，玩家扳不动。连线仍然可以扳它。
func lock() -> void:
	locked = true


## 解锁。
func unlock() -> void:
	locked = false


func _throw(value: bool) -> void:
	if value == on or (one_shot and _used):
		return
	on = value
	_used = true
	_sound.pitch_scale = 1.0
	_sound.play()
	if _handle:
		if _tween:
			_tween.kill()
		_tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_handle, "basis", _handle_basis(on), 0.25)
	(switched_on if on else switched_off).emit()


func _handle_basis(is_on: bool) -> Basis:
	# The handle turns about its own X axis, half the throw each side of its rest pose.
	var angle := deg_to_rad(throw_angle * (0.5 if is_on else -0.5))
	return _rest * Basis(Vector3.RIGHT, -angle)


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if outputs.is_empty():
		problems.append("还没有连线：比如把“扳到开”连到一台机器的“启动”上。")
	return problems
