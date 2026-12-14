@tool
class_name StepMove
extends SequenceStep
## 把一个物体平滑地移动到另一个位置，比如让角色走过来、让箱子升起、让车开走。
## 目标位置用一个 Marker3D 标出来最方便。

## 要移动的物体。
@export var node: Node3D
## 要移动到哪里。通常用一个 Marker3D。
@export var to: Node3D
## 移动要花几秒。
@export var duration := 2.0
## 同时把朝向也转成和目标一样。
@export var match_rotation := true
## 勾选后开头和结尾会慢一点，看起来更自然。
@export var smooth := true


func run(_sequence: Sequence) -> void:
	if node == null or to == null:
		push_warning("%s: 请先设置 Node 和 To。" % name)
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
