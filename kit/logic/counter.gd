@tool
@icon("res://kit/icons/counter.svg")
class_name Counter
extends Node
## 计数器：数到目标值时触发。比如“三个按钮都按下后开门”。

## 数到目标值时。
signal reached
## 数值变化时，带着新的数值。
signal changed(value: int)

const INPUTS: Array[StringName] = [&"add", &"subtract", &"set_value", &"reset"]

## 数到多少时触发。
@export var target := 3
## 开始时的数值。
@export var start_value := 0
## 勾选后数到目标值以后会自动从头开始数。
@export var repeat := false
## 连线：数到目标值或数值变化时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

var value := 0


func _ready() -> void:
	value = start_value
	Output.bind_all(self, outputs)


## 加上一个数，不填就是加一。
func add(amount := 1) -> void:
	set_value(value + amount)


## 减去一个数，不填就是减一。
func subtract(amount := 1) -> void:
	set_value(value - amount)


## 归零。
func reset() -> void:
	value = start_value


## 直接设成某个数。
func set_value(new_value: int) -> void:
	if new_value == value:
		return
	var was_below := value < target
	value = new_value
	changed.emit(value)
	if was_below and value >= target:
		reached.emit()
		if repeat:
			value = start_value


func _get_configuration_warnings() -> PackedStringArray:
	return Output.check(self, outputs)
