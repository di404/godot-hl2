@tool
@icon("res://kit/icons/weather.svg")
class_name Weather
extends Node
## 关卡的天气：地面和墙有多湿、积水，以及墙上那道浸水留下的水渍线。
##
## kit/materials/arch 里的材质都读这几个值，所以同一关里所有的砖墙、水泥地、铁件会一起变湿。
## 一关里放一个就够了，编辑器里改了马上能看到。

## 0 是干的，1 是刚下过大雨：颜色变深，表面反光，平地上出现积水。
@export_range(0.0, 1.0, 0.01) var wetness := 0.0:
	set(value):
		wetness = value
		_apply()
## 墙上留下水渍线。
@export var flood_mark := false:
	set(value):
		flood_mark = value
		_apply()
## 水渍线的高度（世界坐标，米）。线以下的墙面颜色发灰、发黄。
@export var flood_line_height := 2.0:
	set(value):
		flood_line_height = value
		_apply()


func _ready() -> void:
	_apply()


func _apply() -> void:
	if not is_inside_tree():
		return
	RenderingServer.global_shader_parameter_set(&"world_wetness", wetness)
	RenderingServer.global_shader_parameter_set(&"flood_line", flood_line_height if flood_mark else -1000.0)
