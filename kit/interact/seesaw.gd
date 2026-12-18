@tool
@icon("res://kit/icons/seesaw.svg")
class_name Seesaw
extends Node3D
## 跷跷板。一块木板架在支架上，哪头重就往哪头倒。
##
## 玩家站上去会把它压下去，也可以往一头放箱子。木板沿 Z 方向摆放。
## 木板的重量和阻尼在子节点 Plank 上调，能倾斜多少度在 Hinge 上调。

## 木板的 +Z 那头压到底时。
signal tipped_forward
## 木板的 -Z 那头压到底时。
signal tipped_back

## 连线：木板一头压到底时，让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

@onready var _plank: RigidBody3D = $Plank
@onready var _hinge: HingeJoint3D = $Hinge

var _side := 0


func _ready() -> void:
	if Engine.is_editor_hint():
		set_physics_process(false)
		return
	Output.bind_all(self, outputs)


func _physics_process(_delta: float) -> void:
	if _plank.sleeping:
		return
	var limit := rad_to_deg(_hinge.get_param(HingeJoint3D.PARAM_LIMIT_UPPER))
	var tilt := get_tilt()
	var side := 0
	if tilt > limit - 2.0:
		side = 1
	elif tilt < -limit + 2.0:
		side = -1
	if side != _side:
		_side = side
		if side == 1:
			tipped_forward.emit()
		elif side == -1:
			tipped_back.emit()


## How far the plank leans, in degrees. Positive means the +Z end is down.
func get_tilt() -> float:
	return rad_to_deg((global_basis.inverse() * _plank.global_basis).get_euler().x)


func _get_configuration_warnings() -> PackedStringArray:
	return Output.check(self, outputs)
