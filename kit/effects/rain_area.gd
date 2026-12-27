@tool
@icon("res://kit/icons/rain.svg")
class_name RainArea
extends Node3D
## 一块下雨的区域：雨丝从盒子顶上落到底下。放在窗外、天窗的破洞下面，或者整个室外。
##
## 原点在盒子底面中心。雨滴的数量跟着盒子的大小和 Intensity 一起变，所以盒子放大了雨不会变稀。

## 雨区的大小（米）：宽、高、深。
@export var size := Vector3(10, 12, 10):
	set(value):
		size = value
		_apply()
## 雨下得多大。1 是大雨，0.2 是零星的滴水。
@export_range(0.0, 3.0, 0.05) var intensity := 1.0:
	set(value):
		intensity = value
		_apply()
## 雨落下的速度（米/秒）。
@export_range(1.0, 20.0, 0.5) var fall_speed := 9.0:
	set(value):
		fall_speed = value
		_apply()
## 风把雨吹偏的方向和力度。
@export var wind := Vector3(0.6, 0, 0.2):
	set(value):
		wind = value
		_apply()

@onready var _drops: GPUParticles3D = $Drops


func _ready() -> void:
	_apply()


func _apply() -> void:
	if not is_node_ready():
		return
	var mat := _drops.process_material as ParticleProcessMaterial
	mat.emission_box_extents = Vector3(size.x * 0.5, 0.1, size.z * 0.5)
	mat.direction = (Vector3.DOWN * fall_speed + wind).normalized()
	mat.initial_velocity_min = fall_speed * 0.9
	mat.initial_velocity_max = fall_speed * 1.1
	_drops.position = Vector3(0, size.y, 0)
	_drops.lifetime = size.y / fall_speed
	_drops.amount = clampi(int(size.x * size.z * intensity * 6.0), 8, 20000)
	_drops.visibility_aabb = AABB(Vector3(-size.x * 0.5 - 2.0, -size.y - 1.0, -size.z * 0.5 - 2.0), Vector3(size.x + 4.0, size.y + 2.0, size.z + 4.0))
