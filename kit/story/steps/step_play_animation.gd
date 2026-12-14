@tool
@icon("res://kit/icons/step_play_animation.svg")
class_name StepPlayAnimation
extends SequenceStep
## 让一个 AnimationPlayer 播放动画。适合做比较复杂的动作，比如角色表演、机关运转。

## 要播放动画的 AnimationPlayer。
@export var player: AnimationPlayer
## 动画的名字。
@export var animation := ""
## 勾选 Wait Until Done 时，会等动画播完再继续。


func run(_sequence: Sequence) -> void:
	if player == null or not player.has_animation(animation):
		push_warning("%s: 找不到动画 \"%s\"。" % [name, animation])
		return
	player.play(animation)
	await player.animation_finished
