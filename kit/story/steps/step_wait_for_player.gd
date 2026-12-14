@tool
@icon("res://kit/icons/step_wait_for_player.svg")
class_name StepWaitForPlayer
extends SequenceStep
## 等玩家走到某个东西旁边（也可以要求玩家看着它），再进入下一步。
## 适合“角色说完‘跟我来’走到门口，等玩家过来再开门”这样的演出。
## 注意：前面如果用 StepLockPlayer 锁住了玩家，要先解锁，不然玩家走不过来。

## 玩家要走到哪个东西旁边，比如一个角色或一个 Marker3D。
@export var target: Node3D:
	set(value):
		target = value
		update_configuration_warnings()
## 玩家离它多近（米）才算到了。
@export var distance := 3.0
## 勾选后，玩家还得看着它才算数。
@export var must_look := false


func run(sequence: Sequence) -> void:
	if target == null:
		return
	while is_inside_tree():
		var player := sequence.get_player() as Node3D
		if player and is_instance_valid(target) and is_player_there(player):
			return
		await get_tree().physics_frame


## True when the player is close enough (and looking at the target, if asked).
func is_player_there(player: Node3D) -> bool:
	var to_target := target.global_position - player.global_position
	to_target.y = 0.0
	if to_target.length() > distance:
		return false
	if not must_look:
		return true
	var camera: Camera3D = player.get("camera")
	if camera == null:
		return true
	var look_point := target.global_position + Vector3.UP * 1.0
	var dir := (look_point - camera.global_position).normalized()
	return (-camera.global_basis.z).dot(dir) > cos(deg_to_rad(25.0))


func _step_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if target == null:
		w.append("请设置 Target：玩家要走到哪个东西旁边。")
	return w
