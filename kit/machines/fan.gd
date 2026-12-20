@tool
@icon("res://kit/icons/fan.svg")
class_name Fan
extends Node3D
## 大风扇：转着的时候挡住去路，碰到扇叶会受伤还会被吹开；关掉以后扇叶慢慢停下，人可以从叶片之间钻过去。
##
## 模型里叫 Blades 的部分会转，转动的轴是节点的 Z 轴。子节点 Guard 是转动时挡人的碰撞，
## 子节点 Danger 是碰到会受伤的区域。

## 扇叶完全停下时。
signal stopped
## 开始转时。
signal started

const INPUTS: Array[StringName] = [&"start", &"stop", &"toggle"]

## 关卡开始时就在转。
@export var running := true
## 全速时每秒转几圈。
@export_range(0.1, 20.0, 0.1) var turns_per_second := 3.0
## 从全速到停下要几秒。
@export_range(0.1, 20.0, 0.1, "suffix:s") var spin_down_time := 4.0
## 碰到扇叶时每次扣多少血。
@export_range(0.0, 100.0, 1.0) var damage := 15.0
## 连线：开始转或完全停下时让别的节点做事。
@export var outputs: Array[Output] = []

var _speed := 0.0 # 0 to 1
var _hurt_cooldown := 0.0
@onready var _blades: Node3D = find_child("Blades")
@onready var _guard: CollisionShape3D = $Guard/Shape
@onready var _danger: Area3D = $Danger
@onready var _hum: AudioStreamPlayer3D = get_node_or_null(^"Hum")


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_speed = 1.0 if running else 0.0
	_apply_speed()


## 开始转。
func start() -> void:
	if not running:
		running = true
		started.emit()


## 关掉，扇叶会慢慢停下。
func stop() -> void:
	running = false


## 开着就关，关着就开。
func toggle() -> void:
	if running:
		stop()
	else:
		start()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var was := _speed
	_speed = move_toward(_speed, 1.0 if running else 0.0, delta / spin_down_time)
	if _blades:
		_blades.rotate_object_local(Vector3.FORWARD, TAU * turns_per_second * _speed * delta)
	if was > 0.0 and _speed <= 0.0:
		stopped.emit()
	_apply_speed()
	_hurt_cooldown -= delta
	if _speed > 0.25 and _hurt_cooldown <= 0.0:
		for body in _danger.get_overlapping_bodies():
			var away := (body.global_position - global_position).normalized()
			Hit.deal(body, Hit.create(damage * _speed, body.global_position, away, false, self))
			if body is CharacterBody3D:
				body.velocity += global_basis.z * 8.0 * _speed * signf(global_basis.z.dot(away)) + Vector3.UP * 2.0
			elif body is RigidBody3D:
				body.apply_central_impulse(away * 6.0 * body.mass * _speed)
			_hurt_cooldown = 0.4


func _apply_speed() -> void:
	_guard.disabled = _speed < 0.15
	_danger.monitoring = _speed > 0.25
	if _hum:
		if _speed > 0.01 and not _hum.playing:
			_hum.play()
		elif _speed <= 0.01:
			_hum.stop()
		_hum.pitch_scale = lerpf(0.5, 1.0, _speed)
		_hum.volume_db = linear_to_db(maxf(_speed, 0.001))
