@tool
@icon("res://kit/icons/conveyor.svg")
class_name Conveyor
extends StaticBody3D
## 传送带：上面的箱子、桶和玩家会被带着往前走。前进方向是节点的 -Z（蓝色箭头的反方向）。
##
## 模型里叫 Belt 的部分是皮带，它的花纹会跟着滚动。

## 开动时。
signal started
## 停下时。
signal stopped

const INPUTS: Array[StringName] = [&"start", &"stop", &"toggle", &"reverse"]
const BELT_MATERIAL := preload("res://kit/machines/belt.tres")

## 关卡开始时就在转。
@export var running := true
## 皮带每秒走多少米。
@export_range(0.1, 10.0, 0.1, "suffix:m/s") var speed := 1.5
## 连线：开动或停下时让别的节点做事。
@export var outputs: Array[Output] = []

var _direction := 1.0
var _belt: MeshInstance3D
@onready var _hum: AudioStreamPlayer3D = get_node_or_null(^"Hum")


func _ready() -> void:
	_belt = find_child("Belt") as MeshInstance3D
	if _belt:
		_belt.material_override = BELT_MATERIAL
	_apply()


## 开动。
func start() -> void:
	if not running:
		running = true
		_apply()
		started.emit()


## 停下。
func stop() -> void:
	if running:
		running = false
		_apply()
		stopped.emit()


## 开着就停，停着就开。
func toggle() -> void:
	if running:
		stop()
	else:
		start()


## 换个方向转。
func reverse() -> void:
	_direction = -_direction
	_apply()


func _apply() -> void:
	var velocity := speed * _direction if running else 0.0
	if not Engine.is_editor_hint():
		constant_linear_velocity = -global_basis.z * velocity
	if _belt:
		_belt.set_instance_shader_parameter(&"belt_speed", velocity)
	if _hum and not Engine.is_editor_hint():
		if running and not _hum.playing:
			_hum.play()
		elif not running:
			_hum.stop()
