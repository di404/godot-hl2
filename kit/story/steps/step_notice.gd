@tool
@icon("res://kit/icons/step_notice.svg")
class_name StepNotice
extends SequenceStep
## 在屏幕上方显示一句提示，比如“门锁住了”或“找到出口”。它不会挡住演出，显示后马上进入下一步。

## 提示内容。
@export var text := ""
## 提示显示几秒。
@export var duration := 2.5


func run(sequence: Sequence) -> void:
	var hud := sequence.get_hud()
	if hud and hud.has_method("show_notice"):
		hud.show_notice(text, duration)
