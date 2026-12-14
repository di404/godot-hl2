@tool
@icon("res://kit/icons/trigger.svg")
class_name Trigger
extends Area3D
## 触发区域。玩家走进这个盒子时触发。
##
## 编辑器里它显示成一个半透明的橙色盒子，游戏里看不见。
## 触发时 Targets 里的节点会收到 Action 指定的动作（比如开始一段演出），
## 同时发出 triggered 信号。

signal triggered

## 盒子的大小（米）。盒子以节点原点为中心。
@export var size := Vector3(2.0, 2.0, 2.0):
	set(value):
		size = value
		_rebuild()
## 触发时要通知的节点，比如一段演出、一扇门、一盏灯。
@export var targets: Array[Node] = []:
	set(value):
		targets = value
		update_configuration_warnings()
## 要做的动作。Activate 是打开或开始，Deactivate 是关闭或停止，Toggle 是切换。
@export var action: KitUtil.Action = KitUtil.Action.ACTIVATE
## 勾选后只触发一次。取消勾选的话，玩家每次走进来都会触发。
@export var once := true
## 玩家走进来后，等几秒再触发。
@export var delay := 0.0
## 取消勾选后它先不起作用，等别的按钮、触发区或演出对它发出 Activate 才开始检测。
## 比如“先按下开关，走进走廊才会触发演出”。
@export var enabled := true:
	set(value):
		enabled = value
		if not Engine.is_editor_hint():
			set_deferred("monitoring", value)
## 勾选后游戏里也能看到这个盒子，方便调试。
@export var visible_in_game := false

var _fired := false
var _shape: CollisionShape3D
var _preview: MeshInstance3D


func _init() -> void:
	collision_layer = 0
	collision_mask = KitUtil.LAYER_PLAYER
	monitorable = false


func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	body_entered.connect(_on_body_entered)
	monitoring = enabled


## Fires the trigger from code, the same as the player walking in.
func fire() -> void:
	if once and _fired:
		return
	_fired = true
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	KitUtil.send(targets, action)
	triggered.emit()


# Buttons, other triggers and scenes can switch a trigger on and off.
func activate() -> void:
	enabled = true


func deactivate() -> void:
	enabled = false


func toggle() -> void:
	enabled = not enabled


## Lets a trigger marked "once" fire again.
func reset() -> void:
	_fired = false


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		fire()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _shape == null:
		_shape = KitUtil.add_internal(self, CollisionShape3D.new())
	var box := BoxShape3D.new()
	box.size = size
	_shape.shape = box

	var show_box := Engine.is_editor_hint() or visible_in_game
	if show_box:
		if _preview == null:
			_preview = KitUtil.add_internal(self, MeshInstance3D.new())
		var mesh := BoxMesh.new()
		mesh.size = size
		_preview.mesh = mesh
		_preview.material_override = KitUtil.color_material(Color(1.0, 0.55, 0.1, 0.25))
		_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif _preview:
		_preview.queue_free()
		_preview = null


func _get_configuration_warnings() -> PackedStringArray:
	if targets.is_empty() and get_signal_connection_list("triggered").is_empty():
		return ["Targets 是空的：在这里添加玩家走进来时要控制的东西，比如一段演出。（如果你在代码里连接了 triggered 信号，可以忽略这条提示。）"]
	return []
