@tool
@icon("res://kit/icons/physics_prop.svg")
class_name HealthPickup
extends Node
## 让父节点变成回血包：玩家碰到它就回血，然后它消失。玩家满血时碰到不会有反应。

## 被吃掉时。
signal used

## 回多少血。
@export_range(1.0, 200.0, 1.0) var amount := 25.0
## 回血时的声音。
@export var sound: AudioStream = preload("res://kit/sounds/heal.wav")

var _used := false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var parent := get_parent()
	if parent.has_signal(&"touched"):
		parent.touched.connect(_on_touched)


func _on_touched(player: Player) -> void:
	if _used or not player.health.heal(amount):
		return
	_used = true
	Kit.play_sound(sound, get_parent().global_position, 0.0, 0.0)
	used.emit()
	get_parent().queue_free()


func _get_configuration_warnings() -> PackedStringArray:
	if not get_parent() is PhysicsProp:
		return ["要放在一个物理道具（PhysicsProp）下面，玩家碰到它时才会回血。"]
	return []
