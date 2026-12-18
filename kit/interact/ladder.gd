@tool
@icon("res://kit/icons/ladder.svg")
class_name Ladder
extends Area3D
## 梯子。玩家贴着它往前走就会爬上去，低头往前走是往下爬，按空格从梯子上跳开。
##
## 节点原点在梯子底部正中间，正面朝 -Z，玩家站在这一边爬。
## 现成的有 2 米、3 米、4 米三种，挑一架和平台差不多高的靠墙放就行。

## 爬梯子的速度（米/秒）。
@export var climb_speed := 3.0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


## Where the player leaves the ladder when jumping off it.
func get_jump_off_direction() -> Vector3:
	return Vector3(-global_basis.z.x, 0.0, -global_basis.z.z).normalized()


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		body.enter_ladder(self)


func _on_body_exited(body: Node3D) -> void:
	if body is Player:
		body.exit_ladder(self)
