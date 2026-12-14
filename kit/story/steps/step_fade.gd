@tool
@icon("res://kit/icons/step_fade.svg")
class_name StepFade
extends SequenceStep
## 让屏幕渐渐变黑，或者从黑屏渐渐恢复。

## 勾选是变黑，取消勾选是恢复。
@export var to_black := true
## 渐变要花几秒。填 0 就立刻变黑或恢复，比如关卡一开始先黑屏。
@export_range(0.0, 10.0, 0.1, "suffix:s") var duration := 1.0


func run(sequence: Sequence) -> void:
	var hud := sequence.get_hud()
	if hud:
		await hud.fade(to_black, duration)
