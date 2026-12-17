@tool
@icon("res://kit/icons/seesaw.svg")
class_name Seesaw
extends Node3D
## 跷跷板。一块木板架在支点上，哪边重就往哪边倒。
##
## 玩家站上去会把它压下去，也可以往一头放箱子。适合做“压住一头、走上另一头”的谜题。
## 木板沿节点的 Z 方向摆放，支点在节点原点。

## 木板的长度（米）。
@export var length := 4.0:
	set(value):
		length = value
		_rebuild()
## 木板的宽度（米）。
@export var width := 1.0:
	set(value):
		width = value
		_rebuild()
## 支点的高度（米），也就是木板中间离地面多高。
@export var pivot_height := 0.5:
	set(value):
		pivot_height = value
		_rebuild()
## 木板最多能倾斜多少度。
@export_range(1, 60) var max_tilt := 20.0
## 木板的重量（千克）。越轻越容易被压动。
@export var plank_mass := 15.0
## 木板的颜色（木纹会保留，颜色叠在上面）。
@export var color := Color(0.62, 0.45, 0.27):
	set(value):
		color = value
		_rebuild()

const THICKNESS := 0.1
const MODEL := preload("res://kit/models/seesaw.gltf")
# Measurements of the Blender file: the plank is 1 m wide and 4 m long, its pivot tube sits
# this far below the plank's middle, and the stand's pivot is this high off the ground.
const MODEL_LENGTH := 4.0
const MODEL_PIVOT_DROP := -0.0425
const MODEL_STAND_PIVOT := 0.405

## The moving plank. Created when the game starts.
var plank: RigidBody3D

var _preview: Array[Node] = []


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for node in _preview:
		node.queue_free()
	_preview.clear()
	if plank:
		plank.queue_free()
		plank = null

	var parts := MODEL.instantiate()
	# Pivot stand: two steel trestles under the middle of the plank.
	var stand := StaticBody3D.new()
	stand.collision_layer = KitUtil.LAYER_WORLD
	stand.collision_mask = 0
	var stand_height := maxf(pivot_height - 0.05, 0.05)
	_add_shape(stand, Vector3(width * 0.8, stand_height, 0.3), Vector3(0, stand_height * 0.5, 0))
	_add_part(parts, "Stand", stand, Vector3(width, pivot_height / MODEL_STAND_PIVOT, 1), Vector3.ZERO)
	KitUtil.add_internal(self, stand)
	_preview.append(stand)

	if Engine.is_editor_hint():
		# In the editor just show where the plank sits.
		var holder := Node3D.new()
		holder.position.y = pivot_height
		_add_part(parts, "Plank", holder, Vector3(width, 1, length / MODEL_LENGTH), Vector3(0, -MODEL_PIVOT_DROP, 0))
		KitUtil.add_internal(self, holder)
		_preview.append(holder)
		parts.free()
		return

	plank = RigidBody3D.new()
	plank.name = "Plank"
	plank.mass = plank_mass
	plank.collision_layer = KitUtil.LAYER_PROPS
	plank.collision_mask = KitUtil.LAYER_WORLD | KitUtil.LAYER_PLAYER | KitUtil.LAYER_PROPS
	plank.angular_damp = 1.0
	plank.can_sleep = false
	# Lets the player know this one is meant to swing under their feet.
	plank.set_meta("kit_hinged", true)
	# The plank turns around the pivot tube under its middle, so the boards sit just above the body's origin.
	var top := 0.06 - MODEL_PIVOT_DROP
	_add_shape(plank, Vector3(width, THICKNESS, length), Vector3(0, top - THICKNESS * 0.5, 0))
	_add_part(parts, "Plank", plank, Vector3(width, 1, length / MODEL_LENGTH), Vector3(0, -MODEL_PIVOT_DROP, 0))
	parts.free()
	plank.position.y = pivot_height
	KitUtil.add_internal(self, plank)
	# The plank must not hit its own stand.
	plank.add_collision_exception_with(stand)

	var hinge := HingeJoint3D.new()
	hinge.position.y = pivot_height
	# A hinge turns around its local Z axis; point that along our X axis.
	hinge.rotation_degrees = Vector3(0, 90, 0)
	KitUtil.add_internal(self, hinge)
	hinge.node_a = hinge.get_path_to(stand)
	hinge.node_b = hinge.get_path_to(plank)
	hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, deg_to_rad(-max_tilt))
	hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(max_tilt))


## How far the plank is tilted right now, in degrees. Positive means the +Z end is down.
func get_tilt() -> float:
	if plank == null:
		return 0.0
	var local := global_basis.inverse() * plank.global_basis
	return rad_to_deg(local.get_euler().x)


# Moves a part of the Blender file (the plank or the stand) under a body, scaled to fit.
func _add_part(parts: Node, part: String, body: Node3D, part_scale: Vector3, offset: Vector3) -> void:
	var source := KitUtil.find_part(parts, part)
	if source == null:
		return
	KitUtil.take_part(source)
	source.transform = Transform3D(Basis.from_scale(part_scale), offset)
	body.add_child(source)
	KitUtil.paint(source, color)


func _add_shape(body: CollisionObject3D, size: Vector3, offset: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = offset
	body.add_child(shape)
