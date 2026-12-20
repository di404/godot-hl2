@tool
@icon("res://kit/icons/crusher.svg")
class_name Crusher
extends Node3D
## 压机：压头一下一下往下砸，砸到人会重伤，轻的东西会被压碎。
##
## 压头是子节点 Head（一个 AnimatableBody3D）。够重的东西（铁箱、装满的桶）放在下面会把压头卡住，
## 这时压机会触发“被卡住时”，压头停在半空，人就能从下面钻过去。

## 压头砸到底时。
signal slammed
## 压头被下面的东西卡住时。
signal jammed
## 卡住压头的东西被拿走、压机又能砸到底时。
signal freed

const INPUTS: Array[StringName] = [&"start", &"stop", &"toggle", &"slam_once"]

## 关卡开始时就在砸。
@export var running := true
## 压头往下走多远。
@export_range(0.2, 10.0, 0.05, "suffix:m") var stroke := 1.6
## 砸下去要几秒。
@export_range(0.05, 5.0, 0.05, "suffix:s") var slam_time := 0.35
## 抬起来要几秒。
@export_range(0.1, 10.0, 0.05, "suffix:s") var lift_time := 1.4
## 抬到顶以后停几秒再砸。
@export_range(0.0, 10.0, 0.05, "suffix:s") var pause_time := 1.2
## 砸到人时扣多少血。
@export_range(0.0, 200.0, 1.0) var damage := 60.0
## 多重的东西能卡住压头，单位是千克。
@export_range(1.0, 1000.0, 1.0, "suffix:kg") var jam_mass := 30.0
## 砸到底的声音。
@export var slam_sound: AudioStream
## 连线：砸到底、被卡住或重新砸到底时让别的节点做事。
@export var outputs: Array[Output] = []

enum Phase { WAIT, DOWN, UP }

var is_jammed := false
var _phase := Phase.WAIT
var _timer := 0.0
var _offset := 0.0 # 0 at the top, stroke at the bottom
var _once := false
var _hit_this_stroke: Array[Node] = []
var _top: Transform3D
@onready var _head: AnimatableBody3D = $Head


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_head.sync_to_physics = false
	# The frame the head slides in is not something to get stuck on.
	if get_parent() is PhysicsBody3D:
		_head.add_collision_exception_with(get_parent())
	_top = _head.transform
	_timer = pause_time


## 开始一下一下地砸。
func start() -> void:
	running = true


## 砸完这一下就停在顶上。
func stop() -> void:
	running = false


## 开着就停，停着就开。
func toggle() -> void:
	running = not running


## 只砸一下。
func slam_once() -> void:
	if _phase == Phase.WAIT:
		_once = true
		_timer = 0.0


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	match _phase:
		Phase.WAIT:
			if running or _once:
				_timer -= delta
				if _timer <= 0.0:
					_once = false
					_phase = Phase.DOWN
					_hit_this_stroke.clear()
		Phase.DOWN:
			_move_down(stroke / slam_time * delta)
		Phase.UP:
			_offset = move_toward(_offset, 0.0, stroke / lift_time * delta)
			_place()
			if _offset <= 0.0:
				_phase = Phase.WAIT
				_timer = pause_time


func _move_down(step: float) -> void:
	var motion := -_head.global_basis.y * minf(step, stroke - _offset)
	var collision := KinematicCollision3D.new()
	if _head.test_move(_head.global_transform, motion, collision, 0.001, false, 4):
		# Something heavy or fixed under the head stops it; it stays pressed against it
		# and carries on down once the thing is taken away.
		for i in collision.get_collision_count():
			var body := collision.get_collider(i)
			if body is StaticBody3D or (body is RigidBody3D and body.mass >= jam_mass):
				if not is_jammed:
					is_jammed = true
					jammed.emit()
				return
		# People and light things get hit once per stroke and pushed out of the way.
		for i in collision.get_collision_count():
			var body := collision.get_collider(i)
			if not _hit_this_stroke.has(body):
				_hit_this_stroke.append(body)
				Hit.deal(body, Hit.create(damage, collision.get_position(i), motion.normalized(), false, self))
	_offset += motion.length()
	_place()
	if _offset >= stroke - 0.001:
		if is_jammed:
			is_jammed = false
			freed.emit()
		Kit.play_sound(slam_sound, _head.global_position, 0.0, 0.08)
		slammed.emit()
		_phase = Phase.UP


func _place() -> void:
	_head.transform = Transform3D(_top.basis, _top.origin - _top.basis.y * _offset)
