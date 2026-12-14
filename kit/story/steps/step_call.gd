@tool
@icon("res://kit/icons/step_call.svg")
class_name StepCall
extends SequenceStep
## 调用某个节点上的一个方法。给会写代码的人用，可以让演出做任何事情。

## 要调用方法的节点。
@export var node: Node
## 方法名，比如 "explode"。
@export var method := ""
## 传给方法的参数（可以不填）。
@export var arguments: Array = []


func run(_sequence: Sequence) -> void:
	if node == null or not node.has_method(method):
		push_warning("%s: 找不到方法 \"%s\"。" % [name, method])
		return
	await node.callv(method, arguments)
