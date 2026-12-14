@tool
@icon("res://kit/icons/push_button.svg")
class_name PushButton
extends StaticBody3D
## 按钮。玩家看着它按 E 就会按下。
##
## 按下时，Targets 列表里的每个节点都会收到 Action 指定的动作，
## 比如让门打开、让演出开始、让灯亮起或熄灭。同时还会发出 pressed 信号，
## 需要写代码时可以连接这个信号。
## 按钮的正面朝向节点的 -Z 方向（也就是 Godot 里物体的“前方”）。

signal pressed

## 按下时要通知的节点。可以是门、演出、灯，或者任何有 activate/deactivate/toggle 方法的节点。
## 没有这些方法的节点会被显示或隐藏。
@export var targets: Array[Node] = []:
	set(value):
		targets = value
		update_configuration_warnings()
## 要做的动作。Toggle 是开关切换，Activate 是打开，Deactivate 是关闭。
@export var action: KitUtil.Action = KitUtil.Action.TOGGLE
## 勾选后按钮只能按一次。
@export var one_shot := false
## 两次按下之间至少要隔几秒。
@export var cooldown := 0.5
## 按钮被禁用时不能按，也不会显示提示。
@export var disabled := false
## 看着按钮时屏幕上显示的提示。
@export var prompt := "按下"

@export_group("Look")
## 按钮的边长（米）。
@export var size := 0.18:
	set(value):
		size = value
		_rebuild()
## 按钮颜色。
@export var color := Color(0.85, 0.18, 0.12):
	set(value):
		color = value
		_rebuild()
## 按下时播放的声音（可以不填）。
@export var press_sound: AudioStream = preload("res://kit/sounds/button.wav")

var _used := false
var _cooling := false
var _cap: MeshInstance3D
var _base: MeshInstance3D
var _shape: CollisionShape3D
var _audio: AudioStreamPlayer3D


func _ready() -> void:
	_rebuild()
	if not Engine.is_editor_hint():
		_audio = KitUtil.add_internal(self, AudioStreamPlayer3D.new())


func can_interact(_player: Node) -> bool:
	return not disabled and not _cooling and not (one_shot and _used)


func get_interact_prompt() -> String:
	return prompt


func interact(_player: Node) -> void:
	press()


## Presses the button from code, the same as the player pressing it.
func press() -> void:
	if not can_interact(null):
		return
	_used = true
	_cooling = true
	if _audio and press_sound:
		_audio.stream = press_sound
		_audio.play()
	_animate_press()
	KitUtil.send(targets, action)
	pressed.emit()
	await get_tree().create_timer(maxf(cooldown, 0.05), false).timeout
	_cooling = false


func _animate_press() -> void:
	if _cap == null:
		return
	var rest := _cap.position
	var tween := create_tween()
	tween.tween_property(_cap, "position:z", -0.03, 0.06)
	tween.tween_interval(0.12)
	tween.tween_property(_cap, "position:z", rest.z, 0.15)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if KitUtil.has_custom_shape(self):
		for n in [_cap, _base, _shape]:
			if n:
				n.queue_free()
		_cap = null
		_base = null
		_shape = null
		return
	if _cap == null:
		_base = KitUtil.add_internal(self, MeshInstance3D.new())
		_cap = KitUtil.add_internal(self, MeshInstance3D.new())
		_shape = KitUtil.add_internal(self, CollisionShape3D.new())
	var plate := size * 1.7
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(plate, plate, 0.04)
	_base.mesh = base_mesh
	_base.material_override = KitUtil.color_material(Color(0.2, 0.2, 0.22))
	_base.position = Vector3(0, 0, -0.02)
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(size, size, 0.06)
	_cap.mesh = cap_mesh
	_cap.material_override = KitUtil.color_material(color)
	_cap.position = Vector3(0, 0, -0.06)
	var shape := BoxShape3D.new()
	shape.size = Vector3(plate, plate, 0.1)
	_shape.shape = shape
	_shape.position = Vector3(0, 0, -0.05)


func _get_configuration_warnings() -> PackedStringArray:
	if targets.is_empty() and get_signal_connection_list("pressed").is_empty():
		return ["Targets 是空的：在这里添加按钮要控制的东西，比如门、灯或演出。"]
	return []
