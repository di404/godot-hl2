@tool
@icon("res://kit/icons/indoor_area.svg")
class_name IndoorArea
extends Zone
## 室内区域，看不见。把它的盒子调到刚好盖住房间。
##
## 里面天空的光照不进来，屋里会暗下来，灯才显得有用；里面的声音带一点回声。
## 屋里有多暗在子节点 Darkness 的 Ambient Color Energy 上调，回声大小在本节点的 Reverb Bus 一栏调。

@onready var _darkness: ReflectionProbe = $Darkness


func _ready() -> void:
	super()
	add_to_group(&"indoor_area")


## How much echo there is at a point: the room's reverb amount, or -1 outdoors.
static func echo_at(tree: SceneTree, point: Vector3) -> float:
	for area: IndoorArea in tree.get_nodes_in_group(&"indoor_area"):
		if area.has_point(point):
			return area.reverb_bus_amount
	return -1.0


func _resized() -> void:
	if _darkness:
		_darkness.position = _shape.position
		_darkness.size = size


func get_kind_name() -> String:
	return "室内区"


func is_filled_in_editor() -> bool:
	return false


func get_editor_color() -> Color:
	return Color(0.55, 0.45, 1.0)
