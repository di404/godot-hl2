@tool
@icon("res://kit/icons/door.svg")
class_name Door
extends AnimatableBody3D
## 门：转动打开的木门，或者滑动打开的铁门、卷帘门、闸门、升降台。
##
## 节点的原点是门轴，在门的左下角。玩家看着门按 E 可以开关；锁住时玩家打不开，
## 但连线仍然可以打开它。门不会穿过玩家：关门时碰到玩家会重新打开，
## 往下落的卷帘门碰到箱子会停在箱子上。

## 开始打开时。
signal opened
## 开始关上时。
signal closed
## 玩家想开锁住的门时。
signal tried_locked

const INPUTS: Array[StringName] = [&"open", &"close", &"toggle", &"lock", &"unlock", &"set_open_amount"]

enum Motion {
	SWING, ## 绕门轴转开。
	SLIDE, ## 沿 Slide Offset 平移打开。
}

## 打开方式。
@export var motion := Motion.SWING
## 转动门打开的角度。
@export_range(-180.0, 180.0, 1.0, "suffix:°") var swing_angle := 100.0
## 勾选后，玩家亲手开门时门总是朝远离玩家的方向转开。
@export var swing_away_from_player := true
## 滑动门打开时移动多远，按门自己的方向算。比如 (0, 2, 0) 是向上升 2 米。
@export var slide_offset := Vector3(1.0, 0.0, 0.0)
## 开门或关门要几秒。
@export_range(0.05, 20.0, 0.05, "suffix:s") var open_time := 0.8
## 关卡开始时门就开着。
@export var start_open := false
## 打开多少秒后自动关上。0 表示不自动关。
@export_range(0.0, 600.0, 0.5, "suffix:s") var close_after := 0.0
## 玩家能不能按 E 开关它。取消勾选后只能用连线控制。
@export var player_can_use := true
## 锁住的门玩家打不开，按 E 只会听到锁住的声音。
@export var locked := false
## 门上刷漆部分的颜色。木门保持木头本色。
@export var color := Color.WHITE:
	set(value):
		color = value
		if is_node_ready():
			Paint.apply($Model, color)
## 连线：门打开、关上或玩家想开锁住的门时，让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

var is_open := false

@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _locked_sound: AudioStreamPlayer3D = $LockedSound

var _closed_transform: Transform3D
var _amount := 0.0 # 0 closed, 1 open
var _direction := 1.0
var _resting := false # coming down to rest on whatever is under it
var _tween: Tween
var _query: PhysicsShapeQueryParameters3D
var _shapes: Array[CollisionShape3D] = []
var _close_timer: SceneTreeTimer


func _ready() -> void:
	if color != Color.WHITE:
		Paint.apply($Model, color)
	if Engine.is_editor_hint():
		return
	sync_to_physics = true
	_closed_transform = transform
	for child in get_children():
		if child is CollisionShape3D:
			_shapes.append(child)
	_query = PhysicsShapeQueryParameters3D.new()
	_query.exclude = [get_rid()]
	Output.bind_all(self, outputs)
	if start_open:
		is_open = true
		_set_amount(1.0)


## 打开。锁着也能打开；给了 from 节点时，门会朝远离它的方向转开。
func open(from: Node3D = null) -> void:
	if is_open:
		return
	_direction = 1.0
	if motion == Motion.SWING and swing_away_from_player and from:
		# A positive angle swings the slab toward -Z. Pick the sign that moves it away.
		_direction = (-1.0 if to_local(from.global_position).z < 0.0 else 1.0) * signf(swing_angle)
	is_open = true
	_animate_to(1.0)
	opened.emit()
	if close_after > 0.0:
		_close_timer = get_tree().create_timer(close_after, false)
		_close_timer.timeout.connect(_auto_close.bind(_close_timer))


## 关上。
func close() -> void:
	if not is_open and _amount <= 0.0:
		return
	var was_open := is_open
	is_open = false
	_animate_to(0.0)
	if was_open:
		closed.emit()


## 切换开关：开着就关，关着就开。
func toggle() -> void:
	if is_open:
		close()
	else:
		open()


## 锁住，玩家打不开。
func lock() -> void:
	locked = true


## 解锁。
func unlock() -> void:
	locked = false


## 打开到某个比例：0 是关着，1 是全开。适合接阀门的转动进度。
func set_open_amount(amount: float) -> void:
	if _tween:
		_tween.kill()
	amount = clampf(amount, 0.0, 1.0)
	if amount != _amount and _blocker(_transform_at(amount), amount < _amount):
		if amount < _amount:
			_settle_later()
		return
	_amount = amount
	transform = _transform_at(amount)
	var now_open := amount >= 0.999
	if now_open != is_open:
		is_open = now_open
		(opened if now_open else closed).emit()


## How far open it is, from 0 to 1.
func get_open_amount() -> float:
	return _amount


func can_interact(_player: Player) -> bool:
	return player_can_use


func get_interact_prompt() -> String:
	if locked:
		return "锁住了"
	return "关门" if is_open else "开门"


func interact(player: Player) -> void:
	if locked:
		_locked_sound.play()
		tried_locked.emit()
	elif is_open:
		close()
	else:
		open(player)


func _auto_close(timer: SceneTreeTimer) -> void:
	if timer == _close_timer and is_open:
		close()


func _animate_to(target: float, with_sound := true, resting := false) -> void:
	if _tween:
		_tween.kill()
	_resting = resting
	if with_sound:
		_sound.play()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_amount, _amount, target, absf(target - _amount) * open_time)


func _set_amount(amount: float) -> void:
	var next := _transform_at(amount)
	var blocker := _blocker(next, amount < _amount) if amount != _amount else null
	if blocker:
		_tween.kill()
		if amount < _amount and not blocker is RigidBody3D and not _resting:
			# Closing on the player: swing back open.
			is_open = true
			_animate_to(1.0)
		elif amount < _amount:
			_settle_later() # resting on a crate; goes on down once the way is clear
		return
	_amount = amount
	transform = next


# A shutter resting on a crate, or let down onto the player by a valve,
# goes on down once the way is clear.
func _settle_later() -> void:
	if _resting and _tween and _tween.is_running():
		return
	await get_tree().create_timer(0.3, false).timeout
	if not is_open and _amount > 0.0 and not (_tween and _tween.is_running()):
		_animate_to(0.0, false, true)


func _transform_at(amount: float) -> Transform3D:
	var offset := Transform3D.IDENTITY
	if motion == Motion.SWING:
		offset.basis = Basis(Vector3.UP, deg_to_rad(swing_angle * _direction * amount))
	else:
		offset.origin = slide_offset * amount
	return _closed_transform * offset


# What would be in the way at that place: the player, or, for a door coming down,
# a prop under it. Someone riding on it (a lift) is not in the way.
func _blocker(local_xform: Transform3D, closing: bool) -> Object:
	var parent := get_parent_node_3d()
	var world := (parent.global_transform if parent else Transform3D.IDENTITY) * local_xform
	_query.collision_mask = Layers.PLAYER
	if closing and _comes_down():
		_query.collision_mask |= Layers.PROPS
	var space := get_world_3d().direct_space_state
	for shape in _shapes:
		_query.shape = shape.shape
		_query.transform = world * shape.transform
		for hit in space.intersect_shape(_query, 4):
			if hit.collider is Player and hit.collider.get_platform() == self:
				continue
			return hit.collider
	return null


func _comes_down() -> bool:
	return motion == Motion.SLIDE and slide_offset.y < 0.0 \
			or motion == Motion.SLIDE and slide_offset.y > Vector2(slide_offset.x, slide_offset.z).length()


func _get_configuration_warnings() -> PackedStringArray:
	return Output.check(self, outputs)
