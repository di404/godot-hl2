@tool
class_name PhysicsProp
extends RigidBody3D
## 物理道具：箱子、桶、球之类的东西。玩家可以推它、拿起它、扔出去。
##
## 选一个形状，调好大小、颜色和质量（Mass）就行，模型和碰撞会自动生成。
## 比玩家能拿起的上限（默认 30 千克）更重的道具只能推。
## 想用自己的模型的话，把 MeshInstance3D 和 CollisionShape3D 作为子节点加进来，
## 自动生成的形状就会消失。
## 勾选 Breakable 后，它摔得太狠、被砸或被炸时会碎成碎片，还可以在碎掉时掉出别的东西。
## 勾选 Explodes 后，它碎掉时会爆炸，把周围的东西推开、打碎，甚至引爆别的爆炸物。
## 小提示：任何 RigidBody3D 都能被玩家拿起和推动，这个节点只是更方便。

signal broken

enum PropShape {
	BOX, ## 箱子。
	SPHERE, ## 球。用 Size 的 X 作为直径。
	CYLINDER, ## 桶。用 Size 的 X 作为直径，Y 作为高度。
}

## 道具的形状。
@export var shape := PropShape.BOX:
	set(value):
		shape = value
		_rebuild()
## 道具的大小（米）。
@export var size := Vector3(0.5, 0.5, 0.5):
	set(value):
		size = value
		_rebuild()
## 道具的颜色。
@export var color := Color(0.75, 0.55, 0.3):
	set(value):
		color = value
		_rebuild()
## 玩家能不能把它拿起来。取消勾选后只能推。
@export var can_pick_up := true
## 撞到东西时播放的声音（可以不填）。
@export var impact_sound: AudioStream = preload("res://kit/sounds/impact.wav")

@export_group("Breaking")
## 勾选后这个道具可以被打碎。
@export var breakable := false
## 血量。砸到东西、被别的东西砸到、被玩家敲、被炸都会扣血，扣完就碎。
@export var health := 30.0
## 碎成什么样子、发出什么声音。
@export var break_material := KitDebris.BreakMaterial.WOOD
## 碎掉后在原地出现的东西，比如箱子里藏的道具（可以不填）。
@export var spawn_on_break: PackedScene
## 碎掉时要通知的节点。
@export var break_targets: Array[Node] = []
## 要做的动作。
@export var break_action: KitUtil.Action = KitUtil.Action.ACTIVATE

@export_group("Explosion")
## 勾选后碎掉时会爆炸。记得同时勾选 Breakable。
@export var explodes := false
## 爆炸影响的范围（米）。
@export var explosion_radius := 5.0
## 爆炸把东西推开的力度。
@export var explosion_force := 20.0
## 爆炸造成的伤害，离得越近伤害越大。
@export var explosion_damage := 150.0

var _mesh: MeshInstance3D
var _shape_node: CollisionShape3D
var _audio: AudioStreamPlayer3D
var _last_speed := 0.0
var _sound_cooldown := 0.0
var _hp := 0.0
var _is_broken := false


func _init() -> void:
	collision_layer = KitUtil.LAYER_PROPS
	collision_mask = KitUtil.LAYER_WORLD | KitUtil.LAYER_PLAYER | KitUtil.LAYER_PROPS


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	_hp = health
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	_audio = KitUtil.add_internal(self, AudioStreamPlayer3D.new())
	_audio.stream = impact_sound


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_sound_cooldown = maxf(_sound_cooldown - delta, 0.0)
	_last_speed = linear_velocity.length()


func _on_body_entered(body: Node) -> void:
	var speed := _last_speed
	if speed < 1.5:
		return
	# Hitting something hard hurts what we hit, and hurts us if we are breakable.
	if speed > 3.0:
		if body.has_method("apply_damage"):
			body.apply_damage(mass * speed * 2.0, global_position, linear_velocity.normalized(), false)
		apply_damage((speed - 3.0) * 8.0, global_position, Vector3.ZERO, false)
	if _sound_cooldown > 0.0 or impact_sound == null or _audio == null:
		return
	_sound_cooldown = 0.15
	# Louder and lower for faster hits and heavier props.
	_audio.volume_db = linear_to_db(clampf(speed / 8.0, 0.15, 1.0))
	_audio.pitch_scale = clampf(1.4 - mass * 0.02, 0.6, 1.4) * randf_range(0.9, 1.1)
	_audio.play()


## Takes damage. Only breakable props care. Called by impacts, the player and explosions.
func apply_damage(amount: float, _at := Vector3.INF, _direction := Vector3.ZERO, _from_explosion := true) -> void:
	if not breakable or _is_broken or Engine.is_editor_hint():
		return
	_hp -= amount
	if _hp <= 0.0:
		break_apart()


## Breaks the prop right away (and explodes if it is explosive).
func break_apart() -> void:
	if _is_broken:
		return
	_is_broken = true
	var world := get_tree().current_scene
	var xform := global_transform
	KitDebris.play_sound_at(world, KitDebris.break_sound(break_material), xform.origin)
	if explodes:
		# Explode before the debris exists, so the blast hits the level, not our own pieces.
		KitDebris.explode(self, xform.origin, explosion_radius, explosion_force, explosion_damage, self)
	var debris_size := size
	if shape != PropShape.BOX:
		debris_size = Vector3(size.x, size.y if shape == PropShape.CYLINDER else size.x, size.x)
	KitDebris.shatter_box(world, xform, debris_size, break_material, color,
			linear_velocity * 0.5, xform.origin if explodes else Vector3.INF)
	if spawn_on_break:
		var thing := spawn_on_break.instantiate()
		world.add_child(thing)
		if thing is Node3D:
			thing.global_position = xform.origin
	KitUtil.send(break_targets, break_action)
	broken.emit()
	queue_free()


# Buttons, triggers and scripted scenes can break a breakable prop with Activate.
func activate() -> void:
	if breakable:
		break_apart()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if KitUtil.has_custom_shape(self):
		if _mesh:
			_mesh.queue_free()
			_shape_node.queue_free()
			_mesh = null
			_shape_node = null
		return
	if _mesh == null:
		_mesh = KitUtil.add_internal(self, MeshInstance3D.new())
		_shape_node = KitUtil.add_internal(self, CollisionShape3D.new())
	match shape:
		PropShape.BOX:
			var m := BoxMesh.new()
			m.size = size
			_mesh.mesh = m
			var s := BoxShape3D.new()
			s.size = size
			_shape_node.shape = s
		PropShape.SPHERE:
			var m := SphereMesh.new()
			m.radius = size.x * 0.5
			m.height = size.x
			_mesh.mesh = m
			var s := SphereShape3D.new()
			s.radius = size.x * 0.5
			_shape_node.shape = s
		PropShape.CYLINDER:
			var m := CylinderMesh.new()
			m.top_radius = size.x * 0.5
			m.bottom_radius = size.x * 0.5
			m.height = size.y
			_mesh.mesh = m
			var s := CylinderShape3D.new()
			s.radius = size.x * 0.5
			s.height = size.y
			_shape_node.shape = s
	_mesh.material_override = KitUtil.color_material(color)
