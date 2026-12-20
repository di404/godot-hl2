@tool
@icon("res://kit/icons/step_change_level.svg")
class_name StepChangeLevel
extends SequenceStep
## 换到另一个关卡：画面和声音渐渐淡出，载入新关卡，再从黑屏里亮起来。
## 手里的东西不会带过去；生命值可以带过去，也可以在新关卡里回满。

## 要换到的关卡。
@export_file("*.tscn") var level := "":
	set(value):
		level = value
		update_configuration_warnings()
## 淡出和淡入各花几秒，填 0 就直接切换。
@export_range(0.0, 5.0, 0.1, "suffix:s") var fade_seconds := 1.0
## 勾选后，玩家带着现在的生命值进入新关卡；不勾就回满。
@export var keep_health := true


func run(_sequence: Sequence) -> void:
	if ResourceLoader.exists(level):
		await Kit.change_level(level, fade_seconds, keep_health)


func _step_warnings() -> PackedStringArray:
	if level.is_empty():
		return ["还没有选择要换到的关卡。"]
	if not ResourceLoader.exists(level):
		return ["找不到关卡 %s。" % level]
	return []
