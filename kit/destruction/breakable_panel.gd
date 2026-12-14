@tool
@icon("res://kit/icons/breakable_panel.svg")
class_name BreakablePanel
extends StaticBody3D
## 可以打碎的板子：玻璃窗、钉在门口的木板、薄墙。
##
## 选好材质和大小就能用。东西砸上去、玩家用左键敲、或者旁边有东西爆炸，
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
## 颜色。留空（完全透明的黑色）时使用材质的默认颜色。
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
var _mesh: MeshInstance3D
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
	var parent := get_tree().current_scene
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
	if KitUtil.has_custom_shape(self):
		if _mesh:
			_mesh.queue_free()
			_shape.queue_free()
			_mesh = null
			_shape = null
		return
	if _mesh == null:
		_mesh = KitUtil.add_internal(self, MeshInstance3D.new())
		_shape = KitUtil.add_internal(self, CollisionShape3D.new())
	_mesh.material_override = KitUtil.color_material(get_color())
	if material == KitDebris.BreakMaterial.WOOD:
		_mesh.mesh = _plank_mesh()
	elif material == KitDebris.BreakMaterial.CONCRETE:
		_mesh.mesh = _cracked_mesh()
		_mesh.material_override = null
	else:
		var box := BoxMesh.new()
		box.size = size
		_mesh.mesh = box
	var shape := BoxShape3D.new()
	shape.size = size
	_shape.shape = shape


# Wooden panels look like boards nailed across with small gaps.
func _plank_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 # same look every time
	var count := maxi(1, roundi(size.y / 0.22))
	var plank_h := size.y / count
	for i in count:
		var plank := BoxMesh.new()
		plank.size = Vector3(size.x * rng.randf_range(0.97, 1.0), plank_h * 0.85, size.z)
		var y := -size.y * 0.5 + plank_h * (i + 0.5)
		st.append_from(plank, 0, Transform3D(Basis(Vector3.FORWARD, rng.randf_range(-0.03, 0.03)), Vector3(0, y, 0)))
	return st.commit()


# Concrete panels look cracked: uneven chunks with dark cracks between them,
# so players can tell the wall is weak.
func _cracked_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var mesh := ArrayMesh.new()
	var back := BoxMesh.new()
	back.size = Vector3(size.x, size.y, size.z * 0.6)
	var st := SurfaceTool.new()
	st.append_from(back, 0, Transform3D())
	st.commit(mesh)
	mesh.surface_set_material(0, KitUtil.color_material(get_color().darkened(0.7)))

	var chunks := SurfaceTool.new()
	var cols := maxi(1, roundi(size.x / 0.45))
	var rows := maxi(1, roundi(size.y / 0.45))
	var cell := Vector2(size.x / cols, size.y / rows)
	for x in cols:
		for y in rows:
			var gap := 0.02
			var chunk := BoxMesh.new()
			chunk.size = Vector3(cell.x - gap * rng.randf_range(1.0, 2.5), cell.y - gap * rng.randf_range(1.0, 2.5),
					size.z * rng.randf_range(0.85, 1.0))
			var center := Vector3(-size.x * 0.5 + cell.x * (x + 0.5), -size.y * 0.5 + cell.y * (y + 0.5), 0)
			center += Vector3(rng.randf_range(-0.01, 0.01), rng.randf_range(-0.01, 0.01), 0)
			var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04),
					rng.randf_range(-0.05, 0.05)))
			chunks.append_from(chunk, 0, Transform3D(tilt, center))
	chunks.commit(mesh)
	mesh.surface_set_material(1, KitUtil.color_material(get_color()))
	return mesh
