@tool
@abstract
class_name SequenceStep
extends Node
## 演出里的一个步骤。它要放在 Sequence 节点下面才会执行。

## 取消勾选后，这一步会被跳过。
@export var enabled := true
## 勾选时，等这一步做完再进入下一步。取消勾选时，这一步开始后马上进入下一步。
@export var wait_until_done := true


## Override this in a step. Use await inside it for things that take time.
func run(_sequence: Sequence) -> void:
	pass


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if not get_parent() is Sequence:
		warnings.append("这个步骤要放在 Sequence 节点下面才会执行。")
	warnings.append_array(_step_warnings())
	return warnings


## Override this in a step to point out settings that are missing.
func _step_warnings() -> PackedStringArray:
	return []


func _wait(seconds: float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds, false).timeout
