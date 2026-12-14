@tool
@icon("res://kit/icons/step_shake.svg")
class_name StepShake
extends SequenceStep
## 让玩家的镜头震动一阵，比如远处传来爆炸、地面在晃、有大东西从头顶经过。
## 配上一个 StepPlaySound 播放轰隆声，效果会好很多。取消勾选 Wait Until Done，就能边震边进行后面的步骤。

## 震动有多强，0 到 1。0.3 像远处的轰隆声，1 像就在身边爆炸。
@export_range(0.05, 1.0, 0.05) var strength := 0.4
## 震动持续几秒。时间到了以后会在一秒内慢慢停下来。
@export_range(0.0, 30.0, 0.1, "suffix:s") var duration := 1.0


func run(sequence: Sequence) -> void:
	var player := sequence.get_player()
	if player == null or not player.has_method("shake_at_least"):
		return
	var time_left := duration
	while time_left > 0.0 and is_inside_tree():
		player.shake_at_least(strength)
		await get_tree().physics_frame
		time_left -= get_physics_process_delta_time()
	player.shake_at_least(strength)
