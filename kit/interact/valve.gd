@tool
@icon("res://kit/icons/valve.svg")
class_name Valve
extends StaticBody3D
## 阀门（转轮）。玩家看着它按住 E 就会转动，松手就停。转满以后，Targets 里的东西会收到 Action 指定的动作，和按钮一样。
##
## Targets 里的门（Door）不用等转满：转多少，门就开多少。用滑动门当卷帘门或闸门，
## 就能做出“边转阀门，铁门边慢慢升起来”的效果。
## 阀门的正面朝向节点的 -Z 方向，和按钮一样。

## 转满时发出。需要写代码时可以连接这个信号。
signal turned

## 要控制的东西。门会跟着转动慢慢打开；其他东西（灯、演出等）在转满时收到 Action。
@export var targets: Array[Node] = []:
	set(value):
		targets = value
		update_configuration_warnings()
## 转满时对门以外的东西做什么。Toggle 是开关切换，Activate 是打开，Deactivate 是关闭。
@export var action: KitUtil.Action = KitUtil.Action.ACTIVATE
## 要转几圈才算转满。
@export_range(0.25, 10.0, 0.25) var turns := 1.5
## 转一圈要几秒。数字越大越费劲。
@export_range(0.2, 10.0, 0.1, "suffix:s") var seconds_per_turn := 1.2
## 勾选后，玩家松手时阀门会慢慢转回去，门也跟着关上；转满以后就不会再转回去了。
@export var springs_back := false
## 看着阀门时屏幕上显示的提示，前面会自动加上按键。
@export var prompt := "按住转动"

@export_group("Look")
## 转轮的半径（米）。
@export_range(0.1, 1.0, 0.01, "suffix:m") var radius := 0.28:
	set(value):
		radius = value
		_rebuild()
## 转轮的颜色。
@export var color := Color(0.7, 0.18, 0.12):
	set(value):
		color = value
		_rebuild()
## 转动时一直播放的吱吱声。
@export var turn_sound: AudioStream = preload("res://kit/sounds/valve.wav")
## 转满时的一声“咔”。
@export var done_sound: AudioStream = preload("res://kit/sounds/impact_metal.wav")

## 转了多少，从 0（没转）到 1（转满）。
var progress := 0.0

var _turner: Node3D # the player who is turning it right now
var _done := false
var _wheel: Node3D
var _parts: Array[Node] = []
var _shape: CollisionShape3D
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	_audio = KitUtil.add_internal(self, AudioStreamPlayer3D.new())
	_audio.stream = turn_sound
	_audio.volume_db = -4.0


func can_interact(_player: Node) -> bool:
	return not _done


func get_interact_prompt() -> String:
	return prompt


func interact(player: Node) -> void:
	if not _done:
		_turner = player as Node3D


## True once the wheel has been turned all the way.
func is_done() -> bool:
	return _done


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _done:
		return
	var speed := 1.0 / maxf(turns * seconds_per_turn, 0.05)
	var before := progress
	if _turner and _still_turning():
		progress = minf(progress + delta * speed, 1.0)
	else:
		_turner = null
		if springs_back:
			progress = maxf(progress - delta * speed * 1.5, 0.0)
	if progress != before:
		_apply_progress()
		if _audio and turn_sound and not _audio.playing:
			_audio.pitch_scale = 1.0 if progress > before else 0.85
			_audio.play(randf() * 1.0)
	elif _audio and _audio.playing:
		_audio.stop()
	if progress >= 1.0:
		_finish()


# The player keeps turning while the use key is held and the wheel is still in front of them.
func _still_turning() -> bool:
	if not is_instance_valid(_turner) or _turner.get("input_locked"):
		return false
	if not Input.is_action_pressed("interact"):
		return false
	if _turner.has_method("get_aim"):
		var hit: Dictionary = _turner.get_aim()
		return not hit.is_empty() and hit.collider == self
	return true


func _apply_progress() -> void:
	if _wheel:
		_wheel.rotation.z = -progress * turns * TAU
	for target in targets:
		if is_instance_valid(target) and target.has_method("set_open_amount"):
			target.set_open_amount(progress)


func _finish() -> void:
	_done = true
	_turner = null
	if _audio:
		_audio.stop()
		if done_sound:
			_audio.stream = done_sound
			_audio.pitch_scale = 0.8
			_audio.play()
	var others: Array[Node] = []
	for target in targets:
		if is_instance_valid(target) and not target.has_method("set_open_amount"):
			others.append(target)
	KitUtil.send(others, action)
	turned.emit()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for part in _parts:
		if is_instance_valid(part):
			part.queue_free()
	_parts.clear()
	_wheel = null
	_shape = null
	if KitUtil.has_custom_shape(self):
		return
	var metal := KitUtil.color_material(Color(0.25, 0.26, 0.28))
	var paint := KitUtil.color_material(color)
	# A short stem out of the wall
	var stem := MeshInstance3D.new()
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.035
	stem_mesh.bottom_radius = 0.035
	stem_mesh.height = 0.14
	stem.mesh = stem_mesh
	stem.material_override = metal
	stem.rotation.x = PI * 0.5
	stem.position = Vector3(0, 0, -0.07)
	_parts.append(KitUtil.add_internal(self, stem))
	var plate := MeshInstance3D.new()
	var plate_mesh := CylinderMesh.new()
	plate_mesh.top_radius = 0.09
	plate_mesh.bottom_radius = 0.09
	plate_mesh.height = 0.03
	plate.mesh = plate_mesh
	plate.material_override = metal
	plate.rotation.x = PI * 0.5
	plate.position = Vector3(0, 0, -0.015)
	_parts.append(KitUtil.add_internal(self, plate))
	# The wheel: a ring, two spokes and a hub. It turns around the stem.
	_wheel = KitUtil.add_internal(self, Node3D.new())
	_wheel.position = Vector3(0, 0, -0.15)
	_parts.append(_wheel)
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = radius - 0.035
	ring_mesh.outer_radius = radius
	ring.mesh = ring_mesh
	ring.material_override = paint
	ring.rotation.x = PI * 0.5
	_wheel.add_child(ring)
	for angle in [0.0, PI * 0.5]:
		var spoke := MeshInstance3D.new()
		var spoke_mesh := BoxMesh.new()
		spoke_mesh.size = Vector3(radius * 2.0 - 0.03, 0.03, 0.025)
		spoke.mesh = spoke_mesh
		spoke.material_override = paint
		spoke.rotation.z = angle
		_wheel.add_child(spoke)
	var hub := MeshInstance3D.new()
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.05
	hub_mesh.bottom_radius = 0.05
	hub_mesh.height = 0.05
	hub.mesh = hub_mesh
	hub.material_override = metal
	hub.rotation.x = PI * 0.5
	_wheel.add_child(hub)
	_wheel.rotation.z = -progress * turns * TAU
	# One round shape covers the whole wheel, so it is easy to look at.
	_shape = CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 0.2
	_shape.shape = shape
	_shape.rotation.x = PI * 0.5
	_shape.position = Vector3(0, 0, -0.1)
	_parts.append(KitUtil.add_internal(self, _shape))


func _get_configuration_warnings() -> PackedStringArray:
	if targets.is_empty() and get_signal_connection_list("turned").is_empty():
		return ["Targets 是空的：在这里添加阀门要控制的东西，比如一扇滑动门（卷帘门、闸门）、灯或演出。"]
	return []
