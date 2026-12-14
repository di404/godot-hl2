@tool
@icon("res://kit/icons/water.svg")
class_name Water
extends Area3D
## 一片水。东西掉进来会浮起来或沉下去，玩家可以在里面游泳。
##
## 节点原点就在水面的正中间，水从水面往下有 Depth 那么深。
## 把它放进一个挖好的水池里，让水面比池边稍微低一点就行。
##
## 轻的东西（比如木箱、空桶）会半浮在水面上，比自己同体积的水还重的东西（比如小铁块）会沉下去。
## 想让某个道具沉下去，把它的质量（Mass）调大就行。

## 水面的长和宽（米）。
@export var size := Vector2(6.0, 6.0):
	set(value):
		size = value
		_rebuild()
## 水有多深（米）。
@export var depth := 2.0:
	set(value):
		depth = value
		_rebuild()
## 水的颜色。最后一个值（透明度）越小，水越清。
@export var color := Color(0.15, 0.35, 0.42, 0.55):
	set(value):
		color = value
		_rebuild()
## 浮力的大小。调大东西浮得更高，调成 0 就什么都浮不起来。
@export var buoyancy := 1.0
## 东西在水里受到的阻力，越大动得越慢、停得越快。
@export var drag := 1.5
## 东西或玩家掉进水里时的声音。
@export var splash_sound: AudioStream = preload("res://kit/sounds/splash.wav")

const WATER_DENSITY := 1000.0
# Light things float about half under water, instead of sitting on top of it.
const MAX_LIFT_PER_MASS := 2.0

var _shape: CollisionShape3D
var _mesh: MeshInstance3D
var _volumes := {}
var _splash_ready := {}


func _init() -> void:
	collision_layer = 0
	collision_mask = KitUtil.LAYER_PLAYER | KitUtil.LAYER_PROPS
	monitorable = false


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


## Height of the water surface in world space.
func get_surface_y() -> float:
	return global_position.y


## Is this world point under the water?
func is_point_under(point: Vector3) -> bool:
	var local := to_local(point)
	return local.y < 0.0 and local.y > -depth \
			and absf(local.x) < size.x * 0.5 and absf(local.z) < size.y * 0.5


func _on_body_entered(body: Node) -> void:
	if body.has_method("enter_water"):
		body.enter_water(self)
	if body is RigidBody3D or body is CharacterBody3D:
		var speed: float = absf(body.velocity.y) if body is CharacterBody3D else absf(body.linear_velocity.y)
		if speed > 2.5 and _splash_ready.get(body, 0) <= Time.get_ticks_msec():
			_splash_ready[body] = Time.get_ticks_msec() + 500
			splash(Vector3(body.global_position.x, get_surface_y(), body.global_position.z), speed)


func _on_body_exited(body: Node) -> void:
	if body.has_method("exit_water"):
		body.exit_water(self)
	_volumes.erase(body)


## Plays a splash at a point on the surface. strength is roughly the falling speed.
func splash(at: Vector3, strength := 4.0) -> void:
	var volume := linear_to_db(clampf(strength / 8.0, 0.25, 1.0))
	if splash_sound:
		KitDebris.play_sound_at(get_parent(), splash_sound, at, volume)
	var drops := CPUParticles3D.new()
	drops.one_shot = true
	drops.emitting = false
	drops.amount = int(clampf(strength * 4.0, 8.0, 40.0))
	drops.lifetime = 0.9
	drops.explosiveness = 0.9
	drops.direction = Vector3.UP
	drops.spread = 35.0
	drops.initial_velocity_min = strength * 0.4
	drops.initial_velocity_max = strength * 0.8
	drops.gravity = Vector3(0, -9.8, 0)
	drops.scale_amount_min = 0.6
	drops.scale_amount_max = 1.2
	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 0.04
	drop_mesh.height = 0.08
	drop_mesh.radial_segments = 6
	drop_mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.93, 1.0, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mesh.material = mat
	drops.mesh = drop_mesh
	get_parent().add_child(drops)
	drops.global_position = at
	drops.emitting = true
	drops.finished.connect(drops.queue_free)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var surface := get_surface_y()
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	for body in get_overlapping_bodies():
		if not body is RigidBody3D:
			continue
		var rb := body as RigidBody3D
		if rb.freeze:
			continue
		var volume := _volume_of(rb)
		var half := pow(volume, 1.0 / 3.0) * 0.5
		var under := clampf((surface - (rb.global_position.y - half)) / (half * 2.0), 0.0, 1.0)
		if under <= 0.0:
			continue
		var lift := minf(volume * WATER_DENSITY * buoyancy, rb.mass * MAX_LIFT_PER_MASS)
		rb.apply_central_force(Vector3.UP * lift * gravity * under)
		rb.linear_velocity *= exp(-drag * under * delta)
		rb.angular_velocity *= exp(-drag * 1.5 * under * delta)


func _volume_of(body: RigidBody3D) -> float:
	if _volumes.has(body):
		return _volumes[body]
	var total := 0.0
	for child in body.get_children(true):
		if child is CollisionShape3D and child.shape:
			total += _shape_volume(child.shape)
	total = maxf(total, 0.001)
	_volumes[body] = total
	return total


static func _shape_volume(shape: Shape3D) -> float:
	if shape is BoxShape3D:
		var s: Vector3 = shape.size
		return s.x * s.y * s.z
	if shape is SphereShape3D:
		return 4.0 / 3.0 * PI * pow(shape.radius, 3)
	if shape is CylinderShape3D:
		return PI * shape.radius * shape.radius * shape.height
	if shape is CapsuleShape3D:
		var r: float = shape.radius
		return PI * r * r * (shape.height - 2.0 * r) + 4.0 / 3.0 * PI * r * r * r
	var aabb := shape.get_debug_mesh().get_aabb()
	return aabb.size.x * aabb.size.y * aabb.size.z * 0.6


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = KitUtil.add_internal(self, CollisionShape3D.new())
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, depth, size.y)
	_shape.shape = box
	_shape.position = Vector3(0, -depth * 0.5, 0)
	if _mesh == null:
		_mesh = KitUtil.add_internal(self, MeshInstance3D.new())
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, depth, size.y)
	_mesh.mesh = mesh
	_mesh.position = Vector3(0, -depth * 0.5, 0)
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.1
	mat.metallic_specular = 0.8
	_mesh.material_override = mat
