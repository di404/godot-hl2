@tool
@icon("res://kit/icons/physics_prop.svg")
class_name Explosive
extends Breakable
## 让父节点变成爆炸物，比如红色油桶。
##
## 被打一下会先着火，过几秒爆炸；一次伤害足够大会立刻爆炸。
## 爆炸会推开、打伤周围的东西，也会引爆附近的其他爆炸物。

## 爆炸时。
signal exploded

## Inputs added to the ones of Breakable.
const MORE_INPUTS: Array[StringName] = [&"explode", &"ignite"]
const _EXPLOSION := preload("res://kit/effects/explosion.tscn")

## 爆炸影响的范围（米）。
@export_range(0.5, 30.0, 0.1, "suffix:m") var radius := 5.0
## 把东西推开的力度。
@export_range(0.0, 100.0, 0.5) var force := 20.0
## 爆炸中心的伤害，离得越远伤害越小。
@export_range(0.0, 1000.0, 1.0) var blast_damage := 150.0
## 着火后过几秒爆炸，给玩家留出把它扔开的时间。设为 0 就不会着火，只在血扣完时爆炸。
@export_range(0.0, 30.0, 0.1, "suffix:s") var fuse_time := 3.0
## 着火时显示的火焰。
@export var fire: Fire

static var _query: PhysicsShapeQueryParameters3D

var _fuse := -1.0


func _ready() -> void:
	super()
	set_process(false)


func _process(delta: float) -> void:
	_fuse -= delta
	if fire:
		fire.intensity = 1.0 + (1.0 - _fuse / fuse_time)
	if _fuse <= 0.0:
		set_process(false)
		explode()


## 立刻爆炸。
func explode() -> void:
	break_apart()


## 点着，烧完引信时间后爆炸。
func ignite() -> void:
	if is_broken or _fuse >= 0.0:
		return
	if fuse_time <= 0.0:
		explode()
		return
	_fuse = fuse_time
	if fire:
		fire.start()
	set_process(true)


func is_burning() -> bool:
	return _fuse >= 0.0


func _hurt(hit: Hit) -> void:
	if hit.amount >= 1.0:
		ignite()


func _before_break(at: Vector3) -> void:
	# Explode before the debris exists, so the blast hits the level, not our own pieces.
	if fire:
		fire.stop()
	var body := get_parent() as Node3D
	_blast(body, at)
	Kit.spawn_effect(_EXPLOSION, Transform3D(Basis(), at), radius / 5.0)
	Kit.add_scorch(at, radius * randf_range(0.9, 1.2))
	if Kit.player:
		Kit.shake(clampf(1.0 - Kit.player.global_position.distance_to(at) / (radius * 3.0), 0.0, 1.0))
	exploded.emit()


# Pushes and hurts everything in reach. Walls block the blast, so the distance is
# measured to the nearest surface the explosion can see.
func _blast(body: Node3D, center: Vector3) -> void:
	if _query == null:
		_query = PhysicsShapeQueryParameters3D.new()
		_query.shape = SphereShape3D.new()
	(_query.shape as SphereShape3D).radius = radius
	_query.transform = Transform3D(Basis(), center)
	_query.exclude = [body.get_rid()] if body is CollisionObject3D else []
	var space := body.get_world_3d().direct_space_state
	var seen := {}
	for result in space.intersect_shape(_query, 128):
		var other: Node3D = result.collider
		if other == null or seen.has(other):
			continue
		seen[other] = true
		var offset := other.global_position - center
		var distance := offset.length()
		var ray := PhysicsRayQueryParameters3D.create(center, other.global_position)
		ray.exclude = _query.exclude
		var seen_hit := space.intersect_ray(ray)
		if not seen_hit.is_empty() and seen_hit.collider == other:
			distance = center.distance_to(seen_hit.position)
		var falloff := clampf(1.0 - distance / radius, 0.0, 1.0)
		if falloff <= 0.0:
			continue
		var direction := (offset.normalized() if distance > 0.01 else Vector3.UP)
		direction = (direction + Vector3.UP * 0.4).normalized()
		if other is RigidBody3D:
			other.sleeping = false
			other.apply_central_impulse(direction * force * falloff * minf(other.mass, 15.0) * 0.5)
		elif other is Player:
			other.knock_back(direction * force * 0.4 * falloff)
		# Deferred, so a chain of explosions does not all run inside one call.
		Hit.deal.call_deferred(other, Hit.create(blast_damage * falloff, center, direction, true, body))


func _get_configuration_warnings() -> PackedStringArray:
	return super()
