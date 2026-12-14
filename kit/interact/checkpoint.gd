@tool
@icon("res://kit/icons/checkpoint.svg")
class_name Checkpoint
extends Area3D
## 存档点。玩家走进这个区域后，死掉或掉出地图时就会从这里重新开始。
##
## 节点的位置和朝向就是玩家回来时站的位置和面朝的方向（面朝 -Z，也就是编辑器里蓝色箭头的反方向）。
## 编辑器里显示成半透明的绿色盒子，游戏里看不见。每个存档点只会生效一次。

## 区域的大小（米）。
@export var size := Vector3(3, 3, 3):
	set(value):
		size = value
		_rebuild()
## 到达时在屏幕上方显示的文字。留空就不显示。
@export var message := "已到达存档点"

var _shape: CollisionShape3D
var _preview: MeshInstance3D
var _used := false


func _init() -> void:
	collision_layer = 0
	collision_mask = KitUtil.LAYER_PLAYER
	monitorable = false


func _ready() -> void:
	_rebuild()
	if not Engine.is_editor_hint():
		body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node) -> void:
	if _used or not body.has_method("set_spawn"):
		return
	_used = true
	# Stand on the floor under the checkpoint, facing the checkpoint's -Z.
	var spawn := global_transform
	spawn.origin.y -= size.y * 0.5
	spawn.basis = Basis(Vector3.UP, global_rotation.y)
	body.set_spawn(spawn)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and message != "":
		hud.show_notice(message)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = KitUtil.add_internal(self, CollisionShape3D.new())
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box
	if Engine.is_editor_hint():
		if _preview == null:
			_preview = KitUtil.add_internal(self, MeshInstance3D.new())
		var mesh := BoxMesh.new()
		mesh.size = size
		_preview.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.2, 0.9, 0.4, 0.2)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_preview.material_override = mat
