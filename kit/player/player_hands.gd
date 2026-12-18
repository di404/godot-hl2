class_name PlayerHands
extends Node3D
## 玩家的手。看着按钮、门按 E 是使用；看着轻的道具按 E 是拿起，拿着时按左键扔出去，再按 E 放下。
## 空手按左键是推一下或敲一下，能把木板、玻璃敲碎。
##
## 子节点 Aim 是一条看不见的射线，它的长度就是手能够到多远。

## 看着的东西变了、能做的事变了时。HUD 用它显示提示。
signal prompt_changed(prompt: Prompt, text: String)

enum Prompt {
	NONE, ## 没有提示。
	USE, ## 能用或能拿起，text 是要做的事，比如“开门”。
	CARRYING, ## 正拿着东西。
	TOO_HEAVY, ## 看着的道具太重，只能推。
}

## 能拿起的最大质量（千克）。更重的只能推。
@export var max_carry_mass := 30.0
## 扔东西的速度（米/秒）。越重的扔得越慢、越近。
@export var throw_speed := 12.0
## 空手按左键推东西的力度。
@export var shove_force := 6.0
## 空手按左键敲东西造成的伤害。
@export var shove_damage := 10.0

## What the player carries, or null.
var held: RigidBody3D
## The thing the player is using while holding the use key, like a valve being turned.
var using: Node

@onready var sound: AudioStreamPlayer = $Sound
@onready var _aim: RayCast3D = $Aim
@onready var _player: Player = owner

const PICK_UP_SOUND := preload("res://kit/sounds/pickup.wav")
const THROW_SOUND := preload("res://kit/sounds/throw.wav")
const NOTHING_SOUND := preload("res://kit/sounds/use_nothing.wav")
const SHOVE_SOUND := preload("res://kit/sounds/impact.wav")
const SHOVE_PAUSE := 0.35
const TURN_STEP := 45.0

var _held_basis := Basis() # how the held thing is turned, relative to the player
var _held_distance := 1.5
var _held_gravity := 1.0
var _let_go: Array[RigidBody3D] = [] # dropped things that still ignore the player
var _shove_wait := 0.0
var _prompt := Prompt.NONE
var _prompt_text := ""


func _ready() -> void:
	_aim.add_exception(_player)


func _unhandled_input(event: InputEvent) -> void:
	if not _player.can_act():
		return
	if event.is_action_pressed(&"interact"):
		_use()
	elif event.is_action_released(&"interact"):
		using = null
	elif event.is_action_pressed(&"primary"):
		if held:
			throw()
		else:
			_shove()
	elif held and event.is_action_pressed(&"turn_held"):
		turn_held(TURN_STEP)
	elif held and event.is_action_pressed(&"turn_held_back"):
		turn_held(-TURN_STEP)


func _physics_process(delta: float) -> void:
	_shove_wait = maxf(_shove_wait - delta, 0.0)
	if held:
		_carry()
	if not _let_go.is_empty():
		_check_let_go()
	if using and get_usable(_aimed_at()) != using:
		using = null
	_update_prompt()


## What the aim ray touches, or null.
func _aimed_at() -> Object:
	return _aim.get_collider() if _aim.is_colliding() else null


## The node that handles "use" for a collider: the collider or the nearest parent with interact().
static func get_usable(node: Object) -> Node:
	var n := node as Node
	while n and not n is Player:
		if n.has_method(&"interact"):
			return n
		n = n.get_parent()
	return null


## Can the player pick this up?
func can_carry(body: Object) -> bool:
	var prop := body as PhysicsProp
	return prop != null and prop.can_pick_up and not prop.freeze and prop.mass <= max_carry_mass \
			and prop != _player.get_platform()


func _use() -> void:
	if held:
		drop()
		return
	_aim.force_raycast_update()
	var target := _aimed_at()
	var usable := get_usable(target)
	if usable and (not usable.has_method(&"can_interact") or usable.can_interact(_player)):
		using = usable
		usable.interact(_player)
	elif can_carry(target):
		pick_up(target)
	else:
		_play(NOTHING_SOUND, -14.0)


func pick_up(body: RigidBody3D) -> void:
	if held:
		drop()
	held = body
	_let_go.erase(body)
	_player.add_collision_exception_with(body)
	body.add_collision_exception_with(_player)
	_aim.add_exception(body)
	_held_basis = (_player.global_basis.inverse() * body.global_basis).orthonormalized()
	_held_distance = clampf(_radius_of(body) + 0.8, 1.0, _reach())
	_held_gravity = body.gravity_scale
	body.gravity_scale = 0.0
	body.sleeping = false
	if body is PhysicsProp:
		body.held = true
	_play(PICK_UP_SOUND, -8.0)


## Lets go of what the player carries. Returns it.
func drop() -> RigidBody3D:
	var body := held
	held = null
	if not is_instance_valid(body):
		return null
	body.gravity_scale = _held_gravity
	body.linear_velocity = body.linear_velocity.limit_length(4.0)
	body.angular_velocity = body.angular_velocity.limit_length(4.0)
	_aim.remove_exception(body)
	_let_go.append(body)
	if body is PhysicsProp:
		body.held = false
	return body


## Throws what the player carries where they look.
func throw() -> void:
	var body := drop()
	if body == null:
		return
	# Light things fly at full speed, heavy things slower.
	var speed := throw_speed * clampf(sqrt(5.0 / maxf(body.mass, 0.1)), 0.35, 1.0)
	body.linear_velocity = _player.velocity * 0.5 + -global_basis.z * speed
	body.angular_velocity = Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2))
	_play(THROW_SOUND, -6.0)


## Turns the carried thing around the up axis.
func turn_held(degrees: float) -> void:
	_held_basis = (Basis(Vector3.UP, deg_to_rad(degrees)) * _held_basis).orthonormalized()


func _carry() -> void:
	if not is_instance_valid(held) or held.freeze:
		held = null
		return
	var offset := (global_position - global_basis.z * _held_distance) - held.global_position
	if offset.length() > 1.5:
		drop() # it got stuck behind something
		return
	# Heavier things follow the view more slowly, so they feel heavy.
	var follow := lerpf(15.0, 7.0, clampf(held.mass / maxf(max_carry_mass, 0.1), 0.0, 1.0))
	held.linear_velocity = (offset * follow).limit_length(20.0)
	var turn := ((_player.global_basis * _held_basis) * held.global_basis.inverse()).get_rotation_quaternion()
	if turn.w < 0.0:
		turn = -turn
	var angle := turn.get_angle()
	held.angular_velocity = turn.get_axis() * angle * 12.0 if angle > 0.001 else Vector3.ZERO


# Dropped things keep ignoring the player until they are out of the way,
# so they do not shove the player when let go.
func _check_let_go() -> void:
	for i in range(_let_go.size() - 1, -1, -1):
		var body := _let_go[i]
		if is_instance_valid(body) and body.global_position.distance_to(_player.global_position + Vector3.UP) <= _radius_of(body) + 1.0:
			continue
		if is_instance_valid(body):
			_player.remove_collision_exception_with(body)
			body.remove_collision_exception_with(_player)
		_let_go.remove_at(i)


func _shove() -> void:
	if _shove_wait > 0.0:
		return
	_aim.force_raycast_update()
	var target := _aimed_at() as Node3D
	if target == null:
		return
	_shove_wait = SHOVE_PAUSE
	var at := _aim.get_collision_point()
	var direction := -global_basis.z
	# A thump and a puff where the hand lands, so every hit is felt,
	# even on a board that needs a few more hits to break.
	var surface := target.get(&"surface") as Surface if &"surface" in target else null
	Kit.play_sound(surface.impact_sound if surface and surface.impact_sound else SHOVE_SOUND, at, -4.0)
	if surface and surface.impact_effect:
		Kit.spawn_effect(surface.impact_effect, Transform3D(Basis(), at), 0.5)
	_player.view.dip(0.03)
	if target is RigidBody3D:
		target.apply_impulse(direction * shove_force, at - target.global_position)
	Hit.deal(target, Hit.create(shove_damage, at, direction, false, _player))


func _update_prompt() -> void:
	var prompt := Prompt.NONE
	var text := ""
	if held:
		prompt = Prompt.CARRYING
	elif _player.can_act():
		var target := _aimed_at()
		var usable := get_usable(target)
		if usable:
			if not usable.has_method(&"can_interact") or usable.can_interact(_player):
				prompt = Prompt.USE
				text = usable.get_interact_prompt() if usable.has_method(&"get_interact_prompt") else "使用"
		elif can_carry(target):
			prompt = Prompt.USE
			text = "拿起"
		elif target is PhysicsProp and not target.freeze:
			prompt = Prompt.TOO_HEAVY
	if prompt != _prompt or text != _prompt_text:
		_prompt = prompt
		_prompt_text = text
		prompt_changed.emit(prompt, text)


func _reach() -> float:
	return -_aim.target_position.z


func _play(stream: AudioStream, volume_db: float) -> void:
	sound.stream = stream
	sound.volume_db = volume_db
	sound.pitch_scale = randf_range(0.95, 1.05)
	sound.play()


static func _radius_of(body: Node3D) -> float:
	return maxf(Bounds.of_shape(Bounds.first_shape(body)).length() * 0.5, 0.25)
