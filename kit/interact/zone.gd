@tool
@abstract
class_name Zone
extends Area3D
## 一块看不见的盒子区域：触发区、存档点、室内区和水都是它。
##
## 选中后在 3D 视图里拖动盒子上的圆点就能调整大小，也可以直接改 Size。

## 盒子的宽、高、深。触发区、存档点和室内区从节点原点往上长，水从水面往下长。
@export var size := Vector3(2, 2, 2):
	set(value):
		size = value.max(Vector3.ONE * 0.1)
		if is_node_ready():
			_fit()
			update_gizmos()

@onready var _shape: CollisionShape3D = $Shape


func _ready() -> void:
	_fit()


## Is the point inside the box?
func has_point(point: Vector3) -> bool:
	var local := _shape.global_transform.affine_inverse() * point
	var half := size * 0.5
	return absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z


## What this kind of zone is called in the editor, like 触发区.
func get_kind_name() -> String:
	return "区域"


## The colour the editor draws this kind of zone in.
func get_editor_color() -> Color:
	return Color(1.0, 0.55, 0.1)


## False for zones as big as a room: the editor only outlines them, so they do not tint everything inside.
func is_filled_in_editor() -> bool:
	return true


## True when the box hangs below the origin, as water does under its surface.
func hangs_down() -> bool:
	return false


## Called after the box changes size, to fit anything that follows it.
func _resized() -> void:
	pass


func _fit() -> void:
	var box := _shape.shape as BoxShape3D
	if box == null:
		return
	box.size = size
	_shape.position = Vector3(0, size.y * (-0.5 if hangs_down() else 0.5), 0)
	_resized()
