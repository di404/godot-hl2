@tool
@icon("res://kit/icons/step_call.svg")
class_name StepCall
extends SequenceStep
## 调用某个节点上的一个方法。给会写代码的人用，可以让演出做任何事情。

## 要调用方法的节点。
@export var node: Node:
	set(value):
		node = value
		update_configuration_warnings()
## 方法名，比如 "explode"。
@export var method := "":
	set(value):
		method = value
		update_configuration_warnings()
## 传给方法的参数（可以不填）。
@export var arguments: Array = []


func run(_sequence: Sequence) -> void:
	if node == null or not node.has_method(method):
		push_warning("%s: 找不到方法 \"%s\"。" % [name, method])
		return
	await node.callv(method, arguments)


func _step_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if node == null or method == "":
		w.append("请设置 Node 和 Method：要调用哪个节点上的哪个方法。")
	return w
