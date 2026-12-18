class_name PlayerView
extends Node3D
## 玩家的视角：用鼠标转头，走路时轻轻晃，落地时往下一沉，受伤和爆炸时会抖。
## 这个节点是玩家的头，摄像机是它的子节点。

## 鼠标灵敏度。暂停菜单里也能改。
@export var mouse_sensitivity := 0.12
## 勾选后鼠标上下方向反转。
@export var invert_y := false
## 走路时视角上下晃动的幅度。0 是完全不晃。
@export_range(0.0, 2.0, 0.05) var bob := 1.0

## How far the view looks up (positive) or down, in radians.
var pitch := 0.0

@onready var camera: Camera3D = $Camera
@onready var _player: Player = get_parent()

var _step_ease := 0.0 # smooths the view over stairs
var _dip := 0.0 # how far the view sinks after landing
var _bob := 0.0
var _shake := 0.0
var _shake_time := 0.0
var _kick := Vector2.ZERO # pitch and roll kick when hurt
var _look: Tween


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _player.can_act():
		var motion := (event as InputEventMouseMotion).relative * mouse_sensitivity
		_player.rotate_y(deg_to_rad(-motion.x))
		set_pitch(pitch + deg_to_rad(motion.y if invert_y else -motion.y))


func _process(delta: float) -> void:
	_step_ease = move_toward(_step_ease, 0.0, delta * maxf(3.0, absf(_step_ease) * 14.0))
	_dip = move_toward(_dip, 0.0, delta * 0.6)
	# The view bobs with the footsteps: one dip per step, and a small sway to the side.
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var walking := _player.is_on_floor() and not _player.is_on_ladder() and speed > 1.0
	_bob = move_toward(_bob, 1.0 if walking else 0.0, delta * 4.0)
	var phase := _player.get_stride_phase()
	var amount := bob * _bob * minf(speed / _player.walk_speed, 1.5)
	position.y = _player.get_eye_height() + _step_ease - _dip - absf(sin(phase)) * 0.035 * amount
	position.x = sin(phase) * 0.02 * amount
	# Shake and hurt kick.
	_shake = move_toward(_shake, 0.0, delta * 1.2)
	_shake_time += delta
	_kick = _kick.lerp(Vector2.ZERO, minf(1.0, delta * 7.0))
	var t := _shake_time * 30.0
	var strength := _shake * _shake * 0.05
	camera.rotation = Vector3(sin(t * 1.1), sin(t * 1.7 + 1.0), sin(t * 0.9 + 2.0) * 0.5) * strength \
			+ Vector3(_kick.x, 0.0, _kick.y)


func set_pitch(value: float) -> void:
	pitch = clampf(value, deg_to_rad(-89.0), deg_to_rad(89.0))
	rotation.x = pitch


## Shakes the view, from 0 (nothing) to 1 (hard). Shakes add up.
func add_shake(amount: float) -> void:
	_shake = clampf(_shake + amount, 0.0, 1.0)


## Keeps the view shaking at least this hard. Call it every frame for a long rumble.
func shake_at_least(amount: float) -> void:
	_shake = maxf(_shake, clampf(amount, 0.0, 1.0))


## Sinks the view a little, as on landing.
func dip(amount: float) -> void:
	_dip = maxf(_dip, amount)


## Keeps the eyes steady while the body steps up or down by `height`.
func ease_step(height: float) -> void:
	_step_ease = clampf(_step_ease + height, -_player.step_height, _player.step_height)


## Turns smoothly to look at a point.
func look_toward(point: Vector3, duration := 0.8) -> void:
	var to_point := point - camera.global_position
	if to_point.length_squared() < 0.0001:
		return
	var target_yaw := atan2(-to_point.x, -to_point.z)
	var target_pitch := atan2(to_point.y, Vector2(to_point.x, to_point.z).length())
	var start_yaw := _player.rotation.y
	var turn := wrapf(target_yaw - start_yaw, -PI, PI)
	var start_pitch := pitch
	if _look:
		_look.kill()
	_look = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_look.tween_method(func(k: float) -> void:
		_player.rotation.y = start_yaw + turn * k
		set_pitch(lerpf(start_pitch, target_pitch, k)), 0.0, 1.0, maxf(duration, 0.01))
	await _look.finished


## Tips the head over, for dying.
func fall_over() -> void:
	await create_tween().tween_property(self, ^"rotation:z", deg_to_rad(25.0), 0.6).finished


func reset() -> void:
	rotation.z = 0.0
	set_pitch(0.0)
	_shake = 0.0
	_kick = Vector2.ZERO


## Jerks the view up and tilts it away from a hit, so you feel where it came from.
func kick(hit: Hit) -> void:
	var strength := clampf(hit.amount / 30.0, 0.25, 1.0)
	var side := signf(hit.direction.dot(_player.global_basis.x)) if hit.direction.length() > 0.01 else (1.0 if randf() < 0.5 else -1.0)
	_kick += Vector2(0.07, -side * 0.05) * strength
