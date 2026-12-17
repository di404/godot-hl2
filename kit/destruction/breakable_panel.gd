@tool
@icon("res://kit/icons/breakable_panel.svg")
class_name BreakablePanel
extends StaticBody3D
## 可以打碎的板子：玻璃窗、钉在门口的木板、薄墙。
##
## 选好材质和大小就能用。每种材质都有一个在 Blender 里做好的模型：夹丝玻璃、钉在一起的旧木板、
## 带裂缝的水泥墙和带加强筋的铁皮，会拉伸到 Size 的大小。东西砸上去、玩家用左键敲、或者旁边有东西爆炸，
## 都会让它受到伤害，血量（Health）用完就碎掉，变成满地的碎片。
## 玻璃很容易碎，木板要多砸几下，水泥墙一般要靠爆炸。
## 碎掉时 Break Targets 里的节点会收到动作，也会发出 broken 信号，
## 所以“炸开一面墙后开始一段演出”这种事不用写代码。
## 演出或按钮也可以直接让它碎掉（Activate 动作）。

signal broken

## 材质：决定外观、碎法和声音。
@export var material := KitDebris.BreakMaterial.GLASS:
	set(value):
		material = value
		_rebuild()
## 板子的大小（宽、高、厚），以节点原点为中心。
@export var size := Vector3(2.0, 2.0, 0.05):
	set(value):
		size = value
		_rebuild()
## 颜色。留空（完全透明的黑色）时使用模型本来的颜色。填了颜色时，玻璃和铁皮会染成这个颜色，
## 碎片也用这个颜色。
@export var color := Color(0, 0, 0, 0):
	set(value):
		color = value
		_rebuild()
## 血量。玻璃默认很低，水泥墙很高。填 0 会使用材质的默认值。
@export var health := 0.0
## 勾选后只会被爆炸打碎，砸和敲都没用。
@export var only_explosions_break := false

@export_group("When Broken")
## 碎掉时要通知的节点。
@export var break_targets: Array[Node] = []
## 要做的动作。
@export var break_action: KitUtil.Action = KitUtil.Action.ACTIVATE

var is_broken := false
var _health := 0.0
var _model: Node3D
var _shape: CollisionShape3D


func _ready() -> void:
	_rebuild()
	_health = health if health > 0.0 else _default_health()


func _default_health() -> float:
	match material:
		KitDebris.BreakMaterial.GLASS: return 8.0
		KitDebris.BreakMaterial.WOOD: return 60.0
		KitDebris.BreakMaterial.METAL: return 150.0
	return 100.0


func get_color() -> Color:
	return color if color.a > 0.0 else KitDebris.default_color(material)


## Called by impacts, the player's shove and explosions.
## from_explosion is true when an explosion caused the damage.
func apply_damage(amount: float, at := Vector3.INF, _direction := Vector3.ZERO, from_explosion := true) -> void:
	if is_broken or Engine.is_editor_hint():
		return
	if only_explosions_break and not from_explosion:
		return
	_health -= amount
	if _health <= 0.0:
		break_apart(at)


## Breaks the panel right away.
func break_apart(from_point := Vector3.INF) -> void:
	if is_broken:
		return
	is_broken = true
	var parent := KitUtil.level_of(self)
	KitDebris.play_sound_at(parent, KitDebris.break_sound(material), global_position)
	# With a custom mesh, Size still decides how much debris comes out.
	if material == KitDebris.BreakMaterial.WOOD:
		KitDebris.shatter_planks(parent, global_transform, size, get_color(), from_point)
	else:
		KitDebris.shatter_box(parent, global_transform, size, material, get_color(), Vector3.ZERO, from_point)
	KitUtil.send(break_targets, break_action)
	broken.emit()
	queue_free()


# Buttons, triggers and scripted scenes can break it with the Activate action.
func activate() -> void:
	break_apart()


func toggle() -> void:
	break_apart()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _model:
		_model.queue_free()
		_model = null
	if KitUtil.has_custom_shape(self):
		if _shape:
			_shape.queue_free()
			_shape = null
		return
	if _shape == null:
		_shape = KitUtil.add_internal(self, CollisionShape3D.new())
	var shape := BoxShape3D.new()
	shape.size = size
	_shape.shape = shape
	_model = KitUtil.add_model(self, _model_scene())
	KitUtil.fit_model(_model, size)
	if color.a > 0.0:
		KitUtil.paint(_model, color)


func _model_scene() -> PackedScene:
	match material:
		KitDebris.BreakMaterial.WOOD:
			return preload("res://kit/models/boards.gltf")
		KitDebris.BreakMaterial.CONCRETE:
			return preload("res://kit/models/cracked_wall.gltf")
		KitDebris.BreakMaterial.METAL:
			return preload("res://kit/models/metal_sheet.gltf")
	return preload("res://kit/models/window_glass.gltf")
