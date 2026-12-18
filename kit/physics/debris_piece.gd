class_name DebrisPiece
extends RigidBody3D
## 物体碎掉后飞出来的一块碎片。由 Kit 统一生成和回收，不需要手动放进场景。

signal retired

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _shape: BoxShape3D = ($Shape as CollisionShape3D).shape

var _surface: Surface
var _tween: Tween


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_set_active(false)


## Puts the piece in the world and throws it. Called by Kit.spawn_debris().
func launch(mesh: Mesh, xform: Transform3D, size: Vector3, velocity: Vector3, surface: Surface,
		lifetime: float) -> void:
	_surface = surface
	_mesh.mesh = mesh
	_mesh.scale = size # every piece in debris.gltf fits a 1 m box
	_shape.size = size
	mass = clampf(size.x * size.y * size.z * 1000.0 * surface.density, 0.05, 20.0)
	global_transform = xform
	_set_active(true)
	linear_velocity = velocity
	angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	_fade_after(lifetime)


## Takes the piece out of the world so it can be used again.
func retire() -> void:
	if _tween:
		_tween.kill()
	_set_active(false)
	retired.emit()


func _fade_after(delay: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(delay)
	_tween.tween_callback(_try_fade)


# Never vanish out of the player's hands.
func _try_fade() -> void:
	if Kit.player and Kit.player.hands.held == self:
		_fade_after(3.0)
		return
	_tween = create_tween()
	_tween.tween_property(_mesh, "scale", Vector3.ZERO, 0.6)
	_tween.tween_callback(retire)


func _set_active(on: bool) -> void:
	visible = on
	freeze = not on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _on_body_entered(_other: Node) -> void:
	var speed := linear_velocity.length()
	if speed > 1.2 and _surface:
		var volume := linear_to_db(clampf(speed / 6.0, 0.1, 0.6) * clampf(mass * 2.0, 0.3, 1.0))
		Kit.play_clatter(_surface.impact_sound, global_position, volume)
