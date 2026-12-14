@tool
@icon("res://kit/icons/step_change_level.svg")
class_name StepChangeLevel
extends SequenceStep
## 换到下一个关卡：画面和声音渐渐淡出，载入新关卡，再从黑屏里亮起来。
## 通常放在关卡尽头：一个 Trigger 启动一段演出，演出的最后一步就是这个。
## 生命值和手里的东西不会带到下一关，新关卡里的玩家从满血开始。

## 要换到的关卡文件（.tscn）。点右边的文件夹图标选一个。
@export_file("*.tscn") var level := ""
## 变黑和亮起各要花几秒。填 0 就直接切换。
@export_range(0.0, 5.0, 0.1, "suffix:s") var fade_seconds := 1.0


func run(sequence: Sequence) -> void:
	if level.is_empty() or not ResourceLoader.exists(level):
		push_warning("StepChangeLevel: can't find the level '%s'." % level)
		return
	# The player stands still while the screen goes dark.
	var player := sequence.get_player()
	if player and "input_locked" in player:
		player.input_locked = true
	var hud := sequence.get_hud()
	if hud and fade_seconds > 0.0:
		hud.fade_sound(true, fade_seconds)
		await hud.fade(true, fade_seconds)
		PlayerHUD.fade_in_next_level(fade_seconds)
	# In case the next level has no player to fade the sound back in.
	get_tree().create_timer(fade_seconds * 2.0 + 1.0).timeout.connect(PlayerHUD.restore_sound)
	get_tree().change_scene_to_file.call_deferred(level)


func _step_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if level.is_empty():
		w.append("Level 是空的：请选一个要换到的关卡文件（.tscn）。")
	elif not ResourceLoader.exists(level):
		w.append("找不到关卡文件 %s，它可能被移动或删掉了。" % level)
	return w
