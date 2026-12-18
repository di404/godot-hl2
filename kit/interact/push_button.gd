@tool
@icon("res://kit/icons/push_button.svg")
class_name PushButton
extends StaticBody3D
## 按钮：玩家看着它按 E 就会按下。按钮的正面朝向节点的前方（-Z）。

## 被按下时。
signal pressed

const INPUTS: Array[StringName] = [&"press", &"lock", &"unlock"]

## 看着按钮时屏幕上的提示。
@export var prompt := "按下"
## 两次按下之间至少隔几秒。
@export_range(0.0, 10.0, 0.05, "suffix:s") var cooldown := 0.5
## 勾选后只能按一次。
@export var one_shot := false
## 锁住的按钮按不动，也不显示提示。
@export var locked := false
## 按钮帽的颜色。
@export var color := Color(0.85, 0.18, 0.12):
	set(value):
		color = value
		if is_node_ready():
			Paint.apply($Model, color)
## 连线：按下时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

@onready var _cap: Node3D = $Model.find_child("Cap")
@onready var _sound: AudioStreamPlayer3D = $PressSound

var _used := false
var _ready_at := 0


func _ready() -> void:
	Paint.apply($Model, color)
	Output.bind_all(self, outputs)


func can_interact(_player: Player) -> bool:
	return not locked and not (one_shot and _used) and Time.get_ticks_msec() >= _ready_at


func get_interact_prompt() -> String:
	return prompt


func interact(_player: Player) -> void:
	press()


## 按下，和玩家按的效果一样。
func press() -> void:
	if not can_interact(null):
		return
	_used = true
	_ready_at = Time.get_ticks_msec() + int(cooldown * 1000.0)
	_sound.play()
	if _cap:
		var rest := _cap.position.z
		var tween := create_tween()
		tween.tween_property(_cap, "position:z", rest + 0.025, 0.06) # pushed into the wall
		tween.tween_interval(0.12)
		tween.tween_property(_cap, "position:z", rest, 0.15)
	pressed.emit()


## 锁住，玩家按不动。
func lock() -> void:
	locked = true


## 解锁。
func unlock() -> void:
	locked = false


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if outputs.is_empty():
		problems.append("还没有连线：在 Outputs 里添加一条，选好按下时要让哪个节点做什么。")
	return problems
