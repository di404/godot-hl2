@tool
@icon("res://kit/icons/lamp.svg")
class_name HangingLamp
extends Lamp
## 用电线吊在天花板上的灯。节点原点是电线挂在天花板上的点。
##
## 被东西碰到、被推或附近爆炸时它会晃起来，影子跟着晃，灯也会闪一下。

## Inputs added to the ones of Lamp.
const MORE_INPUTS: Array[StringName] = [&"swing"]

# How far above the shade's origin the cord meets it.
const CORD_TOP := 0.2
const BLINK_GAP_MS := 800

## 电线有多长，也就是灯罩离天花板多远。
@export_range(0.2, 5.0, 0.05, "or_greater", "suffix:m") var cord_length := 1.0:
	set(value):
		cord_length = value
		if is_node_ready():
			_shade.position.y = -cord_length
			_stretch_cord()

@onready var _shade: RigidBody3D = $Shade
@onready var _cord: Node3D = _shade.find_child("Cord")

var _next_blink_ms := 0


func _ready() -> void:
	super()
	cord_length = cord_length
	set_process(false)
	if Engine.is_editor_hint():
		return
	_shade.body_entered.connect(_on_bumped)
	# Only follow the shade while it swings.
	_shade.sleeping_state_changed.connect(func() -> void:
		set_process(not _shade.sleeping)
		_stretch_cord())
	set_process(not _shade.sleeping)


func _process(_delta: float) -> void:
	_stretch_cord()


## 推一下让它晃起来。参数是推的方向和力度，比如 Vector3(2, 0, 0)。
func swing(push := Vector3(2, 0, 0)) -> void:
	_shade.apply_central_impulse(push)


func _on_bumped(_body: Node) -> void:
	if Time.get_ticks_msec() >= _next_blink_ms:
		_next_blink_ms = Time.get_ticks_msec() + BLINK_GAP_MS
		blink()


# Stretches the cord from the ceiling to the top of the shade.
func _stretch_cord() -> void:
	if _cord == null:
		return
	var top := global_position
	var bottom := _shade.global_position + _shade.global_basis.y * CORD_TOP
	var length := maxf(top.distance_to(bottom), 0.01)
	var up := (top - bottom) / length
	var side := up.cross(Vector3.FORWARD)
	if side.length_squared() < 0.01:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	_cord.global_transform = Transform3D(Basis(side, up, side.cross(up)).scaled(Vector3(1, length, 1)), (top + bottom) * 0.5)
