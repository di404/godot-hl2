@tool
@icon("res://kit/icons/checkpoint.svg")
class_name Checkpoint
extends Zone
## 存档点：玩家走进来以后，死掉或掉出地图时会从这里重新开始。
##
## 玩家回来时站在节点原点，也就是盒子底部的正中间，面朝节点的前方（-Z）。

## 玩家到达时。
signal reached

## 到达时在屏幕上方显示的文字。留空就不显示。
@export var message := "已到达存档点"
## 连线：玩家到达时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

var _used := false


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _used or not body is Player:
		return
	_used = true
	body.set_spawn(Transform3D(Basis(Vector3.UP, global_rotation.y), global_position))
	if Kit.hud and message != "":
		Kit.hud.show_notice(message)
	reached.emit()


func get_kind_name() -> String:
	return "存档点"


func get_editor_color() -> Color:
	return Color(0.2, 0.9, 0.4)


func _get_configuration_warnings() -> PackedStringArray:
	return Output.check(self, outputs)
