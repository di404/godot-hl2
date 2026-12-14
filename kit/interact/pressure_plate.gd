@tool
@icon("res://kit/icons/pressure_plate.svg")
class_name PressurePlate
extends StaticBody3D
## 压力板。上面压着的东西够重时就会被压下去，东西拿走后又会弹起来。
##
## 适合做物理谜题：比如要把几个箱子搬到板子上才能打开门。
## 压下时 Targets 里的节点会收到 On Press 动作；弹起时收到 On Release 动作。
## 同时会发出 pressed 和 released 信号。

signal pressed
signal released

## 板子的大小（宽、长），单位是米。
@export var size := Vector2(1.4, 1.4):
	set(value):
		size = value
		_rebuild()
## 至少要压上多重的东西才会被压下（千克）。
@export var required_mass := 20.0
## 玩家站上去算不算。玩家按 70 千克计算。
@export var count_player := true
## 压下时要通知的节点。
@export var targets: Array[Node] = []:
	set(value):
		targets = value
		update_configuration_warnings()
## 压下时的动作。
@export var on_press: KitUtil.Action = KitUtil.Action.ACTIVATE
## 弹起时的动作。
@export var on_release: KitUtil.Action = KitUtil.Action.DEACTIVATE
## 勾选后压下一次就一直保持压下，不会再弹起。
@export var stay_pressed := false
## 板子的颜色。
@export var color := Color(0.85, 0.65, 0.15):
	set(value):
		color = value
		_rebuild()

var is_pressed := false

var _base: MeshInstance3D
var _pad: MeshInstance3D
var _shape: CollisionShape3D
var _sensor: Area3D
var _pad_tween: Tween

const PLAYER_MASS := 70.0
const PAD_UP := 0.06
const PAD_DOWN := 0.02


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	_sensor = KitUtil.add_internal(self, Area3D.new())
	_sensor.collision_layer = 0
	_sensor.collision_mask = KitUtil.LAYER_PLAYER | KitUtil.LAYER_PROPS
	_sensor.monitorable = false
	var sensor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Tall enough to count things stacked on top of each other.
	box.size = Vector3(size.x - 0.05, 1.6, size.y - 0.05)
	sensor_shape.shape = box
	sensor_shape.position.y = 0.9
	_sensor.add_child(sensor_shape)


## The total weight resting on the plate right now, in kilograms.
func get_weight() -> float:
	if _sensor == null:
		return 0.0
	var total := 0.0
	var player := KitUtil.find_player(get_tree()) as Player
	var held: Node = player._held if player else null
	for body in _sensor.get_overlapping_bodies():
		if body is RigidBody3D:
			# Something the player is carrying does not press the plate.
			if body != held:
				total += body.mass
		elif count_player and body.is_in_group("player"):
			total += PLAYER_MASS
	return total


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _sensor == null:
		return
	var heavy_enough := get_weight() >= required_mass
	if heavy_enough and not is_pressed:
		is_pressed = true
		_move_pad(PAD_DOWN)
		KitUtil.send(targets, on_press)
		pressed.emit()
	elif not heavy_enough and is_pressed and not stay_pressed:
		is_pressed = false
		_move_pad(PAD_UP)
		KitUtil.send(targets, on_release)
		released.emit()


func _move_pad(y: float) -> void:
	if _pad == null:
		return
	if _pad_tween:
		_pad_tween.kill()
	_pad_tween = create_tween()
	_pad_tween.tween_property(_pad, "position:y", y, 0.15)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _base == null:
		_base = KitUtil.add_internal(self, MeshInstance3D.new())
		_pad = KitUtil.add_internal(self, MeshInstance3D.new())
		_shape = KitUtil.add_internal(self, CollisionShape3D.new())
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(size.x + 0.1, 0.04, size.y + 0.1)
	_base.mesh = base_mesh
	_base.position.y = 0.02
	_base.material_override = KitUtil.color_material(Color(0.22, 0.22, 0.24))
	var pad_mesh := BoxMesh.new()
	pad_mesh.size = Vector3(size.x, 0.06, size.y)
	_pad.mesh = pad_mesh
	_pad.position.y = PAD_DOWN if is_pressed else PAD_UP
	_pad.material_override = KitUtil.color_material(color)
	# The collision stays low and flat so things rest on it without bouncing.
	var box := BoxShape3D.new()
	box.size = Vector3(size.x + 0.1, 0.05, size.y + 0.1)
	_shape.shape = box
	_shape.position.y = 0.025


func _get_configuration_warnings() -> PackedStringArray:
	if targets.is_empty() and get_signal_connection_list("pressed").is_empty():
		return ["Targets 是空的：在这里添加压力板要控制的东西，比如门。"]
	return []
