@tool
@icon("res://kit/icons/logic_timer.svg")
class_name LogicTimer
extends Node
## 计时器：开始后过一段时间触发，也可以每隔一段时间触发一次。

## 时间到时。
signal timeout

const INPUTS: Array[StringName] = [&"start", &"stop"]

## 多少秒后触发。
@export_range(0.05, 600.0, 0.05, "or_greater", "suffix:s") var wait_time := 1.0
## 勾选后会一直重复触发，直到被停止。
@export var repeat := false
## 勾选后关卡开始时就自己开始计时。
@export var autostart := false
## 连线：时间到时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

var _left := -1.0


func _ready() -> void:
	set_process(false)
	if Engine.is_editor_hint():
		return
	Output.bind_all(self, outputs)
	if autostart:
		start()


func _process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	timeout.emit()
	if repeat:
		_left += wait_time
	else:
		stop()


## 开始计时，已经在计时就从头再来。
func start() -> void:
	_left = wait_time
	set_process(true)


## 停止计时。
func stop() -> void:
	_left = -1.0
	set_process(false)


func is_running() -> bool:
	return _left > 0.0


func _get_configuration_warnings() -> PackedStringArray:
	return Output.check(self, outputs)
