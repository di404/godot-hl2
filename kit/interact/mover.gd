@tool
@icon("res://kit/icons/mover.svg")
class_name Mover
extends AnimatableBody3D
## 会在两个位置之间来回移动的东西：电梯、升降台、吊车的小车和吊钩、移动的平台。
##
## 起点就是它在关卡里摆放的位置，终点由 Travel 决定，比如 (0, 4, 0) 是往上升 4 米。
## 站在上面的玩家和箱子会被一起带走。几个 Mover 可以套在一起，比如吊车的小车下面挂着吊钩。

## 开始移动时。
signal started
## 到达终点时。
signal arrived_at_end
## 回到起点时。
signal arrived_at_start
## 移动进度变化时，带着 0 到 1 的进度。
signal moved(progress: float)

const INPUTS: Array[StringName] = [&"go_to_end", &"go_to_start", &"toggle", &"stop", &"set_progress"]

## 终点相对起点的位置，按它自己的方向算。
@export var travel := Vector3(0, 3, 0):
	set(value):
		travel = value
		update_configuration_warnings()
## 走完全程要几秒。
@export_range(0.1, 120.0, 0.1, "suffix:s") var travel_time := 4.0
## 勾选后，关卡开始时它就在终点。
@export var start_at_end := false
## 到了一头以后自动往回走，在两头之间一直来回。
@export var ping_pong := false
## 每到一头停几秒再动。只在 Ping Pong 打开时有用。
@export_range(0.0, 60.0, 0.1, "suffix:s") var pause_at_ends := 1.0
## 移动时一直播放的声音，比如电机声。留空就没有声音。
@export var motor_sound: AudioStream
## 电机声的音调，小于 1 更低沉。
@export_range(0.3, 2.0, 0.05) var motor_pitch := 0.6
## 连线：开始移动、到达一头时让别的节点做事。
@export var outputs: Array[Output] = []

var progress := 0.0
var _target := 0.0
var _start: Transform3D
var _wait := 0.0
var _motor: AudioStreamPlayer3D


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	sync_to_physics = true
	_start = transform
	if start_at_end:
		progress = 1.0
		_target = 1.0
		transform = _transform_at(1.0)
	if motor_sound:
		_motor = AudioStreamPlayer3D.new()
		_motor.stream = motor_sound
		_motor.max_distance = 25.0
		_motor.pitch_scale = motor_pitch
		add_child(_motor)
	set_physics_process(ping_pong)
	if ping_pong:
		_target = 0.0 if start_at_end else 1.0
		started.emit()


## 开到终点。
func go_to_end() -> void:
	_go(1.0)


## 回到起点。
func go_to_start() -> void:
	_go(0.0)


## 在起点就去终点，在终点就回起点；走到一半时掉头。
func toggle() -> void:
	_go(0.0 if _target > 0.5 else 1.0)


## 停在原地。
func stop() -> void:
	_target = progress
	_update_motor()


## 走到某个进度：0 是起点，1 是终点。适合接阀门或拉杆。
func set_progress(value: float) -> void:
	_go(clampf(value, 0.0, 1.0))


## True while it is on its way somewhere.
func is_moving() -> bool:
	return not is_equal_approx(progress, _target)


func _go(target: float) -> void:
	if is_equal_approx(target, _target) and is_moving():
		return
	var was_moving := is_moving()
	_target = target
	if is_moving():
		set_physics_process(true)
		if not was_moving:
			started.emit()
	_update_motor()


func _physics_process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		return
	if not is_moving():
		if ping_pong:
			_go(0.0 if progress > 0.5 else 1.0)
		else:
			set_physics_process(false)
		return
	var step := delta / travel_time
	progress = move_toward(progress, _target, step)
	transform = _transform_at(_ease(progress))
	moved.emit(progress)
	if not is_moving():
		_update_motor()
		if is_equal_approx(progress, 1.0):
			arrived_at_end.emit()
		elif is_equal_approx(progress, 0.0):
			arrived_at_start.emit()
		if ping_pong:
			_wait = pause_at_ends


# Starts and stops gently, like a real motor.
func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _transform_at(t: float) -> Transform3D:
	return Transform3D(_start.basis, _start.origin + _start.basis * travel * t)


func _update_motor() -> void:
	if _motor == null:
		return
	if is_moving() and not _motor.playing:
		_motor.play()
	elif not is_moving():
		_motor.stop()


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if travel.is_zero_approx():
		problems.append("Travel 是 0，它不会动。填上终点在哪，比如 (0, 3, 0) 是往上升 3 米。")
	return problems
