@tool
@icon("res://kit/icons/sequence.svg")
class_name Sequence
extends Node
## 一段演出：下面的步骤从上到下依次执行，在场景树里拖动步骤就能调整顺序。
## 让按钮或触发区连到它的“播放”，或者勾选自动播放。

## 开始播放时。
signal started
## 全部步骤做完时。
signal finished
## 中途被停下时。
signal stopped

const INPUTS: Array[StringName] = [&"play", &"stop", &"reset"]

## 关卡开始时自动播放。
@export var autoplay := false
## 只播放一次，之后再触发会被忽略。
@export var play_once := true
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

var is_playing := false
## Set by StepLockPlayer, so the player is always let go at the end.
var holds_player := false

var _has_played := false
var _run := 0 # counts plays, so a stopped run knows it is over


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	Output.bind_all(self, outputs)
	if autoplay:
		play.call_deferred()


func _notification(what: int) -> void:
	if what == NOTIFICATION_CHILD_ORDER_CHANGED and Engine.is_editor_hint():
		update_configuration_warnings()


## 播放，从上到下执行所有启用的步骤。
func play() -> void:
	if is_playing or (play_once and _has_played):
		return
	is_playing = true
	_has_played = true
	_run += 1
	var run := _run
	started.emit()
	for step in get_children():
		if run != _run or not is_inside_tree():
			return
		if step is SequenceStep and step.enabled:
			if step.wait_until_done:
				await step.run(self)
			else:
				step.run(self)
	if run != _run:
		return
	_end()
	finished.emit()


## 停止，正在做的这一步做完就停。没有等待的步骤会继续做完。
func stop() -> void:
	if not is_playing:
		return
	_run += 1
	_end()
	stopped.emit()


## 重置，让只播一次的演出可以再播一遍。
func reset() -> void:
	_has_played = false


func _end() -> void:
	is_playing = false
	if holds_player:
		holds_player = false
		if Kit.player:
			Kit.player.input_locked = false


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := Output.check(self, outputs)
	if not get_children().any(func(child: Node) -> bool: return child is SequenceStep):
		warnings.append("还没有步骤：在下面添加步骤节点，比如“字幕”或“等待”。")
	return warnings
