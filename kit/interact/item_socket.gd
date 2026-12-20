@tool
@icon("res://kit/icons/item_socket.svg")
class_name ItemSocket
extends Area3D
## 插槽：只收某一种东西，比如电箱里的保险丝座、门边的电池槽。
##
## 对的东西碰到插槽（拿在手里凑过去也行）就会被吸进去卡好，然后触发“放进去时”。
## 收哪种东西看 Accepts：道具的节点组里有这个名字才收，比如保险丝道具在 fuse 组里。
## 子节点 Snap 是东西卡好以后的位置和朝向。

## 东西放进去时，带着那个东西。
signal inserted(item: Node3D)
## 东西被取出来时。
signal removed

const INPUTS: Array[StringName] = [&"eject", &"lock", &"unlock"]

## 收哪种东西：道具所在的节点组的名字。
@export var accepts := &"fuse":
	set(value):
		accepts = value
		update_configuration_warnings()
## 勾选后，放进去的东西就拿不出来了。
@export var keep_item := true
## 锁住时什么都放不进去。
@export var locked := false
## 连线：东西放进去或取出来时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

## The thing in the socket, or null.
var item: RigidBody3D

@onready var _snap: Node3D = $Snap
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	collision_layer = 0
	collision_mask = Layers.PROPS
	body_entered.connect(_on_body_entered)


## 把里面的东西弹出来。
func eject() -> void:
	if item == null:
		return
	var body := item
	item = null
	body.freeze = false
	if body is PhysicsProp:
		body.can_pick_up = true
	body.apply_central_impulse(global_basis.z * 0.6 * body.mass)
	removed.emit()


## 锁住，什么都放不进去。
func lock() -> void:
	locked = true


## 解锁。
func unlock() -> void:
	locked = false


## True when the socket takes this body.
func accepts_body(body: Node) -> bool:
	return body is RigidBody3D and body.is_in_group(accepts)


func _on_body_entered(body: Node) -> void:
	if item or locked or not accepts_body(body):
		return
	item = body
	var hands: PlayerHands = Kit.player.hands if Kit.player else null
	if hands and hands.held == body:
		hands.drop()
	item.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	item.freeze = true
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	if keep_item and item is PhysicsProp:
		item.can_pick_up = false
	var tween := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(item, "global_transform", _snap.global_transform, 0.25)
	await tween.finished
	_sound.play()
	inserted.emit(item)


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if String(accepts).is_empty():
		problems.append("Accepts 是空的：填上它收的东西所在的节点组，比如 fuse。")
	if not has_node(^"Snap"):
		problems.append("缺少子节点 Snap，它决定东西卡好以后的位置。")
	return problems
