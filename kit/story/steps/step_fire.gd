@tool
@icon("res://kit/icons/step_fire.svg")
class_name StepFire
extends SequenceStep
## 让别的节点做事，和按钮、触发区的连线一样：打开一扇门、点亮一盏灯、引爆一个桶、开始另一段演出。
## 这一步做完马上进入下一步。

## 要做的事。每条连线选一个目标节点和它要做的事，需要的话填一个参数。
@export var links: Array[Link] = []:
	set(value):
		links = value
		update_configuration_warnings()


func run(_sequence: Sequence) -> void:
	Link.send_all(self, links)


func _step_warnings() -> PackedStringArray:
	if links.is_empty():
		return ["还没有连线：添加一条，选好目标节点和要做的事。"]
	return Link.check(self, links)
