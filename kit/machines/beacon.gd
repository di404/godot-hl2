@tool
@icon("res://kit/icons/beacon.svg")
class_name Beacon
extends Node3D
## 旋转警示灯：灯罩里的光一圈一圈地扫过墙面，提醒附近有危险或有机器在动。
##
## 子节点 Spinner 会绕 Y 轴转，它下面的两盏聚光灯背对背照出去。

const INPUTS: Array[StringName] = [&"turn_on", &"turn_off", &"toggle"]

## 关卡开始时就亮着。
@export var on := true:
	set(value):
		on = value
		if is_node_ready():
			_show()
## 灯光颜色。
@export var color := Color(1.0, 0.55, 0.1):
	set(value):
		color = value
		if is_node_ready():
			_show()
## 每秒转几圈。
@export_range(0.1, 5.0, 0.05) var turns_per_second := 1.0

@onready var _spinner: Node3D = $Spinner
const DOME_LIT := preload("res://kit/machines/beacon_dome_lit.tres")

@onready var _dome: Node = find_child("Dome")


func _ready() -> void:
	_show()


## 打开。
func turn_on() -> void:
	on = true


## 关掉。
func turn_off() -> void:
	on = false


## 亮着就关，关着就开。
func toggle() -> void:
	on = not on


func _process(delta: float) -> void:
	if on and not Engine.is_editor_hint():
		_spinner.rotate_y(TAU * turns_per_second * delta)


func _show() -> void:
	for light in _spinner.get_children():
		if light is Light3D:
			light.visible = on
			light.light_color = color
	if _dome is GeometryInstance3D:
		_dome.material_override = DOME_LIT if on else null
	set_process(on)
