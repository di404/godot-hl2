class_name Player
extends CharacterBody3D
## 第一人称玩家。把 res://kit/player/player.tscn 拖进关卡就能直接玩。
##
## 玩家可以走、跑、跳、蹲，能走上小台阶，能爬梯子。
## 看着按钮、门之类的东西按 E 就能使用；看着轻的物理道具按 E 能拿起来，
## 拿着时按左键扔出去，再按 E 放下。不拿东西时按左键可以推一下物体。
## 走路撞到物理道具时会把它推开。玩家掉出地图会回到出生点。

@export_group("Movement")
## 走路速度（米/秒）。
@export var walk_speed := 4.5
## 按住 Shift 跑步时的速度。
@export var sprint_speed := 7.0
## 蹲着走的速度。
@export var crouch_speed := 2.2
## 起跳速度，越大跳得越高。
@export var jump_velocity := 4.6
## 在地面上加速和减速有多快。越大越灵敏，越小越有惯性。
@export var ground_acceleration := 10.0
## 在空中能多大程度改变方向。
@export var air_acceleration := 1.5
## 能直接走上去的台阶最大高度（米）。
@export var step_height := 0.35

@export_group("Mouse")
## 鼠标灵敏度。
@export var mouse_sensitivity := 0.12
## 勾选后鼠标上下方向反转。
@export var invert_y := false

@export_group("Body")
## 站立时的身高（米）。
@export var stand_height := 1.8
## 蹲下时的身高（米）。
@export var crouch_height := 1.1
## 掉到这个高度以下就回到出生点。
@export var fall_respawn_height := -50.0

@export_group("Hands")
## 最远能在多远的地方使用或拿起东西（米）。
@export var reach := 2.5
## 能拿起的最大质量（千克）。更重的东西只能推。
@export var max_carry_mass := 30.0
## 扔东西的力度。
@export var throw_force := 14.0
## 扔出物体的最高速度（米/秒），防止很轻的东西飞得太快。
@export var max_throw_speed := 14.0
## 空手按左键推物体的力度。
@export var shove_force := 6.0
## 空手按左键敲东西造成的伤害。可破坏的箱子、木板、玻璃会被敲碎。
@export var shove_damage := 10.0
## 走路撞到物体时推它的力气。1 大约能慢慢推动 150 千克的东西。
@export var push_strength := 1.0
## 玩家的体重（千克）。站在物理物体上时会用这个重量往下压它，比如让跷跷板倾斜。
@export var weight := 70.0

## 为 true 时玩家不能移动、转视角和使用东西。演出里的“锁定玩家”步骤会用到它。
var input_locked := false

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var hud: PlayerHUD = $HUD
@onready var _collision: CollisionShape3D = $CollisionShape3D

var _body_shape: CylinderShape3D
var _pitch := 0.0
var _crouching := false
var _head_offset := 0.0 # smooths the camera when stepping up stairs
var _spawn_transform: Transform3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var _ladders: Array[Node] = []
var _ladder_cooldown := 0.0

var _held: RigidBody3D = null
var _held_relative_basis := Basis()
var _held_distance := 1.5
var _held_gravity_scale := 1.0
var _released: Array[RigidBody3D] = [] # dropped bodies that still ignore the player
var _floor_body: Object = null

var _look_tween: Tween


func _ready() -> void:
	add_to_group("player")
	_spawn_transform = global_transform
	# A flat-bottomed cylinder walks up steps cleanly and does not slide off edges.
	# Each player gets its own copy so crouching does not change other instances.
	_body_shape = _collision.shape.duplicate()
	_collision.shape = _body_shape
	_set_body_height(stand_height)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return
	if input_locked:
		return

	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var yaw := -motion.relative.x * mouse_sensitivity
		var pitch := -motion.relative.y * mouse_sensitivity * (-1.0 if invert_y else 1.0)
		rotate_y(deg_to_rad(yaw))
		_set_pitch(_pitch + deg_to_rad(pitch))
	elif event.is_action_pressed("interact"):
		_use()
	elif event.is_action_pressed("primary"):
		if _held:
			_throw()
		else:
			_shove()


func _set_pitch(value: float) -> void:
	_pitch = clampf(value, deg_to_rad(-89.0), deg_to_rad(89.0))
	head.rotation.x = _pitch


# ---------------------------------------------------------------------------
# Movement
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if not input_locked:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	_update_crouch(delta)
	_ladder_cooldown = maxf(_ladder_cooldown - delta, 0.0)

	if is_on_ladder():
		_ladder_move(input)
	else:
		_walk_move(input, delta)

	_update_held()
	_update_released()

	if global_position.y < fall_respawn_height:
		respawn()


func _process(delta: float) -> void:
	_head_offset = move_toward(_head_offset, 0.0, delta * 3.0)
	var target_y := _body_shape.height - 0.15 + _head_offset
	head.position.y = target_y
	_update_prompt()


func _walk_move(input: Vector2, delta: float) -> void:
	var wish_dir := (global_basis * Vector3(input.x, 0.0, input.y))
	wish_dir.y = 0.0
	wish_dir = wish_dir.normalized() * minf(input.length(), 1.0)

	var speed := walk_speed
	if _crouching:
		speed = crouch_speed
	elif Input.is_action_pressed("sprint") and input.y < 0.0 and not input_locked:
		speed = sprint_speed

	var on_floor := is_on_floor()
	if on_floor:
		if Input.is_action_just_pressed("jump") and not input_locked:
			velocity.y = jump_velocity
			on_floor = false
	else:
		velocity.y -= _gravity * delta

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if on_floor:
		horizontal = horizontal.move_toward(wish_dir * speed, ground_acceleration * speed * delta)
	elif wish_dir != Vector3.ZERO:
		# In the air we keep our momentum and only steer a little.
		horizontal = horizontal.move_toward(wish_dir * speed, air_acceleration * speed * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if on_floor and _try_step_up(delta):
		return
	move_and_slide()
	_after_move(wish_dir * speed)


func _after_move(wish_velocity: Vector3) -> void:
	_floor_body = null
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider()
		if hit.get_normal().y > 0.7:
			_floor_body = body
			if body is RigidBody3D and body != _held:
				_press_down(body, hit)
			continue
		if body is RigidBody3D and body != _held:
			_push_body(body, hit, wish_velocity)


# Standing on a physics object presses it down with the player's weight,
# so seesaws tip and floating things sink a little.
func _press_down(body: RigidBody3D, hit: KinematicCollision3D) -> void:
	if weight <= 0.0:
		return
	var step := get_physics_process_delta_time()
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	body.apply_impulse(Vector3.DOWN * weight * gravity * step, hit.get_position() - body.global_position)


# Walking into a physics object pushes it along at walking speed.
# The push force is limited, so heavy objects move slowly or not at all.
func _push_body(body: RigidBody3D, hit: KinematicCollision3D, wish_velocity: Vector3) -> void:
	var dir := -hit.get_normal()
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		return
	dir = dir.normalized()
	var wanted := wish_velocity.dot(dir) - body.linear_velocity.dot(dir)
	if wanted <= 0.0:
		return
	var step := get_physics_process_delta_time()
	var impulse := minf(wanted * body.mass, 1600.0 * push_strength * step)
	var offset := hit.get_position() - body.global_position
	offset.y = 0.0 # push level so tall things slide instead of tipping over at once
	body.apply_impulse(dir * impulse, offset)


# Lets the player walk up small steps without jumping.
func _try_step_up(delta: float) -> bool:
	var motion := Vector3(velocity.x, 0.0, velocity.z) * delta
	if motion.length_squared() < 0.000001:
		return false
	var hit := KinematicCollision3D.new()
	var start := global_transform
	if not test_move(start, motion, hit):
		return false
	if hit.get_normal().y > 0.7 or hit.get_collider() is RigidBody3D:
		return false # a slope or a loose prop, not a step

	var up := Vector3.UP * step_height
	if test_move(start, up, hit):
		up = hit.get_travel()
	var raised := start.translated(up)
	var forward := motion
	if test_move(raised, motion, hit):
		forward = hit.get_travel()
	if forward.length() < motion.length() * 0.5:
		return false # still blocked, so it is a wall
	var moved := raised.translated(forward)
	if not test_move(moved, -up, hit):
		return false
	if hit.get_normal().angle_to(Vector3.UP) > floor_max_angle:
		return false
	moved = moved.translated(hit.get_travel())
	var rise := moved.origin.y - start.origin.y
	if rise < 0.02:
		return false

	global_transform = moved
	_head_offset -= rise
	# Snap to the new floor so is_on_floor() stays true.
	var keep := velocity
	velocity = Vector3.DOWN * 0.5
	move_and_slide()
	velocity = Vector3(keep.x, 0.0, keep.z)
	return true


# ---------------------------------------------------------------------------
# Crouch
# ---------------------------------------------------------------------------

func _update_crouch(delta: float) -> void:
	var want := Input.is_action_pressed("crouch") and not input_locked
	if not want and _crouching and _blocked_above():
		want = true
	_crouching = want
	var target := crouch_height if _crouching else stand_height
	if not is_equal_approx(_body_shape.height, target):
		_set_body_height(move_toward(_body_shape.height, target, delta * 6.0))


func _set_body_height(h: float) -> void:
	_body_shape.height = h
	_collision.position.y = h * 0.5


func _blocked_above() -> bool:
	return test_move(global_transform, Vector3.UP * (stand_height - _body_shape.height + 0.05))


func is_crouching() -> bool:
	return _crouching


# ---------------------------------------------------------------------------
# Ladders (called by Ladder nodes)
# ---------------------------------------------------------------------------

func is_on_ladder() -> bool:
	return not _ladders.is_empty() and _ladder_cooldown <= 0.0


func enter_ladder(ladder: Node) -> void:
	if ladder not in _ladders:
		_ladders.append(ladder)


func exit_ladder(ladder: Node) -> void:
	_ladders.erase(ladder)
	if _ladders.is_empty() and velocity.y > 0.0:
		velocity.y = maxf(velocity.y, 1.5) # small pop so we land on the ledge at the top


func _ladder_move(input: Vector2) -> void:
	var ladder: Node = _ladders.back()
	var climb_speed: float = ladder.climb_speed
	var forward_amount := -input.y
	# Looking down while pressing forward climbs down, like most PC shooters.
	var looking_down := _pitch < deg_to_rad(-35.0)
	var vertical := forward_amount * climb_speed * (-1.0 if looking_down else 1.0)

	var flat_forward := -global_basis.z
	flat_forward.y = 0.0
	flat_forward = flat_forward.normalized()
	var horizontal := flat_forward * forward_amount * walk_speed * 0.5
	horizontal += global_basis.x * input.x * climb_speed * 0.7

	if is_on_floor() and vertical <= 0.0:
		# Standing at the bottom: walk normally so we can step away or walk past.
		vertical = 0.0
		horizontal = (global_basis * Vector3(input.x, 0.0, input.y)) * walk_speed
		horizontal.y = 0.0

	velocity = Vector3(horizontal.x, vertical, horizontal.z)

	if Input.is_action_just_pressed("jump") and not input_locked:
		# Jump off the ladder, away from its front.
		velocity = ladder.get_jump_off_direction() * 4.0 + Vector3.UP * 2.5
		_ladder_cooldown = 0.35

	move_and_slide()
	_after_move(horizontal)


# ---------------------------------------------------------------------------
# Using and carrying things
# ---------------------------------------------------------------------------

## Returns what the player is looking at within reach, or an empty Dictionary.
func get_aim() -> Dictionary:
	var from := camera.global_position
	var to := from - camera.global_basis.z * reach
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	if _held:
		query.exclude.append(_held.get_rid())
	query.collision_mask = 0xFFFFFFFF & ~KitUtil.LAYER_PLAYER
	return get_world_3d().direct_space_state.intersect_ray(query)


## Finds the node that handles "interact" for something we hit.
## It is the collider itself or one of its parents with an interact() method.
static func find_usable(node: Node) -> Node:
	var n := node
	while n != null:
		if n.has_method("interact"):
			return n
		if n is Player:
			return null
		n = n.get_parent()
	return null


func can_carry(body: Node) -> bool:
	if not body is RigidBody3D:
		return false
	var rb := body as RigidBody3D
	if rb.freeze or rb.mass > max_carry_mass:
		return false
	if rb.get("can_pick_up") == false:
		return false
	return rb != _floor_body


func is_holding() -> bool:
	return _held != null


func _use() -> void:
	if _held:
		drop()
		return
	var hit := get_aim()
	if hit.is_empty():
		return
	var usable := find_usable(hit.collider)
	if usable:
		if not usable.has_method("can_interact") or usable.can_interact(self):
			usable.interact(self)
		return
	if can_carry(hit.collider):
		pick_up(hit.collider)


func pick_up(body: RigidBody3D) -> void:
	if _held:
		drop()
	_held = body
	_released.erase(body)
	add_collision_exception_with(body)
	body.add_collision_exception_with(self)
	_held_relative_basis = (global_basis.inverse() * body.global_basis).orthonormalized()
	_held_distance = clampf(_body_radius(body) + 0.8, 1.0, reach)
	_held_gravity_scale = body.gravity_scale
	body.gravity_scale = 0.0
	body.sleeping = false
	if body.has_method("on_picked_up"):
		body.on_picked_up(self)


func drop() -> RigidBody3D:
	var body := _held
	if body == null:
		return null
	_held = null
	if is_instance_valid(body):
		body.gravity_scale = _held_gravity_scale
		body.linear_velocity = body.linear_velocity.limit_length(4.0)
		body.angular_velocity = body.angular_velocity.limit_length(4.0)
		_released.append(body)
		if body.has_method("on_dropped"):
			body.on_dropped(self)
	return body


func _throw() -> void:
	var body := drop()
	if body == null:
		return
	var dir := -camera.global_basis.z
	var speed := minf(throw_force / maxf(body.mass, 0.1), max_throw_speed)
	body.linear_velocity = velocity * 0.5 + dir * speed
	body.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))


func _shove() -> void:
	var hit := get_aim()
	if hit.is_empty():
		return
	var dir := -camera.global_basis.z
	var target: Node = hit.collider
	if target is RigidBody3D:
		target.apply_impulse(dir * shove_force, hit.position - target.global_position)
	if target.has_method("apply_damage"):
		target.apply_damage(shove_damage, hit.position, dir, false)


## Pushes the player, for example away from an explosion.
func apply_knockback(push: Vector3) -> void:
	velocity += push


func _update_held() -> void:
	if _held == null:
		return
	if not is_instance_valid(_held) or _held.freeze:
		_held = null
		return
	var target_pos := camera.global_position - camera.global_basis.z * _held_distance
	var offset := target_pos - _held.global_position
	if offset.length() > 1.5:
		drop() # it got stuck behind something
		return
	_held.linear_velocity = (offset * 15.0).limit_length(20.0)

	var target_basis := global_basis * _held_relative_basis
	var q := (target_basis * _held.global_basis.inverse()).get_rotation_quaternion()
	if q.w < 0.0:
		q = -q
	var angle := q.get_angle()
	if angle > 0.001:
		_held.angular_velocity = q.get_axis() * angle * 12.0
	else:
		_held.angular_velocity = Vector3.ZERO


# Dropped bodies keep ignoring the player until they are out of the way,
# so they do not shove the player when let go.
func _update_released() -> void:
	for i in range(_released.size() - 1, -1, -1):
		var body := _released[i]
		if not is_instance_valid(body):
			_released.remove_at(i)
			continue
		if body.global_position.distance_to(global_position + Vector3.UP) > _body_radius(body) + 1.0:
			remove_collision_exception_with(body)
			body.remove_collision_exception_with(self)
			_released.remove_at(i)


static func _body_radius(body: Node3D) -> float:
	var radius := 0.25
	for child in body.get_children(true):
		if child is CollisionShape3D and child.shape:
			var aabb: AABB = child.shape.get_debug_mesh().get_aabb()
			radius = maxf(radius, aabb.size.length() * 0.5)
	return radius


# ---------------------------------------------------------------------------
# HUD prompt
# ---------------------------------------------------------------------------

func _update_prompt() -> void:
	if hud == null:
		return
	if input_locked:
		hud.set_prompt("")
		return
	if _held:
		hud.set_prompt("[%s] 放下   [%s] 扔出" % [KitUtil.key_name("interact"), KitUtil.key_name("primary")])
		return
	var hit := get_aim()
	if hit.is_empty():
		hud.set_prompt("")
		return
	var key := KitUtil.key_name("interact")
	var usable := find_usable(hit.collider)
	if usable:
		if usable.has_method("can_interact") and not usable.can_interact(self):
			hud.set_prompt("")
			return
		var text := "使用"
		if usable.has_method("get_interact_prompt"):
			text = usable.get_interact_prompt()
		hud.set_prompt("[%s] %s" % [key, text] if text != "" else "")
	elif can_carry(hit.collider):
		hud.set_prompt("[%s] 拿起" % key)
	else:
		hud.set_prompt("")


# ---------------------------------------------------------------------------
# Helpers for scripted scenes
# ---------------------------------------------------------------------------

## Moves the player back to where they started the level.
func respawn() -> void:
	drop()
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	_set_pitch(0.0)


## Makes the spawn point the current position. Useful for checkpoints.
func set_spawn_here() -> void:
	_spawn_transform = global_transform


## Smoothly turns the view to look at a point in the world.
func look_toward(point: Vector3, duration := 0.8) -> void:
	var to_point := point - camera.global_position
	if to_point.length_squared() < 0.0001:
		return
	var flat := Vector2(to_point.x, to_point.z)
	var target_yaw := atan2(-to_point.x, -to_point.z)
	var target_pitch := atan2(to_point.y, flat.length())
	var start_yaw := rotation.y
	var yaw_delta := wrapf(target_yaw - start_yaw, -PI, PI)
	var start_pitch := _pitch
	if _look_tween:
		_look_tween.kill()
	_look_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_look_tween.tween_method(func(t: float) -> void:
		rotation.y = start_yaw + yaw_delta * t
		_set_pitch(lerpf(start_pitch, target_pitch, t)), 0.0, 1.0, maxf(duration, 0.01))
	await _look_tween.finished
