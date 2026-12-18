@tool
@icon("res://kit/icons/physics_prop.svg")
class_name PhysicsProp
extends RigidBody3D
## 物理道具：箱子、桶、瓶子、球。玩家可以推它、拿起来、扔出去。
##
## 道具由几个子节点组成：Model 是模型，Shape 是碰撞形状，ImpactSound 和 ScrapeSound 是声音。
## 想让它能被打碎、会爆炸或者能回血，就加一个 Breakable、Explosive 或 HealthPickup 子节点。
## 现成的道具在 res://kit/props/ 里。

## 被玩家拿起时。
signal picked_up
## 被玩家放下或扔出时。
signal dropped
## 玩家碰到它时。
signal touched(player: Player)

const INPUTS: Array[StringName] = [&"wake", &"freeze_in_place"]

## 它是什么做的。决定撞击、拖动和碎掉时的声音、灰尘和碎片。
@export var surface: Surface
## 模型里刷了漆的部分染成这个颜色。白色表示保持原样。
@export var color := Color.WHITE:
	set(value):
		color = value
		if is_node_ready():
			Paint.apply(get_node_or_null(^"Model"), color)
## 玩家能不能把它拿起来。取消勾选后只能推。比玩家力气上限还重的东西也只能推。
@export var can_pick_up := true
## 连线：拿起、放下或碰到它时，让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

## True while the player holds it. Bumps do no damage then.
var held := false:
	set(value):
		if value == held:
			return
		held = value
		(picked_up if held else dropped).emit()

## Hits slower than this (m/s) do not hurt the prop itself.
const SELF_DAMAGE_SPEED := 5.0

@onready var _impact: AudioStreamPlayer3D = get_node_or_null(^"ImpactSound")
@onready var _scrape: AudioStreamPlayer3D = get_node_or_null(^"ScrapeSound")
@onready var _reach := Bounds.of_shape(Bounds.first_shape(self)).length() * 0.35

var _last_velocity := Vector3.ZERO
var _sound_cooldown := 0.0
var _scrape_level := 0.0
var _rolls := false


func _ready() -> void:
	if color != Color.WHITE:
		Paint.apply(get_node_or_null(^"Model"), color)
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	contact_monitor = true
	max_contacts_reported = maxi(max_contacts_reported, 4)
	body_entered.connect(_on_body_entered)
	var shape := Bounds.first_shape(self)
	_rolls = shape != null and (shape.shape is SphereShape3D or shape.shape is CylinderShape3D)
	if surface:
		if _impact and _impact.stream == null:
			_impact.stream = surface.impact_sound
		if _scrape and _scrape.stream == null:
			_scrape.stream = surface.scrape_sound
	Output.bind_all(self, outputs)


func _physics_process(delta: float) -> void:
	_sound_cooldown = maxf(_sound_cooldown - delta, 0.0)
	_last_velocity = linear_velocity
	if _scrape:
		_update_scrape(delta)
	# Nothing to do while at rest: sleep until something moves us again.
	if sleeping and _scrape_level <= 0.0:
		set_physics_process(false)
		sleeping_state_changed.connect(set_physics_process.bind(true), CONNECT_ONE_SHOT)


## 唤醒，让它重新受物理影响。比如地板没了以后让上面的东西掉下去。
func wake() -> void:
	freeze = false
	sleeping = false


## 原地定住，直到被唤醒。
func freeze_in_place() -> void:
	freeze = true


## Called by the player's body when they bump into this prop.
func on_player_touch(player: Player) -> void:
	touched.emit(player)


## The prop's size, from its collision shape.
func get_size() -> Vector3:
	return Bounds.of_shape(Bounds.first_shape(self))


# Sliding or rolling makes a steady scrape, louder the faster it goes.
func _update_scrape(delta: float) -> void:
	var target := 0.0
	if not held and get_contact_count() > 0:
		var along := Vector2(linear_velocity.x, linear_velocity.z).length()
		if along > 0.05:
			target = clampf(0.2 + along / 2.5, 0.0, 1.0) * clampf(mass / 10.0, 0.3, 1.0)
	_scrape_level = move_toward(_scrape_level, target, delta * 4.0)
	if _scrape_level < 0.02:
		_scrape_level = 0.0
		if _scrape.playing:
			_scrape.stop()
		return
	_scrape.volume_db = linear_to_db(_scrape_level * 0.7)
	_scrape.pitch_scale = clampf(1.3 - mass * 0.015, 0.6, 1.3) * (0.85 + 0.3 * _scrape_level)
	if _rolls:
		_scrape.pitch_scale *= 0.55 # rolling rumbles lower than scraping
	if not _scrape.playing:
		_scrape.play(randf() * 1.5)


func _on_body_entered(body: Node) -> void:
	var speed := _last_velocity.length()
	if speed < 1.5:
		return
	# A hard hit hurts what we hit, and us. Not while carried: turning quickly with a
	# barrel in hand should not blow it up.
	if speed > 3.0 and not held:
		var direction := _last_velocity / speed
		if body is Player:
			# Only heavy, fast things hurt the player, so bumping into props is harmless.
			if speed > 6.0:
				Hit.deal(body, Hit.create(mass * (speed - 6.0) * 0.5, global_position, direction, false, self))
		else:
			Hit.deal(body, Hit.create(mass * speed * 2.0, global_position, direction, false, self))
		# Setting something down or dropping it from chest height does not hurt it.
		if speed > SELF_DAMAGE_SPEED:
			Hit.deal(self, Hit.create((speed - SELF_DAMAGE_SPEED) * 8.0, global_position, -direction, false, body))
	if _sound_cooldown > 0.0 or not is_inside_tree():
		return
	_sound_cooldown = 0.15
	if speed > 4.0 and surface and surface.impact_effect:
		var at := global_position + _last_velocity.normalized() * _reach
		Kit.spawn_effect(surface.impact_effect, Transform3D(Basis(), at), speed / 6.0)
	if _impact and _impact.stream:
		# Louder and lower for faster hits and heavier props.
		_impact.volume_db = linear_to_db(clampf(speed / 8.0, 0.15, 1.0))
		_impact.pitch_scale = clampf(1.4 - mass * 0.02, 0.6, 1.4) * randf_range(0.9, 1.1)
		_impact.play()


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if surface == null:
		problems.append("还没有选择材质（Surface），撞到东西时不会有声音。")
	return problems
