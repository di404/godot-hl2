@tool
@icon("res://kit/icons/water.svg")
class_name Water
extends Zone
## 一片水。东西掉进来会浮起来或沉下去，玩家可以在里面游泳。
##
## 节点原点就在水面正中间，水从这里往下有 Size 那么深。
## 轻的东西（木箱、空桶）会半浮在水面上，比同样大小的水还重的东西（铁块）会沉下去。
## 水面的波纹在 Surface 的材质 water.tres 里调，所有水共用；颜色和清澈度每片水可以不同。

## 东西掉进水里时。
signal splashed(body: Node3D)
## 水位降到最低时。
signal drained
## 水位升回最高时。
signal filled

const INPUTS: Array[StringName] = [&"drain", &"fill", &"set_drained", &"start_hurting", &"stop_hurting"]

const SPLASH := preload("res://kit/effects/splash.tscn")
const WATER_DENSITY := 1000.0
# Light things float about half under, instead of sitting on top of the water.
const MAX_LIFT_PER_MASS := 2.0
const SPLASH_SPEED := 2.5
# Water slows bobbing up and down more than drifting, so things settle after a bob or two.
const HEAVE_DRAG := 3.0
# A real wooden cube floats on an edge, but floating crates look right flat on a face,
# so the face nearest to the top is gently turned up.
const LEVELING := 6.0
const AXES: Array[Vector3] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
# Bodies feel the water at these corners of their shape, so they float level and turn upright.
const CORNERS: Array[Vector3] = [
	Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(-1, -1, 1), Vector3(1, -1, 1),
	Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(-1, 1, 1), Vector3(1, 1, 1),
]

## 水的颜色。水越深、看得越远，就越接近这个颜色。
@export var color := Color(0.1, 0.33, 0.4):
	set(value):
		color = value
		if is_node_ready():
			_surface.set_instance_shader_parameter(&"water_color", color)
## 水有多清澈：在水里大约能看清几米远。
@export_range(0.5, 30.0, 0.5, "suffix:m") var clarity := 4.0:
	set(value):
		clarity = value
		if is_node_ready():
			_surface.set_instance_shader_parameter(&"clarity", clarity)

## 浮力的大小。调大东西浮得更高，0 就什么都浮不起来。
@export_range(0.0, 3.0, 0.05) var buoyancy := 1.0
## 东西在水里受到的阻力，越大动得越慢、停得越快。
@export_range(0.0, 10.0, 0.1) var drag := 1.5
## 水位最多能降多少米。0 表示水位不会变。
@export_range(0.0, 20.0, 0.05, "suffix:m") var drain_depth := 0.0
## 水位从最高降到最低要几秒。
@export_range(0.1, 120.0, 0.1, "suffix:s") var drain_time := 6.0
## 在水里每秒扣多少血，比如泡着电缆的水、化学废液。0 表示水不伤人。
@export_range(0.0, 100.0, 1.0) var damage_per_second := 0.0
## 连线：东西掉进水里、水放干或灌满时，让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

@onready var _surface: MeshInstance3D = $Surface

var _floating: Array[RigidBody3D] = []
var _probes: Dictionary[RigidBody3D, Probes] = {}
var _next_splash: Dictionary[Node3D, int] = {}
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _drained := 0.0 # 0 full, 1 lowered by drain_depth
var _full_y := 0.0
var _full_depth := 0.0
var _level_tween: Tween
var _hurt_timer: Timer


## Where a body feels the water: a few points in its own space and the water each one stands for.
class Probes:
	var points: PackedVector3Array
	var radius: float # half the height each point covers
	var lift: float # upward force per point when fully under, in newtons


func _ready() -> void:
	super()
	color = color
	clarity = clarity
	set_physics_process(false)
	if Engine.is_editor_hint():
		return
	_full_y = position.y
	_full_depth = size.y
	_hurt_timer = Timer.new()
	_hurt_timer.wait_time = 0.25
	_hurt_timer.timeout.connect(_hurt_swimmers)
	add_child(_hurt_timer)
	if damage_per_second > 0.0:
		_hurt_timer.start()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


## 把水放到最低。
func drain() -> void:
	set_drained(1.0)


## 把水灌回最高。
func fill() -> void:
	set_drained(0.0)


## 把水位调到某个程度：0 是满的，1 是降到最低。适合接阀门的转动进度。
func set_drained(amount: float) -> void:
	amount = clampf(amount, 0.0, 1.0)
	if is_zero_approx(drain_depth) or is_equal_approx(amount, _drained):
		return
	if _level_tween:
		_level_tween.kill()
	_level_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_level_tween.tween_method(_set_level, _drained, amount, absf(amount - _drained) * drain_time)


## 让水开始伤人，伤害按 Damage Per Second 算。
func start_hurting() -> void:
	if damage_per_second <= 0.0:
		damage_per_second = 20.0
	_hurt_timer.start()


## 让水不再伤人，比如切断了泡在水里的电缆。
func stop_hurting() -> void:
	_hurt_timer.stop()


## True while the water hurts whoever is in it.
func is_hurting() -> bool:
	return _hurt_timer != null and not _hurt_timer.is_stopped()


func _hurt_swimmers() -> void:
	for body in get_overlapping_bodies():
		if body is CharacterBody3D and is_point_under(body.global_position + Vector3.UP * 0.2):
			Hit.deal(body, Hit.create(damage_per_second * _hurt_timer.wait_time, body.global_position, Vector3.UP, false, self))


## How far the water is lowered, from 0 (full) to 1 (as low as it goes).
func get_drained() -> float:
	return _drained


func _set_level(amount: float) -> void:
	var was := _drained
	_drained = amount
	# The surface goes down and the bottom stays where it is.
	position.y = _full_y - drain_depth * amount
	size.y = maxf(_full_depth - drain_depth * amount, 0.1)
	if amount >= 1.0 and was < 1.0:
		drained.emit()
	elif amount <= 0.0 and was > 0.0:
		filled.emit()


## The height of the water surface.
func get_surface_y() -> float:
	return global_position.y


## Is this point under the water?
func is_point_under(point: Vector3) -> bool:
	return point.y < get_surface_y() and has_point(point)


## Splashes at a point on the surface. Strength is about how fast something fell in.
func splash(at: Vector3, strength := 4.0) -> void:
	Kit.spawn_effect(SPLASH, Transform3D(Basis(), Vector3(at.x, get_surface_y(), at.z)), clampf(strength / 8.0, 0.25, 1.0))


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		body.enter_water(self)
	elif body is RigidBody3D:
		_floating.append(body)
		set_physics_process(true)
	var speed := absf(body.velocity.y if body is CharacterBody3D else (body as RigidBody3D).linear_velocity.y if body is RigidBody3D else 0.0)
	var now := Time.get_ticks_msec()
	if speed > SPLASH_SPEED and _next_splash.get(body, 0) <= now:
		_next_splash[body] = now + 500
		splash(body.global_position, speed)
		splashed.emit(body)


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		body.exit_water(self)
	elif body is RigidBody3D:
		_floating.erase(body)
		_probes.erase(body)
		_next_splash.erase(body)
		set_physics_process(not _floating.is_empty())


func _physics_process(_delta: float) -> void:
	var surface_y := get_surface_y()
	for body in _floating:
		if body.freeze or body.sleeping:
			continue
		var probes := _probes_of(body)
		var share := body.mass / probes.points.size()
		var wet := 0.0
		for point in probes.points:
			var offset := body.global_basis * point
			var under := clampf((surface_y - body.global_position.y - offset.y) / (probes.radius * 2.0) + 0.5, 0.0, 1.0)
			if under <= 0.0:
				continue
			wet += under
			# Lift at each corner holds the body up; drag at each corner calms drifting, bobbing and spinning.
			var velocity := body.linear_velocity + body.angular_velocity.cross(offset)
			velocity.y *= HEAVE_DRAG
			body.apply_force(Vector3.UP * probes.lift * under - velocity * drag * share * under, offset)
		if wet > 0.0:
			body.apply_torque(_leveling_torque(body) * body.mass * wet / probes.points.size())


# Turns whichever face of the body is closest to the top so it faces straight up.
func _leveling_torque(body: RigidBody3D) -> Vector3:
	var best := Vector3.UP
	var best_dot := 0.0
	for axis in AXES:
		var world_axis := body.global_basis * axis
		var d := world_axis.dot(Vector3.UP)
		if absf(d) > absf(best_dot):
			best_dot = d
			best = world_axis.normalized() * signf(d)
	return best.cross(Vector3.UP) * LEVELING


func _probes_of(body: RigidBody3D) -> Probes:
	if _probes.has(body):
		return _probes[body]
	var probes := Probes.new()
	var volume := 0.0
	var box := AABB()
	for child in body.get_children():
		if child is CollisionShape3D and child.shape:
			volume += _shape_volume(child.shape)
			var bounds: AABB = child.transform * child.shape.get_debug_mesh().get_aabb()
			box = bounds if box.size == Vector3.ZERO else box.merge(bounds)
	volume = maxf(volume, 0.001)
	var half := box.size * 0.5 * 0.8
	for corner in CORNERS:
		probes.points.append(box.get_center() + corner * half)
	probes.radius = maxf(box.size.y * 0.5, 0.05)
	var lift := minf(volume * WATER_DENSITY * buoyancy, body.mass * MAX_LIFT_PER_MASS)
	probes.lift = lift * _gravity / probes.points.size()
	_probes[body] = probes
	return probes


static func _shape_volume(shape: Shape3D) -> float:
	if shape is BoxShape3D:
		return shape.size.x * shape.size.y * shape.size.z
	if shape is SphereShape3D:
		return 4.0 / 3.0 * PI * pow(shape.radius, 3)
	if shape is CylinderShape3D:
		return PI * shape.radius * shape.radius * shape.height
	if shape is CapsuleShape3D:
		var r: float = shape.radius
		return PI * r * r * (shape.height - 2.0 * r) + 4.0 / 3.0 * PI * r * r * r
	var bounds := shape.get_debug_mesh().get_aabb().size
	return bounds.x * bounds.y * bounds.z * 0.6


func hangs_down() -> bool:
	return true


func _resized() -> void:
	var mesh := _surface.mesh as PlaneMesh
	if mesh:
		mesh.size = Vector2(size.x, size.z)


func get_kind_name() -> String:
	return "水"


func get_editor_color() -> Color:
	return Color(0.2, 0.6, 1.0)


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	var shape := get_node_or_null(^"Shape") as CollisionShape3D
	if shape == null or not shape.shape is BoxShape3D:
		problems.append("需要一个叫 Shape、形状是方盒（BoxShape3D）的子节点。")
	return problems
