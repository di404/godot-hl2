@tool
@icon("res://kit/icons/step_look_at.svg")
class_name StepLookAt
extends SequenceStep
## 让玩家的视角平滑地转向某个物体，用来引导玩家看重要的东西。

## 要看向的物体。
@export var target: Node3D:
	set(value):
		target = value
		update_configuration_warnings()
## 转过去要花几秒。
@export var duration := 0.8


func run(sequence: Sequence) -> void:
	var player := sequence.get_player()
	if player and target:
		await player.look_toward(target.global_position, duration)


func _step_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if target == null:
		w.append("请设置 Target：玩家要看向哪里。")
	return w
