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
## 显示自动生成的梯子模型。如果你用自己的模型，取消勾选就行，爬梯子的功能不受影响。
@export var show_mesh := true:
	set(value):
		show_mesh = value
		_rebuild()
## 梯子模型的颜色。
@export var color := Color(0.62, 0.6, 0.55):
	set(value):
		color = value
		_rebuild()

var _mesh: MeshInstance3D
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

	if not show_mesh:
		if _mesh:
			_mesh.queue_free()
			_mesh = null
		return
	if _mesh == null:
		_mesh = KitUtil.add_internal(self, MeshInstance3D.new())
	_mesh.mesh = _build_mesh()
	_mesh.material_override = KitUtil.color_material(color)


func _build_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	var rail := BoxMesh.new()
	rail.size = Vector3(0.05, height, 0.05)
	for side in [-0.5, 0.5]:
		st.append_from(rail, 0, Transform3D(Basis(), Vector3(side * width, height * 0.5, -0.04)))
	var rung := BoxMesh.new()
	rung.size = Vector3(width, 0.035, 0.035)
	var y := 0.3
	while y < height - 0.05:
		st.append_from(rung, 0, Transform3D(Basis(), Vector3(0.0, y, -0.04)))
		y += 0.3
	return st.commit()
