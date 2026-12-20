@tool
@icon("res://kit/icons/steam_vent.svg")
class_name SteamVent
extends Node3D
## 蒸汽喷口：从管子的破口往外喷白汽，离得太近会被烫伤。喷的方向是节点的 -Z。
##
## 可以一直喷，也可以一阵一阵地喷，还可以用连线关掉，比如“关掉阀门以后蒸汽停了”。

## 开始喷时。
signal started
## 停下时。
signal stopped

const INPUTS: Array[StringName] = [&"start", &"stop", &"toggle", &"burst"]

## 关卡开始时就在喷。
@export var running := true
## 勾选后一阵一阵地喷，不勾就一直喷。
@export var pulsing := false
## 一阵喷几秒。
@export_range(0.1, 30.0, 0.1, "suffix:s") var burst_time := 1.5
## 两阵之间停几秒。
@export_range(0.1, 30.0, 0.1, "suffix:s") var rest_time := 2.0
## 站在蒸汽里每秒扣多少血。
@export_range(0.0, 100.0, 1.0) var damage_per_second := 20.0
## 连线：开始喷或停下时让别的节点做事。
@export var outputs: Array[Output] = []

var _on := false
var _timer := 0.0
@onready var _steam: GPUParticles3D = $Steam
@onready var _danger: Area3D = $Danger
@onready var _hiss: AudioStreamPlayer3D = get_node_or_null(^"Hiss")
@onready var _hiss_volume: float = _hiss.volume_db if _hiss else 0.0
var _hiss_fade: Tween


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_set_on(running)
	_timer = burst_time


## 开始喷。
func start() -> void:
	running = true
	_timer = burst_time
	_set_on(true)


## 停下。
func stop() -> void:
	running = false
	_set_on(false)


## 喷着就停，停着就喷。
func toggle() -> void:
	if running:
		stop()
	else:
		start()


## 喷一阵就停。
func burst() -> void:
	_timer = burst_time
	_set_on(true)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if (running and pulsing) or (_on and not running):
		_timer -= delta
		if _timer <= 0.0:
			if _on:
				_set_on(false)
				_timer = rest_time
			elif running:
				_set_on(true)
				_timer = burst_time
	if _on and damage_per_second > 0.0:
		for body in _danger.get_overlapping_bodies():
			Hit.deal(body, Hit.create(damage_per_second * delta, body.global_position, -global_basis.z, false, self))


func _set_on(value: bool) -> void:
	if value == _on:
		return
	_on = value
	_steam.emitting = value
	_danger.monitoring = value
	if _hiss:
		if _hiss_fade:
			_hiss_fade.kill()
		if value:
			_hiss.volume_db = _hiss_volume
			_hiss.play(randf() * 2.0)
		else:
			# Let the hiss die away instead of cutting it off.
			_hiss_fade = create_tween()
			_hiss_fade.tween_property(_hiss, "volume_db", _hiss_volume - 30.0, 0.35)
			_hiss_fade.tween_callback(_hiss.stop)
	(started if value else stopped).emit()
