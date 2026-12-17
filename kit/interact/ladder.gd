@tool
@icon("res://kit/icons/ladder.svg")
class_name Ladder
extends Area3D
## 梯子。玩家贴着它往前走就会爬上去。
##
## 节点原点在梯子底部正中间。梯子的正面朝向节点的 -Z 方向，玩家要站在这一边爬。
## 通常把它靠墙放，底部贴地，顶部和上面的平台一样高。
## 爬梯子时：往前走是向上爬；低头往前走是向下爬；按空格会从梯子上跳开。

## 梯子高度（米）。让它和要爬上去的平台一样高。
@export var height := 3.0:
	set(value):
		height = value
		_rebuild()
## 梯子宽度（米）。
@export var width := 0.6:
	set(value):
		width = value
		_rebuild()
## 爬梯子的速度（米/秒）。
@export var climb_speed := 3.0
## 显示梯子模型。模板会用 Blender 里做好的扶手、横档、脚垫和墙卡拼出一架和 Height、Width 一样大的梯子。
## 如果你用自己的模型，取消勾选就行，爬梯子的功能不受影响。
@export var show_mesh := true:
	set(value):
		show_mesh = value
		_rebuild()
## 梯子扶手的颜色。
@export var color := Color(0.62, 0.6, 0.55):
	set(value):
		color = value
		_rebuild()

const MODEL := preload("res://kit/models/ladder.gltf")
const RUNG_WIDTH := 0.6 # the rung's length in the Blender file

var _visual: Node3D
var _shape: CollisionShape3D


func _init() -> void:
	collision_layer = 0
	collision_mask = KitUtil.LAYER_PLAYER
	monitorable = false


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


## The direction the player jumps when leaving the ladder with the jump key.
func get_jump_off_direction() -> Vector3:
	var dir := -global_basis.z
	dir.y = 0.0
	return dir.normalized()


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("enter_ladder"):
		body.enter_ladder(self)


func _on_body_exited(body: Node3D) -> void:
	if body.has_method("exit_ladder"):
		body.exit_ladder(self)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = KitUtil.add_internal(self, CollisionShape3D.new())
	# The climb zone sits in front of the ladder and a little above the top,
	# so the player keeps climbing until their feet clear the ledge.
	var box := BoxShape3D.new()
	box.size = Vector3(width + 0.2, height + 0.15, 0.8)
	_shape.shape = box
	_shape.position = Vector3(0.0, (height + 0.15) * 0.5, -0.3)

	if _visual:
		_visual.queue_free()
		_visual = null
	if not show_mesh:
		return
	_visual = KitUtil.add_internal(self, Node3D.new())
	_build_visual()


# The Blender file holds one of each part: a 1 m rail, a rung, a rubber foot and a wall bracket.
# The ladder is put together from copies of them.
func _build_visual() -> void:
	var parts := MODEL.instantiate()
	var rail := KitUtil.find_part(parts, "Rail") as MeshInstance3D
	var rung := KitUtil.find_part(parts, "Rung") as MeshInstance3D
	var foot := KitUtil.find_part(parts, "Foot") as MeshInstance3D
	var bracket := KitUtil.find_part(parts, "Bracket") as MeshInstance3D
	for side in [-0.5, 0.5]:
		var x: float = side * width
		_copy(rail, Transform3D(Basis.from_scale(Vector3(1, height, 1)), Vector3(x, 0.0, -0.04)))
		_copy(foot, Transform3D(Basis(), Vector3(x, 0.0, -0.04)))
		if height > 1.0:
			_copy(bracket, Transform3D(Basis(), Vector3(x, height - 0.2, -0.04)))
	var y := 0.3
	while y < height - 0.05:
		_copy(rung, Transform3D(Basis.from_scale(Vector3(width / RUNG_WIDTH, 1, 1)), Vector3(0.0, y, -0.04)))
		y += 0.3
	parts.free()
	KitUtil.paint(_visual, color)


func _copy(part: MeshInstance3D, xform: Transform3D) -> void:
	if part == null:
		return
	var copy := MeshInstance3D.new()
	copy.mesh = part.mesh
	copy.transform = xform
	_visual.add_child(copy)
