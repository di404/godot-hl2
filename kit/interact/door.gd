@tool
@icon("res://kit/icons/door.svg")
class_name Door
extends AnimatableBody3D
## 门。可以转动打开，也可以滑动打开（比如卷帘门、电梯门、升降平台）。
##
## 节点的原点就是门轴，在门的左下角。门的模型默认按打开方式挑选：转动的是木门，
## 向上滑开的是卷帘门，其他滑动门是铁门。模型会拉伸到 Size 的大小，也可以在 Model 栏里换成别的模型。
## 如果你想完全用自己的模型和碰撞，把 MeshInstance3D 和 CollisionShape3D 作为子节点加进来，
## 自带的门就会消失。
## 玩家看着门按 E 可以开关（可以关闭这个功能），按钮、触发区和演出步骤也可以控制它。

signal opened
signal closed

enum Motion {
	SWING, ## 绕着门轴转动打开。
	SLIDE, ## 沿着 Slide Offset 平移打开。
}

## 门的大小（宽、高、厚）。模型会拉伸到这个大小，碰撞也按它生成。
@export var size := Vector3(1.0, 2.1, 0.1):
	set(value):
		size = value
		_rebuild()
## 门的模型（可以不填）。不填时按打开方式用模板自带的木门、铁门或卷帘门。
## 模型的原点要在门的左下角，门板朝 X 和 Y 方向展开，厚度方向在 Z 上居中。
@export var model: PackedScene:
	set(value):
		model = value
		_rebuild()
## 门上刷漆部分的颜色（铁门和卷帘门）。木门保持木头本色。
@export var color := Color(0.55, 0.42, 0.3):
	set(value):
		color = value
		_rebuild()

@export_group("Opening")
## 打开方式：转动或滑动。
@export var motion := Motion.SWING:
	set(value):
		motion = value
		_rebuild()
## 转动门打开的角度。
@export_range(-180.0, 180.0, 1.0, "suffix:°") var swing_angle := 100.0
## 勾选后，玩家亲手开门时门总是朝远离玩家的方向转开。
@export var swing_away_from_player := true
## 滑动门打开时移动多远，用门自己的坐标方向表示。比如 (0, 2, 0) 表示向上升 2 米。
@export var slide_offset := Vector3(1.0, 0.0, 0.0):
	set(value):
		slide_offset = value
		_rebuild()
## 开门或关门要花几秒。
@export var open_time := 0.8
## 游戏开始时门就是开着的。
@export var start_open := false
## 打开多少秒后自动关上。0 表示不自动关。
@export var close_after := 0.0

@export_group("Use")
## 玩家能不能看着门按 E 直接开关。关掉后只能用按钮、触发区或演出来控制。
@export var player_can_use := true
## 锁住的门玩家打不开，按 E 只会听到锁住的声音。
## 按钮、触发区和演出照样能打开它，打开以后它就不再锁着了。
@export var locked := false
## 开关门时播放的声音（可以不填）。
@export var move_sound: AudioStream = preload("res://kit/sounds/door.wav")
## 玩家试着打开锁住的门时播放的声音（可以不填）。
@export var locked_sound: AudioStream = preload("res://kit/sounds/locked.wav")

var is_open := false

var _closed_transform: Transform3D
var _amount := 0.0 # 0 = closed, 1 = open
var _direction := 1.0
var _settling := false
var _close_pending := false
var _tween: Tween
# How big each of the kit's doors was made in Blender (width, height, thickness of the slab).
const BUILT_SIZE := {
	"res://kit/models/door_wood.gltf": Vector3(1.0, 2.1, 0.08),
	"res://kit/models/door_metal.gltf": Vector3(2.0, 3.0, 0.2),
	"res://kit/models/gate.gltf": Vector3(4.0, 3.5, 0.25),
	"res://kit/models/shutter.gltf": Vector3(2.0, 2.2, 0.1),
}

var _model: Node3D
var _shape: CollisionShape3D
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	sync_to_physics = true
	_closed_transform = transform
	_audio = KitUtil.add_internal(self, AudioStreamPlayer3D.new())
	if start_open:
		is_open = true
		_set_amount(1.0)


## Opens the door. Does nothing if it is locked.
func open(from_player: Node3D = null) -> void:
	if locked or is_open:
		return
	if motion == Motion.SWING and swing_away_from_player and from_player:
		var local := to_local(from_player.global_position)
		# A positive angle swings the slab toward -Z. Pick the sign that moves it away.
		var away := -1.0 if local.z < 0.0 else 1.0
		_direction = away * signf(swing_angle) if swing_angle != 0.0 else 1.0
	elif not from_player:
		_direction = 1.0
	is_open = true
	_animate_to(1.0)
	opened.emit()
	_close_later()


func close() -> void:
	if not is_open and _amount <= 0.0:
		return
	var was_open := is_open
	is_open = false
	_animate_to(0.0)
	if was_open:
		closed.emit()


func toggle() -> void:
	if is_open:
		close()
	else:
		activate()


func lock() -> void:
	locked = true


func unlock() -> void:
	locked = false


# These three let buttons, triggers and scripted scenes control the door.
# A locked door that a button or scene opens stays unlocked afterwards.
func activate() -> void:
	locked = false
	open()


func deactivate() -> void:
	close()


func can_interact(_player: Node) -> bool:
	return player_can_use


func get_interact_prompt() -> String:
	if locked:
		return "锁住了"
	return "关门" if is_open else "开门"


func interact(player: Node) -> void:
	if locked:
		_play(locked_sound)
		return
	if is_open:
		close()
	else:
		open(player)


# A shutter resting on a crate (or, when let down by a valve, on the player)
# goes on down once the way is clear.
func _keep_closing() -> void:
	if _close_pending:
		return
	_close_pending = true
	await get_tree().create_timer(0.3, false).timeout
	_close_pending = false
	if not is_open and _amount > 0.0 and not (_tween and _tween.is_running()):
		_animate_to(0.0, false, true)


# settle: coming down to rest, so it stops on whatever is under it instead of
# bouncing back open.
func _animate_to(target: float, with_sound := true, settle := false) -> void:
	if _tween:
		_tween.kill()
	_settling = settle
	if with_sound:
		_play(move_sound)
	var time := absf(target - _amount) * maxf(open_time, 0.01)
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(_set_amount, _amount, target, time)


## Puts the door part-way open at once: 0 is closed, 1 is fully open.
## A Valve uses this, so a gate rises as far as the wheel has turned.
## It will not move into the player.
func set_open_amount(fraction: float) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	if _tween:
		_tween.kill()
	fraction = clampf(fraction, 0.0, 1.0)
	var next := _transform_at(fraction)
	if fraction != _amount:
		var blocker := _blocker(next, fraction < _amount)
		if blocker != null:
			if fraction < _amount:
				_keep_closing() # resting on a crate or the player; goes on down once the way is clear
			return
	_amount = fraction
	transform = next
	var now_open := _amount >= 0.999
	if now_open != is_open:
		is_open = now_open
		if now_open:
			opened.emit()
		else:
			closed.emit()


## How far open the door is right now, from 0 (closed) to 1 (open).
func get_open_amount() -> float:
	return _amount


func _transform_at(t: float) -> Transform3D:
	var offset := Transform3D.IDENTITY
	if motion == Motion.SWING:
		offset.basis = Basis(Vector3.UP, deg_to_rad(swing_angle * _direction * t))
	else:
		offset.origin = slide_offset * t
	return _closed_transform * offset


func _set_amount(t: float) -> void:
	var next := _transform_at(t)
	# A door never moves through the player. Closing on them, it swings back
	# open; opening into them, it stops where it is.
	if not Engine.is_editor_hint() and t != _amount and is_inside_tree():
		var blocker := _blocker(next, t < _amount)
		if blocker != null:
			if _tween:
				_tween.kill()
			# A shutter coming down on a crate rests on it, so a crate can hold it open.
			if t < _amount and not blocker is RigidBody3D and not _settling:
				is_open = true
				_animate_to(1.0)
				_close_later()
			elif t < _amount:
				_keep_closing()
			return
	_amount = t
	transform = next


# What would be in the way if the door moved to local_xform: the player, or,
# for a shutter coming down, a physics prop under it. null when the way is clear.
func _blocker(local_xform: Transform3D, closing: bool) -> Object:
	var parent_xform := (get_parent() as Node3D).global_transform if get_parent() is Node3D else Transform3D.IDENTITY
	var space := get_world_3d().direct_space_state
	var mask := KitUtil.LAYER_PLAYER
	if closing and _comes_down():
		mask |= KitUtil.LAYER_PROPS
	for child in get_children(true):
		if not child is CollisionShape3D or child.shape == null:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = child.shape
		query.transform = parent_xform * local_xform * child.transform
		query.collision_mask = mask
		query.exclude = [get_rid()]
		for hit in space.intersect_shape(query, 4):
			# Someone standing on it (a lift) rides along instead of blocking it.
			if hit.collider.get("_floor_body") == self:
				continue
			return hit.collider
	return null


# A sliding door that closes by moving down, like a shutter or a gate.
func _comes_down() -> bool:
	return motion == Motion.SLIDE and slide_offset.y > Vector2(slide_offset.x, slide_offset.z).length()


func _close_later() -> void:
	if close_after <= 0.0:
		return
	await get_tree().create_timer(close_after, false).timeout
	if is_open:
		close()


func _play(stream: AudioStream) -> void:
	if stream and _audio:
		_audio.stream = stream
		_audio.play()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _model:
		_model.queue_free()
		_model = null
	if KitUtil.has_custom_shape(self):
		if _shape:
			_shape.queue_free()
			_shape = null
		return
	if _shape == null:
		_shape = KitUtil.add_internal(self, CollisionShape3D.new())
	var shape := BoxShape3D.new()
	shape.size = size
	_shape.shape = shape
	# The hinge is the bottom-left corner, so the slab sits to the right of it.
	_shape.position = Vector3(size.x * 0.5, size.y * 0.5, 0.0)
	# The model's origin is its bottom-left corner too. It is stretched to the door's size.
	_model = KitUtil.add_model(self, model if model else _default_model())
	var built: Vector3 = BUILT_SIZE.get(_model.scene_file_path, Vector3.ZERO)
	if built == Vector3.ZERO:
		# Someone else's model: measure it. Handles that stick out count too.
		built = KitUtil.local_bounds(_model, Transform3D.IDENTITY).size
	if built.x > 0.0 and built.y > 0.0 and built.z > 0.0:
		_model.scale = size / built
	KitUtil.paint(_model, color)


func _default_model() -> PackedScene:
	if motion == Motion.SWING:
		return preload("res://kit/models/door_wood.gltf")
	if _comes_down() or slide_offset.y > 0.0:
		return preload("res://kit/models/shutter.gltf")
	return preload("res://kit/models/door_metal.gltf")
