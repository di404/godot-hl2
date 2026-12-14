@tool
@icon("res://kit/icons/step_move.svg")
class_name StepMove
extends SequenceStep
## 把一个物体平滑地移动到另一个位置，比如让角色走过来、让箱子升起、让车开走。
## 目标位置用一个 Marker3D 标出来最方便。

## 要移动的物体。
@export var node: Node3D:
	set(value):
		node = value
		update_configuration_warnings()
## 要移动到哪里。通常用一个 Marker3D。
@export var to: Node3D:
	set(value):
		to = value
		update_configuration_warnings()
## 移动要花几秒。
@export var duration := 2.0
## 同时把朝向也转成和目标一样。
@export var match_rotation := true
## 勾选后开头和结尾会慢一点，看起来更自然。
@export var smooth := true
## 勾选后会像人走路一样：先转身朝向要去的方向，走的时候身体轻轻上下起伏，到了再转成目标的朝向。适合让角色走过来。
@export var walk := false

const STRIDE := 0.7
const BOB := 0.05
const TURN_TIME := 0.35


func run(_sequence: Sequence) -> void:
	if node == null or to == null:
		push_warning("%s: 请先设置 Node 和 To。" % name)
		return
	if walk:
		await _walk()
		return
	var tween := node.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if smooth:
		tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.set_parallel(true)
	tween.tween_property(node, "global_position", to.global_position, maxf(duration, 0.01))
	if match_rotation:
		var target_q := to.global_basis.get_rotation_quaternion()
		var start_q := node.global_basis.get_rotation_quaternion()
		var scale := node.global_basis.get_scale()
		tween.tween_method(func(t: float) -> void:
			node.global_basis = Basis(start_q.slerp(target_q, t)).scaled(scale), 0.0, 1.0, maxf(duration, 0.01))
	await tween.finished


func _walk() -> void:
	var start := node.global_position
	var end := to.global_position
	var scale := node.global_basis.get_scale()
	var start_q := node.global_basis.get_rotation_quaternion()
	var flat := Vector3(end.x - start.x, 0.0, end.z - start.z)
	var distance := start.distance_to(end)
	var tween := node.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var face_q := start_q
	if flat.length() > 0.01:
		# Turn to face where we are going first.
		face_q = Basis.looking_at(flat).get_rotation_quaternion()
		tween.tween_method(func(t: float) -> void:
			node.global_basis = Basis(start_q.slerp(face_q, t)).scaled(scale), 0.0, 1.0, TURN_TIME)
	var move := tween.tween_method(func(t: float) -> void:
		var pos := start.lerp(end, t)
		pos.y += absf(sin(distance * t / STRIDE * PI)) * BOB
		node.global_position = pos, 0.0, 1.0, maxf(duration, 0.01))
	if smooth:
		move.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if match_rotation:
		var target_q := to.global_basis.get_rotation_quaternion()
		tween.tween_method(func(t: float) -> void:
			node.global_basis = Basis(face_q.slerp(target_q, t)).scaled(scale), 0.0, 1.0, TURN_TIME)
	await tween.finished


func _step_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if node == null or to == null:
		w.append("请设置 Node（要移动的东西）和 To（移动到哪里，通常是一个 Marker3D）。")
	return w
