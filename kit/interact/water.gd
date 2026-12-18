@tool
@icon("res://kit/icons/water.svg")
class_name Water
extends Zone
## 一片水。东西掉进来会浮起来或沉下去，玩家可以在里面游泳。
##
## 节点原点就在水面正中间，水从这里往下有 Size 那么深。
## 轻的东西（木箱、空桶）会半浮在水面上，比同样大小的水还重的东西（铁块）会沉下去。

## 东西掉进水里时。
signal splashed(body: Node3D)

const SPLASH := preload("res://kit/effects/splash.tscn")
const WATER_DENSITY := 1000.0
# Light things float about half under, instead of sitting on top of the water.
const MAX_LIFT_PER_MASS := 2.0
const SPLASH_SPEED := 2.5

## 浮力的大小。调大东西浮得更高，0 就什么都浮不起来。
@export_range(0.0, 3.0, 0.05) var buoyancy := 1.0
## 东西在水里受到的阻力，越大动得越慢、停得越快。
@export_range(0.0, 10.0, 0.1) var drag := 1.5
## 连线：东西掉进水里时，让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

@onready var _surface: MeshInstance3D = $Surface

var _floating: Array[RigidBody3D] = []
var _volumes: Dictionary[RigidBody3D, float] = {}
var _next_splash: Dictionary[Node3D, int] = {}
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	super()
	set_physics_process(false)
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	Output.bind_all(self, outputs)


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
		_volumes.erase(body)
		_next_splash.erase(body)
		set_physics_process(not _floating.is_empty())


func _physics_process(delta: float) -> void:
	var surface_y := get_surface_y()
	for body in _floating:
		if body.freeze or body.sleeping:
			continue
		var volume := _volume_of(body)
		var half := pow(volume, 1.0 / 3.0) * 0.5
		var under := clampf((surface_y - (body.global_position.y - half)) / (half * 2.0), 0.0, 1.0)
		if under <= 0.0:
			continue
		var lift := minf(volume * WATER_DENSITY * buoyancy, body.mass * MAX_LIFT_PER_MASS)
		body.apply_central_force(Vector3.UP * lift * _gravity * under)
		body.linear_velocity *= exp(-drag * under * delta)
		body.angular_velocity *= exp(-drag * 1.5 * under * delta)


func _volume_of(body: RigidBody3D) -> float:
	if not _volumes.has(body):
		var total := 0.0
		for child in body.get_children():
			if child is CollisionShape3D and child.shape:
				total += _shape_volume(child.shape)
		_volumes[body] = maxf(total, 0.001)
	return _volumes[body]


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
	var size := shape.get_debug_mesh().get_aabb().size
	return size.x * size.y * size.z * 0.6


func hangs_down() -> bool:
	return true


func _resized() -> void:
	var mesh := _surface.mesh as BoxMesh
	if mesh:
		mesh.size = size
		_surface.position = _shape.position


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	var shape := get_node_or_null(^"Shape") as CollisionShape3D
	if shape == null or not shape.shape is BoxShape3D:
		problems.append("需要一个叫 Shape、形状是方盒（BoxShape3D）的子节点。")
	return problems
