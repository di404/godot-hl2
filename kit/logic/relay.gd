@tool
@icon("res://kit/icons/relay.svg")
class_name Relay
extends Node
## 中转站：收到“触发”时，把它转给自己的所有连线。
##
## 适合把一件事分给很多节点去做，或者让好几个按钮共用同一组连线。

## 被触发时。
signal triggered

const INPUTS: Array[StringName] = [&"trigger", &"enable", &"disable"]

## 取消勾选后，它收到“触发”也不会转发，直到被“启用”。
@export var enabled := true
## 连线：被触发时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()


func _ready() -> void:
	Output.bind_all(self, outputs)


## 触发，把信号转给它的所有连线。
func trigger() -> void:
	if enabled:
		triggered.emit()


## 启用。
func enable() -> void:
	enabled = true


## 停用，触发时什么也不做。
func disable() -> void:
	enabled = false


func _get_configuration_warnings() -> PackedStringArray:
	return Output.check(self, outputs)
