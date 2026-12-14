@tool
@icon("res://kit/icons/step_wait.svg")
class_name StepWait
extends SequenceStep
## 等待几秒，再进入下一步。

## 等待的时间（秒）。
@export var seconds := 1.0


func run(_sequence: Sequence) -> void:
	await _wait(seconds)
