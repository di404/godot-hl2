@tool
@icon("res://kit/icons/crane.svg")
class_name Crane
extends Node3D
## 龙门吊：吊钩先把货物吊起来，小车沿横梁开到另一头，再把货物放下。
##
## 横梁下的 Trolley 和它下面的 Hook 都是移动平台，在它们上面改行程和速度。
## 要吊的东西放到 Hook 下面，就会跟着一起走。

## 货物运到横梁另一头并放下时。
signal delivered
## 货物运回起点并放下时。
signal returned

const INPUTS: Array[StringName] = [&"deliver", &"bring_back"]

## 连线：货物运到或运回时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

@onready var _trolley: Mover = $Trolley
@onready var _hook: Mover = $Trolley/Hook

var _busy := false


## 吊起货物，开到横梁另一头，再放下。
func deliver() -> void:
	_run(1.0)


## 把货物运回起点。
func bring_back() -> void:
	_run(0.0)


## True while the crane is working through a move.
func is_busy() -> bool:
	return _busy


func _run(to: float) -> void:
	if _busy or is_equal_approx(_trolley.progress, to):
		return
	_busy = true
	await _move(_hook, 1.0)
	await _move(_trolley, to)
	await _move(_hook, 0.0)
	_busy = false
	if to > 0.5:
		delivered.emit()
	else:
		returned.emit()


func _move(mover: Mover, to: float) -> void:
	if is_equal_approx(mover.progress, to):
		return
	mover.set_progress(to)
	if to > 0.5:
		await mover.arrived_at_end
	else:
		await mover.arrived_at_start


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if not has_node("Trolley") or not has_node("Trolley/Hook"):
		problems.append("缺少子节点 Trolley 或 Trolley/Hook。")
	return problems
