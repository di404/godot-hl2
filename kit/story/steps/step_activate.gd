@tool
@icon("res://kit/icons/step_activate.svg")
class_name StepActivate
extends SequenceStep
## 让一些节点打开、关闭或切换，就像按下按钮一样。
## 比如打开一扇门、点亮一盏灯、开始另一段演出。

## 要通知的节点。
@export var targets: Array[Node] = []:
	set(value):
		targets = value
		update_configuration_warnings()
## 要做的动作。Activate 是打开，Deactivate 是关闭，Toggle 是切换。
@export var action: KitUtil.Action = KitUtil.Action.ACTIVATE


func run(_sequence: Sequence) -> void:
	KitUtil.send(targets, action)


func _step_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if targets.is_empty():
		w.append("Targets 是空的：在这里添加要打开、关闭或切换的东西。")
	return w
