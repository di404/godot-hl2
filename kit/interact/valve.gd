@tool
@icon("res://kit/icons/valve.svg")
class_name Valve
extends StaticBody3D
## 阀门：玩家看着它按住 E 转动，松手就停。阀门的正面朝向节点的前方（-Z）。
##
## 它一边转一边发出“转动进度”，把这个事件连到门的“设置开启程度”上，
## 就能做出边转阀门、铁闸边慢慢升起的效果。转满时还会发出“转满”。

## 转动进度变化时，带着 0（没转）到 1（转满）之间的值。
signal progress_changed(amount: float)
## 转满时。
signal turned
## 松手后转回到起点时。
signal returned

const INPUTS: Array[StringName] = [&"lock", &"unlock", &"reset"]

## 看着阀门时屏幕上的提示。
@export var prompt := "按住转动"
## 要转几圈才算转满。
@export_range(0.25, 10.0, 0.25) var turns := 1.5
## 转一圈要几秒。数字越大越费劲。
@export_range(0.2, 10.0, 0.1, "suffix:s") var seconds_per_turn := 1.2
## 勾选后，玩家松手阀门就慢慢转回去（转满了也一样）。
@export var springs_back := false
## 松手后从转满转回起点要几秒。
@export_range(0.5, 30.0, 0.5, "suffix:s") var spring_back_seconds := 4.0
## 锁住的阀门转不动。
@export var locked := false
## 转轮的颜色。
@export var color := Color(0.7, 0.18, 0.12):
	set(value):
		color = value
		if is_node_ready():
			Paint.apply($Model, color)
## 连线：转动、转满或转回去时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

## How far it has been turned, from 0 to 1.
var progress := 0.0

@onready var _wheel: Node3D = $Model.find_child("Wheel")
@onready var _turn_sound: AudioStreamPlayer3D = $TurnSound
@onready var _done_sound: AudioStreamPlayer3D = $DoneSound

var _turner: Player
var _done := false


func _ready() -> void:
	Paint.apply($Model, color)
	set_physics_process(false)
	Output.bind_all(self, outputs)


func can_interact(_player: Player) -> bool:
	return not locked and not _done


func get_interact_prompt() -> String:
	return prompt


func interact(player: Player) -> void:
	if can_interact(player):
		_turner = player
		set_physics_process(true)


## 锁住，玩家转不动。
func lock() -> void:
	locked = true
	_turner = null


## 解锁。
func unlock() -> void:
	locked = false


## 复位，立刻转回起点。
func reset() -> void:
	_done = false
	_set_progress(0.0)


func _physics_process(delta: float) -> void:
	var before := progress
	if _turner and _turner.hands.using == self:
		_set_progress(minf(progress + delta / maxf(turns * seconds_per_turn, 0.05), 1.0))
	else:
		_turner = null
		if springs_back and not locked:
			_set_progress(maxf(progress - delta / spring_back_seconds, 0.0))
	if progress != before:
		if not _turn_sound.playing:
			_turn_sound.pitch_scale = 1.0 if progress > before else 0.85
			_turn_sound.play(randf())
		if progress >= 1.0:
			_finish()
		elif progress <= 0.0:
			returned.emit()
	else:
		_turn_sound.stop()
		if _turner == null:
			set_physics_process(false) # at rest until the player turns it again


func _set_progress(value: float) -> void:
	if value == progress:
		return
	progress = value
	if _wheel:
		_wheel.rotation.z = -progress * turns * TAU
	progress_changed.emit(progress)


func _finish() -> void:
	_turn_sound.stop()
	_done_sound.play()
	if not springs_back:
		_done = true # stays turned for good
		_turner = null
	turned.emit()


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if outputs.is_empty():
		problems.append("还没有连线：比如把“转动进度”连到一扇门的“设置开启程度”上。")
	return problems
