@tool
@icon("res://kit/icons/event_listener.svg")
class_name EventListener
extends Node
## 监听任意节点的事件，把它连到别的节点上。
##
## 模板里的节点自己就有连线（Outputs）。想用别的节点的事件，比如动画播完、
## 声音播完、计时器到时，就用它：在 Source 里选那个节点，再在连线里选它的事件。

## 要监听的节点。
@export var source: Node:
	set(value):
		source = value
		update_configuration_warnings()
## 连线：Source 发生某件事时让别的节点做事。路径从这个监听节点算起。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()


func _ready() -> void:
	if Engine.is_editor_hint() or source == null:
		return
	for output in outputs:
		if output and source.has_signal(output.event):
			source.connect(output.event, func(...args: Array) -> void: output.send(self, args),
					CONNECT_ONE_SHOT if output.once else 0)


## The node whose events this listener's wires pick from.
func get_event_source() -> Node:
	return source


func _get_configuration_warnings() -> PackedStringArray:
	if source == null:
		return ["还没有选择要监听的节点（Source）。"]
	var problems := Link.check(self, outputs)
	for i in outputs.size():
		if outputs[i] and not source.has_signal(outputs[i].event):
			problems.append("第 %d 条连线：%s 没有“%s”这个事件。" % [i + 1, source.name, outputs[i].event])
	return problems
