@tool
@icon("res://kit/icons/indoor_area.svg")
class_name IndoorArea
extends Node3D
## 室内区域，看不见。放在房间正中间，把 Size 改成房间的大小。
## 里面天空的光照不进来，屋里会暗下来，灯才显得有用；里面发出的声音会带一点回声，听起来像在屋里。

## 房间的大小（米），节点原点在房间正中间。
@export var size := Vector3(6, 3, 6):
	set(value):
		size = value.abs()
		_rebuild()
## 勾选后天空的光照不进来，屋里会暗下来。
@export var darken := true:
	set(value):
		darken = value
		_rebuild()
## 屋里没有灯照到的地方有多亮。0 是全黑。
@export_range(0.0, 1.0, 0.05) var darkness_light := 0.25:
	set(value):
		darkness_light = value
		_rebuild()
## 回声有多大。0 是没有回声，大房间、空房间可以调大一些。
@export_range(0.0, 1.0, 0.05) var echo := 0.35:
	set(value):
		echo = value
		_rebuild()

const BUS := "Room"

var _probe: ReflectionProbe
var _area: Area3D
var _shape: BoxShape3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _probe == null:
		_probe = KitUtil.add_internal(self, ReflectionProbe.new())
		_probe.interior = true
		_probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		_probe.ambient_color = Color(0.35, 0.38, 0.45)
		_probe.update_mode = ReflectionProbe.UPDATE_ONCE
		_area = KitUtil.add_internal(self, Area3D.new())
		# Sounds look for reverb areas on layer 1.
		_area.collision_layer = KitUtil.LAYER_WORLD
		_area.collision_mask = 0
		_area.monitoring = false
		_area.monitorable = true
		_area.reverb_bus_enabled = true
		_area.reverb_bus_name = BUS
		_area.reverb_bus_uniformity = 0.4
		_shape = BoxShape3D.new()
		var shape_node := CollisionShape3D.new()
		shape_node.shape = _shape
		_area.add_child(shape_node)
	_probe.visible = darken
	_probe.size = size
	_probe.ambient_color_energy = darkness_light
	_shape.size = size
	_area.reverb_bus_amount = echo
	if not Engine.is_editor_hint():
		_ensure_bus()


# The echo needs an audio bus with a reverb on it. Make one the first time.
static func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) != -1:
		return
	var index := AudioServer.bus_count
	AudioServer.add_bus(index)
	AudioServer.set_bus_name(index, BUS)
	AudioServer.set_bus_send(index, "Master")
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.6
	reverb.damping = 0.5
	reverb.spread = 0.8
	reverb.wet = 0.6
	reverb.dry = 0.0
	AudioServer.add_bus_effect(index, reverb)
