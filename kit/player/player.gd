@icon("res://kit/icons/player.svg")
class_name Player
extends CharacterBody3D
## 第一人称玩家。把 res://kit/player/player.tscn 拖进关卡就能直接玩。
##
## 玩家可以走、跑、跳、蹲，能走上小台阶，能爬梯子。
## 看着按钮、门之类的东西按 E 就能使用；看着轻的物理道具按 E 能拿起来，
## 拿着时按左键扔出去，再按 E 放下。不拿东西时按左键可以推一下物体。
## 走路撞到物理道具时会把它推开。玩家有生命值，被炸、被重物砸、从高处摔下都会受伤，
## 死掉或掉出地图后会回到出生点。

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
## 最大生命值。
@export var max_health := 100.0
## 落地速度超过这个值（米/秒）就会摔伤。默认大约相当于从 6 米高的地方跳下来。
@export var fall_damage_speed := 11.0
## 在水下能憋气几秒，超过以后开始掉血。
@export var air_time := 15.0
## 游泳的速度。
@export var swim_speed := 3.2
## 为 true 时按 F 可以开关手电筒。
@export var has_flashlight := true

@export_group("Hands")
## 最远能在多远的地方使用或拿起东西（米）。
@export var reach := 2.5
## 能拿起的最大质量（千克）。更重的东西只能推。
@export var max_carry_mass := 30.0
## 扔东西的速度（米/秒）。越重的东西扔得越慢、越近。
@export var throw_speed := 12.0
## 空手按左键推物体的力度。
@export var shove_force := 6.0
## 空手按左键敲东西造成的伤害。可破坏的箱子、木板、玻璃会被敲碎。
@export var shove_damage := 10.0
## 走路撞到物体时推它的力气。1 大约能慢慢推动 150 千克的东西。
@export var push_strength := 1.0
## 玩家的体重（千克）。站在物理物体上时会用这个重量往下压它，比如让跷跷板倾斜。
@export var weight := 70.0

@export_group("Feel")
## 走路时视角上下轻微晃动的幅度。0 是完全不晃。
@export_range(0.0, 2.0) var view_bob := 1.0
## 勾选后，离爆炸很近时声音会闷住几秒再慢慢恢复，像耳朵被震到一样。
@export var explosions_muffle_hearing := true
@export_group("Sounds")
## 脚步声。走路时会轮流随机播放。
@export var footstep_sounds: Array[AudioStream] = [
	preload("res://kit/sounds/step1.wav"), preload("res://kit/sounds/step2.wav"),
	preload("res://kit/sounds/step3.wav"), preload("res://kit/sounds/step4.wav"),
]
## 落地声。
@export var land_sound: AudioStream = preload("res://kit/sounds/land.wav")
## 爬梯子时的声音。
@export var ladder_sound: AudioStream = preload("res://kit/sounds/ladder.wav")
## 拿起东西时的声音。
@export var pick_up_sound: AudioStream = preload("res://kit/sounds/pickup.wav")
## 扔出东西时的声音。
@export var throw_sound: AudioStream = preload("res://kit/sounds/throw.wav")
## 按 E 时面前没有能用、能拿的东西，就发出这个声音。
@export var use_nothing_sound: AudioStream = preload("res://kit/sounds/use_nothing.wav")
## 游泳划水的声音。
@export var swim_sound: AudioStream = preload("res://kit/sounds/swim.wav")
## 开关手电筒时的声音。
@export var flashlight_sound: AudioStream = preload("res://kit/sounds/flashlight.wav")
## 受伤时的声音。
@export var hurt_sound: AudioStream = preload("res://kit/sounds/hurt.wav")

## 当前生命值。
var health := 100.0

## 为 true 时玩家不能移动、转视角和使用东西。演出里的“锁定玩家”步骤会用到它。
var input_locked := false

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var hud: PlayerHUD = $HUD
@onready var _collision: CollisionShape3D = $CollisionShape3D

var _body_shape: CylinderShape3D
var _pitch := 0.0
var _crouching := false
var _stun := 0.0 # seconds of muffled hearing left after a blast
var _head_offset := 0.0 # smooths the camera when stepping up or down stairs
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

var _dead := false
var _coyote_time := 0.0 # still allowed to jump a moment after walking off a ledge
var _jump_buffer := 0.0 # a jump pressed just before landing still counts
var _air_fall_speed := 0.0
var _was_on_floor := true
var _step_distance := 0.0
var _ladder_distance := 0.0
var _bob_amount := 0.0
var _land_dip := 0.0
var _shake := 0.0
var _shake_time := 0.0
var _punch := Vector2.ZERO # pitch and roll kick when hurt
var _step_audio: AudioStreamPlayer
var _hands_audio: AudioStreamPlayer
var _echo_check := 0.0
var _waters: Array[Node] = []
var _air := 15.0
var _drown_timer := 0.0
var _water_jump := 0.0 # a short time after jumping out of the water, normal gravity applies
var _swim_distance := 0.0
var _head_under := false
var _flashlight: SpotLight3D
var _shove_wait := 0.0 # short pause between two shoves

const COYOTE_TIME := 0.12
const SHOVE_PAUSE := 0.35
const _SHOVE_MISS_SOUND := preload("res://kit/sounds/impact.wav")
const JUMP_BUFFER := 0.12
const STRIDE := 1.6
# Deeper than this (from the feet up) the player swims instead of walking.
const SWIM_DEPTH := 1.2
# When floating at the surface, the feet are this far below it, so the eyes stay just above the water.
const FLOAT_DEPTH := 1.3


func _ready() -> void:
	add_to_group("player")
	_spawn_transform = global_transform
	# A flat-bottomed cylinder walks up steps cleanly and does not slide off edges.
	# Each player gets its own copy so crouching does not change other instances.
	_body_shape = _collision.shape.duplicate()
	_collision.shape = _body_shape
	_set_body_height(stand_height)
	# Only ride along with level geometry such as lifts. Riding loose props
	# would drag a crate along under our feet and fling it away.
	platform_floor_layers = KitUtil.LAYER_WORLD
	health = max_health
	_air = air_time
	_step_audio = AudioStreamPlayer.new()
	_step_audio.max_polyphony = 2
	add_child(_step_audio, false, INTERNAL_MODE_BACK)
	_hands_audio = AudioStreamPlayer.new()
	add_child(_hands_audio, false, INTERNAL_MODE_BACK)
	_flashlight = SpotLight3D.new()
	_flashlight.name = "Flashlight"
	_flashlight.light_color = Color(1.0, 0.95, 0.85)
	_flashlight.light_energy = 1.2
	_flashlight.spot_range = 20.0
	_flashlight.spot_angle = 26.0
	_flashlight.spot_attenuation = 0.6
	_flashlight.spot_angle_attenuation = 2.5 # soft edge
	_flashlight.shadow_enabled = true
	_flashlight.shadow_bias = 0.25
	_flashlight.shadow_normal_bias = 2.0
	_flashlight.position = Vector3(0.15, -0.1, 0.0) # a little to the side, so shadows show
	_flashlight.visible = false
	camera.add_child(_flashlight, false, INTERNAL_MODE_BACK)
	if hud:
		hud.set_health(health, max_health)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and hud == null:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return
	if not _can_act():
		return

	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var yaw := -motion.relative.x * mouse_sensitivity
		var pitch := -motion.relative.y * mouse_sensitivity * (-1.0 if invert_y else 1.0)
		rotate_y(deg_to_rad(yaw))
		_set_pitch(_pitch + deg_to_rad(pitch))
	elif event.is_action_pressed("interact"):
		_use()
	elif event.is_action_pressed("flashlight"):
		toggle_flashlight()
	elif event.is_action_pressed("turn_held") and _held:
		turn_held(45.0)
	elif event.is_action_pressed("turn_held_back") and _held:
		turn_held(-45.0)
	elif event.is_action_pressed("primary"):
		if _held:
			_throw()
		else:
			_shove()


## 开关手电筒。也可以在演出里用 StepCall 调用。
func toggle_flashlight() -> void:
	if not has_flashlight or _flashlight == null:
		return
	set_flashlight(not _flashlight.visible)


## 打开或关闭手电筒。
func set_flashlight(on: bool) -> void:
	if _flashlight == null or _flashlight.visible == (on and has_flashlight):
		return
	_flashlight.visible = on and has_flashlight
	_play_hands(flashlight_sound, -6.0)


## 让玩家拿到手电筒。适合在剧情里捡到手电筒时用 StepCall 调用。
func give_flashlight() -> void:
	has_flashlight = true


func is_flashlight_on() -> bool:
	return _flashlight != null and _flashlight.visible


func _can_act() -> bool:
	return not input_locked and not _dead


func _set_pitch(value: float) -> void:
	_pitch = clampf(value, deg_to_rad(-89.0), deg_to_rad(89.0))
	head.rotation.x = _pitch


# ---------------------------------------------------------------------------
# Movement
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if _can_act():
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	_update_crouch(delta)
	_ladder_cooldown = maxf(_ladder_cooldown - delta, 0.0)
	_shove_wait = maxf(_shove_wait - delta, 0.0)

	_water_jump = maxf(_water_jump - delta, 0.0)
	if is_on_ladder():
		_ladder_move(input)
	elif is_swimming():
		_swim_move(input, delta)
	else:
		_walk_move(input, delta)
	_update_air(delta)

	_update_held()
	_update_released()
	_check_landing()

	if global_position.y < fall_respawn_height:
		respawn()


func _process(delta: float) -> void:
	_head_offset = move_toward(_head_offset, 0.0, delta * maxf(3.0, absf(_head_offset) * 14.0))
	_land_dip = move_toward(_land_dip, 0.0, delta * 0.6)
	# View bob follows the footsteps: one dip per step, and a small sway left and right.
	var moving := is_on_floor() and not is_on_ladder() and Vector2(velocity.x, velocity.z).length() > 1.0
	_bob_amount = move_toward(_bob_amount, 1.0 if moving else 0.0, delta * 4.0)
	var phase := _step_distance / STRIDE * PI
	var bob := view_bob * _bob_amount * minf(Vector2(velocity.x, velocity.z).length() / walk_speed, 1.5)
	head.position.y = _body_shape.height - 0.15 + _head_offset - _land_dip - absf(sin(phase)) * 0.035 * bob
	head.position.x = sin(phase) * 0.02 * bob
	_update_shake(delta)
	_update_prompt()
	_update_room_echo(delta)


# Indoors, the player's own steps and hands echo a little, like everything else in the room.
func _update_room_echo(delta: float) -> void:
	_echo_check -= delta
	if _echo_check > 0.0:
		return
	_echo_check = 0.25
	var echo := IndoorArea.echo_at(get_tree(), global_position + Vector3.UP)
	var bus: StringName = IndoorArea.NEAR_BUS if echo > 0.0 and AudioServer.get_bus_index(IndoorArea.NEAR_BUS) != -1 else &"Master"
	_step_audio.bus = bus
	_hands_audio.bus = bus


## Shakes the view, for example after a nearby explosion. amount goes from 0 to 1.
func add_shake(amount: float) -> void:
	_shake = clampf(_shake + amount, 0.0, 1.0)


## Keeps the view shaking at least this hard (0 to 1). Call it every frame for a long rumble.
func shake_at_least(amount: float) -> void:
	_shake = maxf(_shake, clampf(amount, 0.0, 1.0))


func _update_shake(delta: float) -> void:
	_shake = move_toward(_shake, 0.0, delta * 1.2)
	_shake_time += delta
	var strength := _shake * _shake * 0.05
	var t := _shake_time * 30.0
	_punch = _punch.lerp(Vector2.ZERO, minf(1.0, delta * 7.0))
	camera.rotation = Vector3(sin(t * 1.1), sin(t * 1.7 + 1.0), sin(t * 0.9 + 2.0) * 0.5) * strength \
			+ Vector3(_punch.x, 0.0, _punch.y)


func _walk_move(input: Vector2, delta: float) -> void:
	var wish_dir := (global_basis * Vector3(input.x, 0.0, input.y))
	wish_dir.y = 0.0
	wish_dir = wish_dir.normalized() * minf(input.length(), 1.0)

	var speed := walk_speed
	if _crouching:
		speed = crouch_speed
	elif Input.is_action_pressed("sprint") and input.y < 0.0 and _can_act():
		speed = sprint_speed
	var wading := get_water_depth()
	if wading > 0.0:
		# Walking through water is slow, more so the deeper it is.
		speed *= lerpf(0.85, 0.55, clampf(wading / SWIM_DEPTH, 0.0, 1.0))

	var on_floor := is_on_floor()
	_coyote_time = COYOTE_TIME if on_floor else maxf(_coyote_time - delta, 0.0)
	if Input.is_action_just_pressed("jump") and _can_act():
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if _jump_buffer > 0.0 and _coyote_time > 0.0:
		velocity.y = jump_velocity
		_jump_buffer = 0.0
		_coyote_time = 0.0
		on_floor = false
		_play_step(-4.0)
	elif not on_floor:
		velocity.y -= _gravity * delta

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if on_floor:
		horizontal = horizontal.move_toward(wish_dir * speed, ground_acceleration * speed * delta)
	elif wish_dir != Vector3.ZERO:
		# In the air we keep our momentum and only steer a little.
		horizontal = horizontal.move_toward(wish_dir * speed, air_acceleration * speed * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if on_floor:
		_update_footsteps(delta)
	else:
		_air_fall_speed = maxf(-velocity.y, 0.0)
	if on_floor and _try_step_up(delta):
		return
	var height_before := global_position.y
	move_and_slide()
	if on_floor and is_on_floor():
		# Walking down a step snaps the body down; let the camera follow smoothly.
		var drop := height_before - global_position.y
		if drop > 0.08:
			_head_offset = minf(_head_offset + drop, step_height)
	_after_move(wish_dir * speed)


func _update_footsteps(delta: float) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if horizontal_speed < 1.0:
		return
	var before := floori(_step_distance / STRIDE)
	_step_distance += horizontal_speed * delta
	if floori(_step_distance / STRIDE) != before:
		_play_step(-14.0 if _crouching else -6.0)


func _play_step(volume_db: float) -> void:
	var stream := _step_sound()
	if stream == null or _step_audio == null:
		return
	if not stream in footstep_sounds:
		volume_db -= 6.0 # splashes and knocks are louder than a plain step
	_step_audio.stream = stream
	_step_audio.volume_db = volume_db
	_step_audio.pitch_scale = randf_range(0.92, 1.08)
	_step_audio.play()


# Steps splash in shallow water and knock on crates and barrels.
func _step_sound() -> AudioStream:
	if swim_sound and get_water_depth() > 0.1:
		return swim_sound
	if is_instance_valid(_floor_body):
		var mat = _material_of(_floor_body)
		if mat != null:
			return KitDebris.impact_sound(mat)
	if footstep_sounds.is_empty():
		return null
	return footstep_sounds.pick_random()


func _check_landing() -> void:
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		_on_landed(_air_fall_speed)
	if on_floor:
		_air_fall_speed = 0.0
	_was_on_floor = on_floor


func _on_landed(speed: float) -> void:
	if speed < 2.0:
		return
	_land_dip = clampf(speed * 0.012, 0.0, 0.15)
	if speed > fall_damage_speed * 0.8:
		add_shake(0.35)
	var stream := land_sound
	if is_instance_valid(_floor_body) and _material_of(_floor_body) != null:
		stream = KitDebris.impact_sound(_material_of(_floor_body)) # landing on a crate thumps like wood
	if stream and _step_audio:
		_step_audio.stream = stream
		_step_audio.volume_db = linear_to_db(clampf(speed / 10.0, 0.2, 1.0))
		_step_audio.pitch_scale = randf_range(0.95, 1.05)
		_step_audio.play()
	# Water deeper than the knees breaks the fall.
	if speed > fall_damage_speed and get_water_depth() < 0.6:
		apply_damage((speed - fall_damage_speed) * 9.0, global_position, Vector3.DOWN, false)


func _after_move(wish_velocity: Vector3) -> void:
	var last_floor := _floor_body
	_floor_body = null
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider()
		if body and body.has_method("on_player_touch"):
			body.on_player_touch(self)
		if hit.get_normal().y > 0.7:
			_floor_body = body
			if body is RigidBody3D and body != _held:
				_press_down(body, hit.get_position())
			continue
		# Never push what we stand on: touching its edge at foot level would
		# shove it out from under us.
		if body == last_floor:
			continue
		if body is RigidBody3D and body != _held:
			_push_body(body, hit, wish_velocity)
	# While snapped to the floor there is often no collision reported for it,
	# so look straight down to find what we stand on.
	if _floor_body == null and is_on_floor():
		var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1,
				global_position + Vector3.DOWN * 0.2, collision_mask, [get_rid()])
		var under := get_world_3d().direct_space_state.intersect_ray(query)
		if not under.is_empty():
			_floor_body = under.collider
			if _floor_body is RigidBody3D and _floor_body != _held:
				_press_down(_floor_body, under.position)


# Standing on a physics object presses it down with the player's weight,
# so seesaws tip and floating things sink a little.
func _press_down(body: RigidBody3D, at: Vector3) -> void:
	if weight <= 0.0:
		return
	var step := get_physics_process_delta_time()
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	body.apply_impulse(Vector3.DOWN * weight * gravity * step, at - body.global_position)
	# Walking on it drags it along by friction. Hold it back so crates
	# stay put under our feet instead of sliding away.
	if body.has_meta("kit_hinged"):
		return
	var hold := minf(1.0, 15.0 * step)
	body.linear_velocity -= Vector3(body.linear_velocity.x, 0.0, body.linear_velocity.z) * hold
	body.angular_velocity -= Vector3(body.angular_velocity.x, 0.0, body.angular_velocity.z) * hold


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
	var want := Input.is_action_pressed("crouch") and _can_act()
	var in_air := not is_on_floor() and not is_on_ladder()
	if not want and _crouching:
		# In the air the legs come back down, on the ground the head goes back up.
		var room := stand_height - _body_shape.height + 0.05
		var blocked := test_move(global_transform, Vector3.DOWN * room) if in_air else _blocked_above()
		if blocked and (not in_air or _blocked_above()):
			want = true
	_crouching = want
	var target := crouch_height if _crouching else stand_height
	if is_equal_approx(_body_shape.height, target):
		return
	var old_height := _body_shape.height
	_set_body_height(move_toward(old_height, target, delta * (12.0 if in_air else 6.0)))
	if in_air:
		# Crouching in the air pulls the legs up instead of lowering the head,
		# so a crouch jump reaches higher ledges.
		var change := old_height - _body_shape.height
		if change > 0.0 or not test_move(global_transform, Vector3.DOWN * -change):
			global_position.y += change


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

# ---------------------------------------------------------------------------
# Water
# ---------------------------------------------------------------------------

func enter_water(water: Node) -> void:
	if water not in _waters:
		_waters.append(water)


func exit_water(water: Node) -> void:
	_waters.erase(water)


## How deep the water is around the player, measured from the feet. 0 when dry.
func get_water_depth() -> float:
	var deepest := 0.0
	var feet := global_position + Vector3.UP * 0.02
	for water in _waters:
		if is_instance_valid(water) and water.is_point_under(feet):
			deepest = maxf(deepest, water.get_surface_y() - global_position.y)
	return deepest


func is_swimming() -> bool:
	return _water_jump <= 0.0 and get_water_depth() > SWIM_DEPTH


## Is the player's head under water right now?
func is_head_under_water() -> bool:
	return _head_under


# Under water every sound is dull, as if heard through the water.
# Under water, or for a few seconds after a blast, everything sounds dull.
func _update_muffle() -> void:
	var cutoff := 20000.0
	if _head_under:
		cutoff = 700.0
	if _stun > 0.0:
		# Fully muffled at first, then hearing comes back over the last 1.5 seconds.
		var k := clampf(_stun / 1.5, 0.0, 1.0)
		cutoff = minf(cutoff, 400.0 * pow(20000.0 / 400.0, 1.0 - k))
	_set_muffled(cutoff < 19000.0, cutoff)


func _set_muffled(on: bool, cutoff := 700.0) -> void:
	var bus := AudioServer.get_bus_index("Master")
	var index := -1
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i).resource_name == "Underwater":
			index = i
	if index == -1:
		if not on:
			return
		var filter := AudioEffectLowPassFilter.new()
		filter.resource_name = "Underwater"
		index = AudioServer.get_bus_effect_count(bus)
		AudioServer.add_bus_effect(bus, filter, index)
	(AudioServer.get_bus_effect(bus, index) as AudioEffectLowPassFilter).cutoff_hz = cutoff
	AudioServer.set_bus_effect_enabled(bus, index, on)


func _exit_tree() -> void:
	if _head_under or _stun > 0.0:
		_set_muffled(false)


func _swim_move(input: Vector2, delta: float) -> void:
	var surface := global_position.y + get_water_depth()
	var float_y := surface - FLOAT_DEPTH
	var at_surface := global_position.y > float_y - 0.25
	# Swim where you look: look down and press forward to dive.
	var wish := head.global_basis * Vector3(input.x, 0.0, input.y)
	wish = wish.normalized() * minf(input.length(), 1.0)
	var target := wish * swim_speed
	if _can_act() and Input.is_action_pressed("jump"):
		target.y = swim_speed
	elif _can_act() and Input.is_action_pressed("crouch"):
		target.y = -swim_speed
	elif input == Vector2.ZERO:
		# Doing nothing: slowly drift up and float at the surface.
		target.y = clampf((float_y - global_position.y) * 1.5, -0.8, 0.8)
	if at_surface and target.y > 0.0:
		target.y = minf(target.y, (float_y - global_position.y) * 4.0)
	if at_surface and _can_act() and Input.is_action_just_pressed("jump"):
		# Jump out of the water, for example onto the edge of a pool.
		var forward := -global_basis.z
		forward.y = 0.0
		velocity = forward.normalized() * 1.5 + Vector3.UP * jump_velocity * 1.25
		_water_jump = 0.5
		_play_swim(-6.0)
	else:
		velocity = velocity.lerp(target, 1.0 - exp(-4.0 * delta))
	_air_fall_speed = 0.0
	if Vector3(velocity.x, 0.0, velocity.z).length() > 0.8:
		var before := floori(_swim_distance / 1.4)
		_swim_distance += velocity.length() * delta
		if floori(_swim_distance / 1.4) != before:
			_play_swim(-12.0)
	move_and_slide()
	_after_move(wish * swim_speed)


func _play_swim(volume_db: float) -> void:
	if swim_sound == null or _step_audio == null:
		return
	_step_audio.stream = swim_sound
	_step_audio.volume_db = volume_db
	_step_audio.pitch_scale = randf_range(0.85, 1.1)
	_step_audio.play()


# Holding your breath: after air_time seconds under water the player starts to drown.
func _update_air(delta: float) -> void:
	var was_under := _head_under
	_head_under = false
	var eyes := camera.global_position
	for water in _waters:
		if is_instance_valid(water) and water.is_point_under(eyes):
			_head_under = true
			break
	if _head_under != was_under or _stun > 0.0:
		_stun = maxf(_stun - delta, 0.0)
		_update_muffle()
	if _head_under and not _dead:
		_air -= delta
		if _air <= 0.0:
			_drown_timer -= delta
			if _drown_timer <= 0.0:
				_drown_timer = 1.5
				apply_damage(10.0, global_position, Vector3.ZERO, false)
	else:
		_air = minf(_air + delta * 5.0, air_time)
		_drown_timer = 0.0
	if hud:
		hud.set_underwater(_head_under)
		hud.set_air(_air / maxf(air_time, 0.01))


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

	if absf(vertical) > 0.1:
		var before := floori(_ladder_distance / 0.5)
		_ladder_distance += absf(vertical) * get_physics_process_delta_time()
		if floori(_ladder_distance / 0.5) != before and ladder_sound:
			_step_audio.stream = ladder_sound
			_step_audio.volume_db = -10.0
			_step_audio.pitch_scale = randf_range(0.9, 1.1)
			_step_audio.play()

	if Input.is_action_just_pressed("jump") and _can_act():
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
	if rb.get("can_pick_up") == false or rb.get_meta("can_pick_up", true) == false:
		return false
	return rb != _floor_body


func _only_pushable(body: Node) -> bool:
	return body is RigidBody3D and not body.freeze and not can_carry(body) and body != _floor_body \
			and body.get_meta("can_pick_up", true) != false


## The object the player is carrying, or null.
func get_held() -> RigidBody3D:
	return _held


## True while the player carries something.
func is_holding() -> bool:
	return _held != null


func _use() -> void:
	if _held:
		drop()
		return
	var hit := get_aim()
	if hit.is_empty():
		_play_hands(use_nothing_sound, -14.0)
		return
	var usable := find_usable(hit.collider)
	if usable:
		if not usable.has_method("can_interact") or usable.can_interact(self):
			usable.interact(self)
		else:
			_play_hands(use_nothing_sound, -14.0)
		return
	if can_carry(hit.collider):
		pick_up(hit.collider)
	else:
		_play_hands(use_nothing_sound, -14.0)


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
	_play_hands(pick_up_sound, -8.0)
	if body.has_method("on_picked_up"):
		body.on_picked_up(self)


## Turns the held object around the up axis, in degrees.
func turn_held(degrees: float) -> void:
	if _held == null:
		return
	_held_relative_basis = (Basis(Vector3.UP, deg_to_rad(degrees)) * _held_relative_basis).orthonormalized()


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
	# Light things fly at full speed, heavy things are slower.
	var speed := throw_speed * clampf(sqrt(5.0 / maxf(body.mass, 0.1)), 0.35, 1.0)
	body.linear_velocity = velocity * 0.5 + dir * speed
	body.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
	_play_hands(throw_sound, -6.0)


func _play_hands(sound: AudioStream, volume_db: float) -> void:
	if sound == null or _hands_audio == null:
		return
	_hands_audio.stream = sound
	_hands_audio.volume_db = volume_db
	_hands_audio.pitch_scale = randf_range(0.95, 1.05)
	_hands_audio.play()


func _shove() -> void:
	if _shove_wait > 0.0 or not _can_act():
		return
	var hit := get_aim()
	if hit.is_empty():
		return
	_shove_wait = SHOVE_PAUSE
	var dir := -camera.global_basis.z
	var target: Node = hit.collider
	# A thump and a little dust where the hand lands, so every hit is felt,
	# even on a board that needs a few more hits before it breaks.
	var stream: AudioStream = _SHOVE_MISS_SOUND
	var mat = _material_of(target)
	if mat != null:
		stream = KitDebris.impact_sound(mat)
		KitDebris.impact_puff(KitUtil.level_of(self), hit.position, mat, 4.0)
	KitDebris.play_sound_at(KitUtil.level_of(self), stream, hit.position, -4.0)
	_land_dip = maxf(_land_dip, 0.03)
	if target is RigidBody3D:
		target.apply_impulse(dir * shove_force, hit.position - target.global_position)
	if target.has_method("apply_damage"):
		target.apply_damage(shove_damage, hit.position, dir, false)


# The break material of a prop or panel (or of its parent), or null.
func _material_of(node: Node):
	for n in [node, node.get_parent()]:
		if n != null and (n is PhysicsProp or n is BreakablePanel):
			return n.material
	return null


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
	# Heavier things follow the view more slowly, so they feel heavy.
	var follow := lerpf(15.0, 7.0, clampf(_held.mass / maxf(max_carry_mass, 0.1), 0.0, 1.0))
	_held.linear_velocity = (offset * follow).limit_length(20.0)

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
	if not _can_act():
		hud.set_prompt("")
		return
	if _held:
		hud.set_prompt("[%s] 放下   [%s] 扔出   [%s] 转动" % [KitUtil.key_name("interact"), KitUtil.key_name("primary"), KitUtil.key_name("turn_held")], true)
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
	elif _only_pushable(hit.collider):
		hud.set_prompt("拿不动，只能推")
	else:
		hud.set_prompt("")


# ---------------------------------------------------------------------------
# Helpers for scripted scenes
# ---------------------------------------------------------------------------

## Moves the player back to where they started the level, with full health.
func respawn() -> void:
	drop()
	global_transform = _spawn_transform
	velocity = Vector3.ZERO
	_set_pitch(0.0)
	_dead = false
	_air = air_time
	_water_jump = 0.0
	_air_fall_speed = 0.0
	_was_on_floor = true
	if _stun > 0.0:
		_stun = 0.0
		_update_muffle()
	health = max_health
	if hud:
		hud.set_health(health, max_health)


## Hurts the player. Explosions, heavy flying props and hard landings call this.
func apply_damage(amount: float, _at := Vector3.INF, direction := Vector3.ZERO, from_explosion := true) -> void:
	if _dead or amount <= 0.0:
		return
	health -= amount
	# The view jerks up and tilts away from the hit, so you feel where it came from.
	var strength := clampf(amount / 30.0, 0.25, 1.0)
	var side := signf(direction.dot(global_basis.x)) if direction.length() > 0.01 else (1.0 if randf() < 0.5 else -1.0)
	_punch += Vector2(0.07, -side * 0.05) * strength
	_play_hands(hurt_sound, linear_to_db(0.4 + 0.6 * strength) - 2.0)
	if from_explosion and explosions_muffle_hearing and amount >= 10.0:
		_stun = maxf(_stun, lerpf(1.8, 3.5, strength))
		_update_muffle()
	if hud:
		hud.set_health(health, max_health)
		hud.flash_damage(clampf(amount / 40.0, 0.0, 1.0))
	if health <= 0.0:
		_die()


## Gives health back, up to max_health. Returns false if health was already full.
func heal(amount: float) -> bool:
	if _dead or health >= max_health:
		return false
	health = minf(health + amount, max_health)
	if hud:
		hud.set_health(health, max_health)
	return true


func is_dead() -> bool:
	return _dead


func _die() -> void:
	_dead = true
	drop()
	var tween := create_tween()
	tween.tween_property(head, "rotation:z", deg_to_rad(25.0), 0.6)
	if hud:
		hud.set_prompt("")
		await hud.fade(true, 1.2)
	else:
		await get_tree().create_timer(1.2).timeout
	await get_tree().create_timer(0.6).timeout
	head.rotation.z = 0.0
	respawn()
	if hud:
		hud.fade(false, 0.8)


## Makes the spawn point the current position. Useful for checkpoints.
func set_spawn_here() -> void:
	_spawn_transform = global_transform


## Sets where the player comes back after dying or falling out of the map.
func set_spawn(spawn: Transform3D) -> void:
	_spawn_transform = spawn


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
