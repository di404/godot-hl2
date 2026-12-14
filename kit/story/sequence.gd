@tool
@icon("res://kit/icons/sequence.svg")
class_name Sequence
extends Node
## 演出序列：把一段剧情演出拆成一个个“步骤”，从上到下依次执行。
##
## 用法：在 Sequence 下面添加步骤节点（名字都以 Step 开头，比如 StepSubtitle、StepWait），
## 在场景树里拖动它们就能调整顺序。然后让按钮或触发区把 Sequence 放进 Targets，
## 或者勾选 Autoplay 让它在关卡开始时自动播放。
## 每个步骤都有 Wait Until Done 选项：取消勾选时，这一步开始后会马上进入下一步，
## 这样就能让几件事同时发生，比如一边播字幕一边让门打开。

signal started
signal finished

## 关卡一开始就自动播放。
@export var autoplay := false
## 勾选后只能播放一次，再次触发会被忽略。
@export var play_once := true

var is_playing := false
var _has_played := false
var _stop_requested := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_CHILD_ORDER_CHANGED and Engine.is_editor_hint():
		update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	for child in get_children():
		if child is SequenceStep:
			return []
	return ["还没有步骤：在这个节点下面添加步骤节点（名字以 Step 开头），比如 StepSubtitle。"]


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if autoplay:
		play.call_deferred()


## Set by StepLockPlayer while this sequence holds the player still.
var locked_player := false


## Plays every enabled step from top to bottom.
func play() -> void:
	if is_playing or (play_once and _has_played):
		return
	is_playing = true
	_has_played = true
	_stop_requested = false
	started.emit()
	for step in get_children():
		if _stop_requested or not is_inside_tree():
			break
		if not step is SequenceStep or not step.enabled:
			continue
		if step.wait_until_done:
			await step.run(self)
		else:
			step.run(self)
	# A scene that locked the player always lets go of them at the end,
	# even if nobody added a step to unlock them.
	if locked_player:
		locked_player = false
		var player := get_player()
		if player:
			player.input_locked = false
	is_playing = false
	finished.emit()


## Stops after the current step finishes.
func stop() -> void:
	_stop_requested = true


## Lets a sequence marked "play once" play again.
func reset() -> void:
	_has_played = false


# These let buttons and triggers start the sequence.
func activate() -> void:
	play()


func deactivate() -> void:
	stop()


func toggle() -> void:
	if is_playing:
		stop()
	else:
		play()


## The player in the level, for steps that need it.
func get_player() -> Node:
	return KitUtil.find_player(get_tree())


## The player's HUD, for subtitles and fades.
func get_hud() -> Node:
	return get_tree().get_first_node_in_group("hud")
