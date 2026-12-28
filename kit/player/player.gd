@icon("res://kit/icons/player.svg")
class_name Player
extends CharacterBody3D
## 第一人称玩家。把 res://kit/player/player.tscn 拖进关卡就能玩。
##
## 这个节点只管身体怎么动：走、跑、跳、蹲、上台阶、爬梯子、游泳，以及走路时推开道具。
## 其他部分是它的子节点，各自在检查器里调：
## Head 是视角（鼠标灵敏度、晃动），Head/Camera/Hands 是手（拿、扔、推、使用），
## Health 是生命值，Flashlight 是手电筒，几个 Sound 节点是脚步、落地、爬梯和划水的声音。

## 死掉或掉出地图时。
signal died
## 回到出生点时。
signal respawned
## 头进入或离开水面时。
signal underwater_changed(under: bool)
## 憋气剩下多少变化时，1 是满的。
signal breath_changed(fraction: float)

@export_group("Movement")
## 走路速度（米/秒）。
@export var walk_speed := 4.5
## 按住 Shift 跑步的速度。
@export var sprint_speed := 7.0
## 蹲着走的速度。
@export var crouch_speed := 2.2
## 游泳的速度。
@export var swim_speed := 3.2
## 起跳速度，越大跳得越高。
@export var jump_velocity := 4.6
## 在地面上加速和减速有多快。越大越灵敏，越小越有惯性。
@export var ground_acceleration := 10.0
## 在空中能多大程度改变方向。
@export var air_acceleration := 1.5
## 能直接走上去的台阶最大高度（米）。
@export var step_height := 0.35

@export_group("Body")
## 站着时的身高（米）。
@export var stand_height := 1.8
## 蹲下时的身高（米）。
@export var crouch_height := 1.1
## 体重（千克）。站在物理物体上会用这个重量往下压，比如让跷跷板倾斜。
@export var weight := 70.0
## 走路撞到道具时推它的力气。1 大约能慢慢推动 150 千克的东西。
@export var push_strength := 1.0
## 落地速度超过这个值（米/秒）就会摔伤，大约相当于从 6 米高跳下来。
@export var fall_damage_speed := 11.0
## 在水下能憋气几秒，之后开始掉血。
@export var breath_time := 15.0
## 掉到这个高度以下就回到出生点。
@export var fall_out_height := -50.0

## 为 true 时玩家不能动、不能转视角、不能用东西。演出里锁住玩家时会用到。
var input_locked := false
var is_dead := false

@onready var view: PlayerView = $Head
@onready var hands: PlayerHands = $Head/Camera/Hands
@onready var health: PlayerHealth = $Health
@onready var flashlight: SpotLight3D = $Head/Camera/Flashlight
@onready var _underwater_view: MeshInstance3D = $Head/Camera/UnderwaterView
@onready var _shape: CollisionShape3D = $Shape
@onready var _step_sound: AudioStreamPlayer = $StepSound
@onready var _land_sound: AudioStreamPlayer = $LandSound
@onready var _climb_sound: AudioStreamPlayer = $ClimbSound
@onready var _swim_sound: AudioStreamPlayer = $SwimSound
# Landing on a crate or barrel plays its knock instead, so the scene's own landing sound is kept here.
@onready var _land_stream := _land_sound.stream

const STEP_PROBE := 0.06 # how far ahead to look for the top of a step, in metres
const COYOTE_TIME := 0.12
const JUMP_BUFFER := 0.12
const STRIDE := 1.6
const CLIMB_STRIDE := 0.5
const SWIM_STRIDE := 1.4
# Deeper than this, from the feet up, the player swims instead of walking.
const SWIM_DEPTH := 1.2
# Floating at the surface, the feet are this far under it, so the eyes stay just above.
const FLOAT_DEPTH := 1.3
const DROWN_DAMAGE := 10.0
const DROWN_INTERVAL := 1.5
const ECHO_CHECK_INTERVAL := 0.25

var _body: CylinderShape3D
var _spawn: Transform3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _crouching := false
var _coyote := 0.0
var _jump_buffer := 0.0
var _fall_speed := 0.0
var _was_on_floor := true
var _floor_body: Object
var _step_distance := 0.0
var _ladders: Array[Ladder] = []
var _ladder_cooldown := 0.0
var _waters: Array[Water] = []
var _water_jump := 0.0
var _head_under := false
var _breath := 0.0
var _drown_timer := 0.0
var _echo_check := 0.0
var _floor_ray := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	Kit.player = self
	_spawn = global_transform
	# Each player gets its own copy of the body, so crouching does not change other instances.
	_body = _shape.shape.duplicate()
	_shape.shape = _body
	_set_body_height(stand_height)
	# Only ride along with level geometry such as lifts. Riding loose props
	# would drag a crate along under our feet and fling it away.
	platform_floor_layers = Layers.WORLD
	_breath = breath_time
	_floor_ray.exclude = [get_rid()]
	_floor_ray.collision_mask = collision_mask
	health.died.connect(_die)
	health.hurt.connect(view.kick)
	var hud := get_node_or_null(^"HUD") as PlayerHUD
	if hud:
		hud.follow(self)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	if Kit.player == self:
		Kit.player = null
	Kit.set_underwater(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"flashlight") and can_act():
		toggle_flashlight()


## Can the player move and use things right now?
func can_act() -> bool:
	return not input_locked and not is_dead


# ---------------------------------------------------------------------------
# Moving
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") if can_act() else Vector2.ZERO
	_update_crouch(delta)
	_ladder_cooldown = maxf(_ladder_cooldown - delta, 0.0)
	_water_jump = maxf(_water_jump - delta, 0.0)
	if is_on_ladder():
		_climb(input, delta)
	elif is_swimming():
		_swim(input, delta)
	else:
		_walk(input, delta)
	_update_breath(delta)
	_check_landing()
	_update_echo(delta)
	if global_position.y < fall_out_height:
		respawn()


func _walk(input: Vector2, delta: float) -> void:
	var wish := global_basis * Vector3(input.x, 0.0, input.y)
	wish = Vector3(wish.x, 0.0, wish.z).normalized() * minf(input.length(), 1.0)
	var speed := walk_speed
	if _crouching:
		speed = crouch_speed
	elif Input.is_action_pressed(&"sprint") and input.y < 0.0:
		speed = sprint_speed
	var wading := get_water_depth()
	if wading > 0.0:
		# Walking through water is slow, more so the deeper it is.
		speed *= lerpf(0.85, 0.55, clampf(wading / SWIM_DEPTH, 0.0, 1.0))

	var on_floor := is_on_floor()
	_coyote = COYOTE_TIME if on_floor else maxf(_coyote - delta, 0.0)
	_jump_buffer = JUMP_BUFFER if can_act() and Input.is_action_just_pressed(&"jump") else maxf(_jump_buffer - delta, 0.0)
	if _jump_buffer > 0.0 and _coyote > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote = 0.0
		on_floor = false
		_play_step(-4.0)
	elif not on_floor:
		velocity.y -= _gravity * delta

	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var acceleration := ground_acceleration if on_floor else air_acceleration if wish != Vector3.ZERO else 0.0
	flat = flat.move_toward(wish * speed, acceleration * speed * delta)
	velocity.x = flat.x
	velocity.z = flat.z

	if on_floor:
		_count_steps(delta)
	else:
		_fall_speed = maxf(-velocity.y, 0.0)
	if on_floor and _try_step_up(delta):
		return
	var height_before := global_position.y
	move_and_slide()
	if on_floor and is_on_floor():
		# Walking down a step snaps the body down; let the camera follow smoothly.
		var drop := height_before - global_position.y
		if drop > 0.08:
			view.ease_step(drop)
	_after_move(wish * speed)


func _count_steps(delta: float) -> void:
	var speed := Vector2(velocity.x, velocity.z).length()
	if speed < 1.0:
		return
	var before := floori(_step_distance / STRIDE)
	_step_distance += speed * delta
	if floori(_step_distance / STRIDE) != before:
		_play_step(-14.0 if _crouching else -6.0)


## How far along the current walk the player has come, for the view's bob.
func get_stride_phase() -> float:
	return _step_distance / STRIDE * PI


# A step splashes in shallow water and knocks on crates and barrels.
func _play_step(volume_db: float) -> void:
	if get_water_depth() > 0.1:
		_play(_swim_sound, volume_db)
		return
	var surface := _floor_surface()
	if surface and surface.impact_sound:
		_play(_land_sound, volume_db - 6.0, surface.impact_sound)
	else:
		_play(_step_sound, volume_db)


func _check_landing() -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and _fall_speed > 2.0:
		_land(_fall_speed)
	if on_floor:
		_fall_speed = 0.0
	_was_on_floor = on_floor


func _land(speed: float) -> void:
	view.dip(clampf(speed * 0.012, 0.0, 0.15))
	if speed > fall_damage_speed * 0.8:
		view.add_shake(0.35)
	var surface := _floor_surface()
	var knock := surface.impact_sound if surface and surface.impact_sound else _land_stream
	_play(_land_sound, linear_to_db(clampf(speed / 10.0, 0.2, 1.0)), knock)
	# Water deeper than the knees breaks the fall.
	if speed > fall_damage_speed and get_water_depth() < 0.6:
		Hit.deal(self, Hit.create((speed - fall_damage_speed) * 9.0, global_position, Vector3.DOWN))


func _floor_surface() -> Surface:
	return _floor_body.get(&"surface") as Surface if is_instance_valid(_floor_body) and &"surface" in _floor_body else null


func _after_move(wish_velocity: Vector3) -> void:
	var last_floor := _floor_body
	_floor_body = null
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider()
		if body and body.has_method(&"on_player_touch"):
			body.on_player_touch(self)
		if hit.get_normal().y > 0.7:
			_floor_body = body
			if body is RigidBody3D:
				_press_down(body, hit.get_position())
		# Never push what we stand on: touching its edge at foot level
		# would shove it out from under us.
		elif body is RigidBody3D and body != last_floor and body != hands.held:
			_push(body, hit, wish_velocity)
	# While snapped to the floor there is often no collision for it, so look straight down.
	if _floor_body == null and is_on_floor():
		_floor_ray.from = global_position + Vector3.UP * 0.1
		_floor_ray.to = global_position + Vector3.DOWN * 0.2
		var under := get_world_3d().direct_space_state.intersect_ray(_floor_ray)
		if not under.is_empty():
			_floor_body = under.collider
			if _floor_body is RigidBody3D:
				_press_down(_floor_body, under.position)


## What the player stands on, or null.
func get_platform() -> Object:
	return _floor_body


# Standing on a physics object presses it down with the player's weight,
# so seesaws tip and floating things sink a little.
func _press_down(body: RigidBody3D, at: Vector3) -> void:
	if body == hands.held:
		return
	var step := get_physics_process_delta_time()
	body.apply_impulse(Vector3.DOWN * weight * _gravity * step, at - body.global_position)
	# Walking on a loose crate drags it along by friction. Hold it back so it stays
	# under our feet. Something hinged, like a seesaw plank, may swing freely.
	if body.get_parent() is Seesaw:
		return
	var hold := minf(1.0, 15.0 * step)
	body.linear_velocity -= Vector3(body.linear_velocity.x, 0.0, body.linear_velocity.z) * hold
	body.angular_velocity -= Vector3(body.angular_velocity.x, 0.0, body.angular_velocity.z) * hold


# Walking into a physics object pushes it along at walking speed.
# The force is limited, so heavy things move slowly or not at all.
func _push(body: RigidBody3D, hit: KinematicCollision3D, wish_velocity: Vector3) -> void:
	var direction := -hit.get_normal()
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		return
	direction = direction.normalized()
	var wanted := wish_velocity.dot(direction) - body.linear_velocity.dot(direction)
	if wanted <= 0.0:
		return
	var impulse := minf(wanted * body.mass, 1600.0 * push_strength * get_physics_process_delta_time())
	var offset := hit.get_position() - body.global_position
	offset.y = 0.0 # push level, so tall things slide instead of tipping over at once
	body.apply_impulse(direction * impulse, offset)


# Walks up small steps without jumping.
func _try_step_up(delta: float) -> bool:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() < 0.1:
		return false
	# Look at least a few centimetres ahead: pressed against a riser, the speed left after sliding
	# is too small to reach past the edge, and the body would stay stuck in front of the step.
	var motion := flat * delta
	if motion.length() < STEP_PROBE:
		motion = flat.normalized() * STEP_PROBE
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
	if not test_move(moved, -up, hit) or hit.get_normal().angle_to(Vector3.UP) > floor_max_angle:
		return false
	moved = moved.translated(hit.get_travel())
	var rise := moved.origin.y - start.origin.y
	if rise < 0.001:
		return false # nothing to climb onto
	global_transform = moved
	view.ease_step(-rise)
	# Snap onto the new floor so is_on_floor() stays true.
	var keep := velocity
	velocity = Vector3.DOWN * 0.5
	move_and_slide()
	velocity = Vector3(keep.x, 0.0, keep.z)
	return true


# ---------------------------------------------------------------------------
# Crouching
# ---------------------------------------------------------------------------

func _update_crouch(delta: float) -> void:
	var want := can_act() and Input.is_action_pressed(&"crouch")
	var in_air := not is_on_floor() and not is_on_ladder()
	if not want and _crouching:
		# In the air the legs come back down; on the ground the head goes back up.
		var room := stand_height - _body.height + 0.05
		var legs_blocked := test_move(global_transform, Vector3.DOWN * room)
		if _head_blocked() and (not in_air or legs_blocked):
			want = true
	_crouching = want
	var target := crouch_height if _crouching else stand_height
	if is_equal_approx(_body.height, target):
		return
	var old := _body.height
	_set_body_height(move_toward(old, target, delta * (12.0 if in_air else 6.0)))
	if in_air:
		# Crouching in the air pulls the legs up instead of lowering the head,
		# so a crouch jump reaches higher ledges.
		var change := old - _body.height
		if change > 0.0 or not test_move(global_transform, Vector3.DOWN * -change):
			global_position.y += change


func _set_body_height(height: float) -> void:
	_body.height = height
	_shape.position.y = height * 0.5


func _head_blocked() -> bool:
	return test_move(global_transform, Vector3.UP * (stand_height - _body.height + 0.05))


func is_crouching() -> bool:
	return _crouching


## The height of the eyes above the feet right now.
func get_eye_height() -> float:
	return _body.height - 0.15


# ---------------------------------------------------------------------------
# Ladders
# ---------------------------------------------------------------------------

func is_on_ladder() -> bool:
	return not _ladders.is_empty() and _ladder_cooldown <= 0.0


func enter_ladder(ladder: Ladder) -> void:
	if ladder not in _ladders:
		_ladders.append(ladder)


func exit_ladder(ladder: Ladder) -> void:
	_ladders.erase(ladder)
	if _ladders.is_empty() and velocity.y > 0.0:
		velocity.y = maxf(velocity.y, 1.5) # a small pop so we land on the ledge at the top


func _climb(input: Vector2, delta: float) -> void:
	var ladder: Ladder = _ladders.back()
	var forward := -input.y
	# Looking down while pressing forward climbs down, like most PC shooters.
	var vertical := forward * ladder.climb_speed * (-1.0 if view.pitch < deg_to_rad(-35.0) else 1.0)
	var facing := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z).normalized()
	var flat := facing * forward * walk_speed * 0.5 + global_basis.x * input.x * ladder.climb_speed * 0.7
	if vertical < 0.0:
		# Going down keeps you on the ladder: stepping onto it from the top and looking down
		# would otherwise carry you straight off the far side of it.
		var away := ladder.get_jump_off_direction()
		flat -= away * maxf(flat.dot(away), 0.0)
	if is_on_floor() and vertical <= 0.0:
		# Standing at the bottom: walk normally, to step away or walk past.
		vertical = 0.0
		flat = global_basis * Vector3(input.x, 0.0, input.y) * walk_speed
		flat.y = 0.0
	velocity = Vector3(flat.x, vertical, flat.z)
	if absf(vertical) > 0.1:
		var before := floori(_step_distance / CLIMB_STRIDE)
		_step_distance += absf(vertical) * delta
		if floori(_step_distance / CLIMB_STRIDE) != before:
			_play(_climb_sound, -10.0)
	if can_act() and Input.is_action_just_pressed(&"jump"):
		velocity = ladder.get_jump_off_direction() * 4.0 + Vector3.UP * 2.5
		_ladder_cooldown = 0.35
	move_and_slide()
	_after_move(flat)


# ---------------------------------------------------------------------------
# Water
# ---------------------------------------------------------------------------

func enter_water(water: Water) -> void:
	if water not in _waters:
		_waters.append(water)


func exit_water(water: Water) -> void:
	_waters.erase(water)


## How deep the water is around the player, from the feet up. 0 when dry.
func get_water_depth() -> float:
	var deepest := 0.0
	var feet := global_position + Vector3.UP * 0.02
	for water in _waters:
		if water.is_point_under(feet):
			deepest = maxf(deepest, water.get_surface_y() - global_position.y)
	return deepest


func is_swimming() -> bool:
	return _water_jump <= 0.0 and get_water_depth() > SWIM_DEPTH


func is_head_under_water() -> bool:
	return _head_under


func _swim(input: Vector2, delta: float) -> void:
	var float_y := global_position.y + get_water_depth() - FLOAT_DEPTH
	var at_surface := global_position.y > float_y - 0.25
	# Swim where you look: look down and press forward to dive.
	var wish := view.global_basis * Vector3(input.x, 0.0, input.y)
	wish = wish.normalized() * minf(input.length(), 1.0)
	var target := wish * swim_speed
	if can_act() and Input.is_action_pressed(&"jump"):
		target.y = swim_speed
	elif can_act() and Input.is_action_pressed(&"crouch"):
		target.y = -swim_speed
	elif input == Vector2.ZERO:
		# Doing nothing: drift up slowly and float at the surface.
		target.y = clampf((float_y - global_position.y) * 1.5, -0.8, 0.8)
	if at_surface and target.y > 0.0:
		target.y = minf(target.y, (float_y - global_position.y) * 4.0)
	if at_surface and can_act() and Input.is_action_just_pressed(&"jump"):
		# Climb out of the water, onto the edge of a pool.
		var facing := Vector3(-global_basis.z.x, 0.0, -global_basis.z.z).normalized()
		velocity = facing * 1.5 + Vector3.UP * jump_velocity * 1.25
		_water_jump = 0.5
		_play(_swim_sound, -6.0)
	else:
		velocity = velocity.lerp(target, 1.0 - exp(-4.0 * delta))
	_fall_speed = 0.0
	if Vector2(velocity.x, velocity.z).length() > 0.8:
		var before := floori(_step_distance / SWIM_STRIDE)
		_step_distance += velocity.length() * delta
		if floori(_step_distance / SWIM_STRIDE) != before:
			_play(_swim_sound, -12.0)
	move_and_slide()
	_after_move(wish * swim_speed)


# Holding your breath: after breath_time seconds under water the player starts to drown.
func _update_breath(delta: float) -> void:
	var eye_water: Water = null
	var eyes := view.camera.global_position
	for water in _waters:
		if water.is_point_under(eyes):
			eye_water = water
			break
	var under := eye_water != null
	if under != _head_under:
		_head_under = under
		_show_underwater(eye_water)
		Kit.set_underwater(under)
		underwater_changed.emit(under)
	var before := _breath
	if under and not is_dead:
		_breath = maxf(_breath - delta, 0.0)
		if _breath <= 0.0:
			_drown_timer -= delta
			if _drown_timer <= 0.0:
				_drown_timer = DROWN_INTERVAL
				Hit.deal(self, Hit.create(DROWN_DAMAGE, global_position))
	else:
		_breath = minf(_breath + delta * 5.0, breath_time)
		_drown_timer = 0.0
	if _breath != before:
		breath_changed.emit(_breath / maxf(breath_time, 0.01))


# Hazes the view in the water's own colour while the eyes are under it.
func _show_underwater(water: Water) -> void:
	_underwater_view.visible = water != null
	if water:
		var material := _underwater_view.get_active_material(0) as ShaderMaterial
		material.set_shader_parameter(&"water_color", water.color)
		material.set_shader_parameter(&"clarity", water.clarity)
		material.set_shader_parameter(&"surface_y", water.get_surface_y())


# Indoors, the player's own steps echo a little, like everything else in the room.
func _update_echo(delta: float) -> void:
	_echo_check -= delta
	if _echo_check > 0.0:
		return
	_echo_check = ECHO_CHECK_INTERVAL
	var bus := &"RoomNear" if IndoorArea.echo_at(get_tree(), global_position + Vector3.UP) > 0.0 else &"Master"
	for sound: AudioStreamPlayer in [_step_sound, _land_sound, _climb_sound, _swim_sound, hands.sound]:
		sound.bus = bus


func _play(sound: AudioStreamPlayer, volume_db: float, stream: AudioStream = null) -> void:
	if stream:
		sound.stream = stream
	elif sound.stream == null:
		return
	sound.volume_db = volume_db
	sound.pitch_scale = randf_range(0.92, 1.08)
	sound.play()


# ---------------------------------------------------------------------------
# Flashlight
# ---------------------------------------------------------------------------

## Turns the flashlight on or off.
func toggle_flashlight() -> void:
	set_flashlight(not flashlight.visible)


func set_flashlight(on: bool) -> void:
	if flashlight.visible != on:
		flashlight.visible = on
		$Head/Camera/Flashlight/Sound.play()


# ---------------------------------------------------------------------------
# Life and death
# ---------------------------------------------------------------------------

## Pushes the player, for example away from an explosion.
func knock_back(push: Vector3) -> void:
	velocity += push


## Sets where the player comes back after dying or falling out of the level.
func set_spawn(spawn: Transform3D) -> void:
	_spawn = spawn


## Moves the player back to the spawn point with full health.
func respawn() -> void:
	hands.drop()
	global_transform = _spawn
	velocity = Vector3.ZERO
	view.reset()
	is_dead = false
	_breath = breath_time
	_water_jump = 0.0
	_fall_speed = 0.0
	_was_on_floor = true
	health.restore()
	breath_changed.emit(1.0)
	respawned.emit()


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	hands.drop()
	died.emit()
	await view.fall_over()
	if Kit.hud:
		await Kit.hud.fade(true, 1.0)
	await get_tree().create_timer(0.6, false).timeout
	respawn()
	if Kit.hud:
		Kit.hud.fade(false, 0.8)
