@tool
@icon("res://kit/icons/wall_sign.svg")
class_name WallSign
extends Node3D
## 告示牌，可以挂在墙上，也有立在杆子上的。文字写在正面（+Z 方向）。
##
## 现成的有小、中、大三种墙牌和一种立牌。字的颜色、大小直接在子节点 Text 上调。

## 牌子上的文字。按回车换行，太长会自动折行。
@export_multiline var text := "":
	set(value):
		text = value
		if is_node_ready():
			_label.text = text
## 牌子的颜色。
@export var color := Color(0.13, 0.15, 0.17):
	set(value):
		color = value
		if is_node_ready():
			Paint.apply($Model, color)

@onready var _label: Label3D = $Text


func _ready() -> void:
	_label.text = text
	Paint.apply($Model, color)
