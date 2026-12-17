@tool
@icon("res://kit/icons/physics_prop.svg")
class_name PhysicsProp
extends RigidBody3D
## 物理道具：箱子、桶、球之类的东西。玩家可以推它、拿起它、扔出去。
##
## 选一个形状，调好大小、颜色和质量（Mass）就行，模型和碰撞会自动配好。
## 没有指定模型时，会按形状和材质从模板自带的模型里挑一个：木箱、金属货箱、小铁箱、铁块、木板、
## 钢柱、皮球、铁桶或玻璃瓶。比玩家能拿起的上限（默认 30 千克）更重的道具只能推。
## 想换成自己的模型，把 .glb 或 .gltf 文件拖到 Model 栏里就行：模型会自动缩放到 Size 的大小，
## 碰撞形状照样按 Shape 和 Size 生成。
## 也可以把自己的 MeshInstance3D 和 CollisionShape3D 作为子节点加进来，自动生成的形状就会消失。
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
## 道具的模型（可以不填）。把 .glb 或 .gltf 文件拖到这里，它会被缩放到正好装满 Size。
## 不填时按形状和材质用模板自带的模型。碰撞形状还是按 Shape 和 Size 生成，所以 Size 最好和模型的比例差不多。
@export var model: PackedScene:
	set(value):
		model = value
		_rebuild()
## 道具的颜色。模板自带模型里刷了漆的部分（比如皮球、小铁箱、金属货箱）会染成这个颜色，
## 木头和金属零件保持原样。碎片也用这个颜色，最好选和模型差不多的颜色。
@export var color := Color(0.75, 0.55, 0.3):
	set(value):
		color = value
		_rebuild()
## 玩家能不能把它拿起来。取消勾选后只能推。
@export var can_pick_up := true
## 道具是什么做的：木头、玻璃、石头还是金属。决定撞到东西时的声音，以及碎掉时的声音和碎片样子。
@export var material := KitDebris.BreakMaterial.WOOD:
	set(value):
		material = value
		_rebuild()
## 撞到东西时播放的声音。不填就按材质自动选。
@export var impact_sound: AudioStream
## 在地上被推着滑动或滚动时持续发出的声音。不填就按材质自动选。
@export var slide_sound: AudioStream

@export_group("Breaking")
## 勾选后这个道具可以被打碎。
@export var breakable := false
## 血量。砸到东西、被别的东西砸到、被玩家敲、被炸都会扣血，扣完就碎。
@export var health := 30.0
## 碎掉后在原地出现的东西，比如箱子里藏的道具（可以不填）。
@export var spawn_on_break: PackedScene
## 碎掉时要通知的节点。
@export var break_targets: Array[Node] = []
## 要做的动作。
@export var break_action: KitUtil.Action = KitUtil.Action.ACTIVATE

@export_group("Pickup")
## 大于 0 时，这个道具是一个回血包：玩家碰到它就会回这么多血，然后它会消失。
## 玩家满血时碰到它不会有反应。
@export var heal_amount := 0.0
## 回血时的声音。
@export var heal_sound: AudioStream = preload("res://kit/sounds/heal.wav")

@export_group("Explosion")
## 勾选后它就是爆炸物：被打一下先着火，过一会儿爆炸；一次伤害够大（扣光 Health）会立刻爆炸。
## 爆炸物总是能被打坏的，不用另外勾选 Breakable。
@export var explodes := false
## 爆炸影响的范围（米）。
@export var explosion_radius := 5.0
## 爆炸把东西推开的力度。
@export var explosion_force := 20.0
## 爆炸造成的伤害，离得越近伤害越大。
@export var explosion_damage := 150.0
## 被打了一下但还没坏时，会先着火，过这么多秒再爆炸，给玩家留出扔开它的时间。
## 设为 0 就不会着火，只在坏掉的那一刻爆炸。
@export var fuse_time := 3.0

var _model_node: Node3D
var _shape_node: CollisionShape3D
var _audio: AudioStreamPlayer3D
var _slide_audio: AudioStreamPlayer3D
var _slide_level := 0.0
var _last_speed := 0.0
var _last_velocity := Vector3.ZERO
var _sound_cooldown := 0.0
var _hp := 0.0
var _is_broken := false
# Hits slower than this (m/s) do not hurt the prop itself.
const SELF_DAMAGE_SPEED := 5.0

var _carried := false # while the player holds it, bumps do no damage
var _fuse := -1.0 # seconds left while burning, below 0 when not burning
var _fire: Node3D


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
	_audio.stream = impact_sound if impact_sound else KitDebris.impact_sound(material)
	_slide_audio = KitUtil.add_internal(self, AudioStreamPlayer3D.new())
	_slide_audio.stream = slide_sound if slide_sound else KitDebris.slide_sound(material)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_sound_cooldown = maxf(_sound_cooldown - delta, 0.0)
	_last_speed = linear_velocity.length()
	_last_velocity = linear_velocity
	_update_slide_sound(delta)
	if _fuse >= 0.0:
		_fuse -= delta
		# The flame flickers and grows as the barrel is about to go off.
		var light: OmniLight3D = _fire.get_node("Light")
		light.light_energy = randf_range(1.0, 2.0) * (1.0 + (1.0 - _fuse / fuse_time))
		if _fuse <= 0.0:
			break_apart()


# Sliding or rolling along something makes a steady scraping sound,
# louder the faster it goes. Small light things are quieter.
func _update_slide_sound(delta: float) -> void:
	if _slide_audio == null or _slide_audio.stream == null:
		return
	var target := 0.0
	if not _carried and get_contact_count() > 0:
		var along := Vector3(linear_velocity.x, 0.0, linear_velocity.z).length()
		if along > 0.05:
			target = clampf(0.2 + along / 2.5, 0.0, 1.0) * clampf(mass / 10.0, 0.3, 1.0)
	_slide_level = move_toward(_slide_level, target, delta * 4.0)
	if _slide_level < 0.02:
		if _slide_audio.playing:
			_slide_audio.stop()
		return
	_slide_audio.volume_db = linear_to_db(_slide_level * 0.7)
	_slide_audio.pitch_scale = clampf(1.3 - mass * 0.015, 0.6, 1.3) * (0.85 + 0.3 * _slide_level)
	if shape != PropShape.BOX:
		_slide_audio.pitch_scale *= 0.55 # rolling rumbles lower than scraping
	if not _slide_audio.playing:
		_slide_audio.play(randf() * 1.5)


func _on_body_entered(body: Node) -> void:
	var speed := _last_speed
	if speed < 1.5:
		return
	# Hitting something hard hurts what we hit, and hurts us if we are breakable.
	# Not while carried: a quick turn with a barrel in hand should not blow it up.
	if speed > 3.0 and not _carried:
		if body is Player:
			# Only heavy, fast things hurt the player, so bumping into props is harmless.
			if speed > 6.0:
				body.apply_damage(mass * (speed - 6.0) * 0.5, global_position, linear_velocity.normalized(), false)
		elif body.has_method("apply_damage"):
			body.apply_damage(mass * speed * 2.0, global_position, linear_velocity.normalized(), false)
		# Setting something down or dropping it from chest height does not hurt it.
		if speed > SELF_DAMAGE_SPEED:
			apply_damage((speed - SELF_DAMAGE_SPEED) * 8.0, global_position, Vector3.ZERO, false)
	if _sound_cooldown > 0.0 or _audio == null or _audio.stream == null:
		return
	_sound_cooldown = 0.15
	if speed > 4.0:
		var reach := size.length() * 0.35 if size.length() > 0.0 else 0.25
		KitDebris.impact_puff(get_parent(), global_position + _last_velocity.normalized() * reach, material, speed)
	# Louder and lower for faster hits and heavier props.
	_audio.volume_db = linear_to_db(clampf(speed / 8.0, 0.15, 1.0))
	_audio.pitch_scale = clampf(1.4 - mass * 0.02, 0.6, 1.4) * randf_range(0.9, 1.1)
	_audio.play()


## Called by the player when they pick this prop up or let go of it.
func on_picked_up(_player: Node) -> void:
	_carried = true


func on_dropped(_player: Node) -> void:
	_carried = false


## Called by the player when they bump into this prop.
func on_player_touch(player: Node) -> void:
	if heal_amount <= 0.0 or _is_broken or not player.has_method("heal"):
		return
	if player.heal(heal_amount):
		_is_broken = true
		KitDebris.play_sound_at(get_parent(), heal_sound, global_position, 0.0)
		queue_free()


## Takes damage. Only breakable props care. Called by impacts, the player and explosions.
func apply_damage(amount: float, _at := Vector3.INF, _direction := Vector3.ZERO, _from_explosion := true) -> void:
	if not (breakable or explodes) or _is_broken or Engine.is_editor_hint():
		return
	_hp -= amount
	if _hp <= 0.0:
		break_apart()
	elif explodes and fuse_time > 0.0 and amount >= 1.0:
		ignite()


## Sets an explosive prop on fire. It explodes after Fuse Time.
func ignite() -> void:
	if _is_broken or _fuse >= 0.0 or not explodes:
		return
	if fuse_time <= 0.0:
		break_apart()
		return
	_fuse = fuse_time
	var top := size.y * 0.5 if shape != PropShape.SPHERE else size.x * 0.5
	_fire = KitDebris.make_fire(self, Vector3(0, top, 0), size.x)


func is_burning() -> bool:
	return _fuse >= 0.0


## Breaks the prop right away (and explodes if it is explosive).
func break_apart() -> void:
	if _is_broken:
		return
	_is_broken = true
	var world := KitUtil.level_of(self)
	var xform := global_transform
	KitDebris.play_sound_at(world, KitDebris.break_sound(material), xform.origin)
	if explodes:
		# Explode before the debris exists, so the blast hits the level, not our own pieces.
		KitDebris.explode(self, xform.origin, explosion_radius, explosion_force, explosion_damage, self)
	var debris_size := size
	if shape != PropShape.BOX:
		debris_size = Vector3(size.x, size.y if shape == PropShape.CYLINDER else size.x, size.x)
	KitDebris.shatter_box(world, xform, debris_size, material, color,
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
	if breakable or explodes:
		break_apart()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _model_node:
		_model_node.queue_free()
		_model_node = null
	if KitUtil.has_custom_shape(self):
		if _shape_node:
			_shape_node.queue_free()
			_shape_node = null
		return
	if _shape_node == null:
		_shape_node = KitUtil.add_internal(self, CollisionShape3D.new())
	var target := size
	match shape:
		PropShape.BOX:
			var s := BoxShape3D.new()
			s.size = size
			_shape_node.shape = s
		PropShape.SPHERE:
			var s := SphereShape3D.new()
			s.radius = size.x * 0.5
			_shape_node.shape = s
			target = Vector3.ONE * size.x
		PropShape.CYLINDER:
			var s := CylinderShape3D.new()
			s.radius = size.x * 0.5
			s.height = size.y
			_shape_node.shape = s
			target = Vector3(size.x, size.y, size.x)
	_model_node = KitUtil.add_model(self, model if model else _default_model())
	KitUtil.fit_model(_model_node, target)
	KitUtil.paint(_model_node, color)


# The kit's own model that best fits the shape, size and material.
func _default_model() -> PackedScene:
	match shape:
		PropShape.SPHERE:
			return preload("res://kit/models/ball.gltf")
		PropShape.CYLINDER:
			if material == KitDebris.BreakMaterial.GLASS:
				return preload("res://kit/models/bottle/bottle.gltf")
			return preload("res://kit/models/metal_barrel/metal_barrel.gltf")
	var longest := maxf(size.x, maxf(size.y, size.z))
	var shortest := minf(size.x, minf(size.y, size.z))
	if shortest > 0.0 and longest / shortest > 3.0:
		# Long and thin: a steel post or a wooden plank.
		if material == KitDebris.BreakMaterial.METAL:
			return preload("res://kit/models/post.gltf")
		return preload("res://kit/models/plank.gltf")
	if material == KitDebris.BreakMaterial.METAL:
		if shortest < 0.35:
			return preload("res://kit/models/iron_weight.gltf")
		return preload("res://kit/models/metal_crate.gltf")
	if material == KitDebris.BreakMaterial.WOOD:
		return preload("res://kit/models/crate.gltf")
	return preload("res://kit/models/small_box.gltf")
