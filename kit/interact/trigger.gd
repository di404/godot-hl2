@tool
@icon("res://kit/icons/trigger.svg")
class_name Trigger
extends Zone
## 触发区：玩家走进这个区域时触发。
##
## 编辑器里它是半透明的橙色盒子，游戏里看不见。

## 有东西进入时，带着进来的那个物体。
signal entered(body: Node3D)
## 有东西离开时，带着离开的那个物体。
signal exited(body: Node3D)
## 里面的东西全部离开时。
signal emptied

const INPUTS: Array[StringName] = [&"enable", &"disable"]

## 什么东西能触发它。
enum Who {
	PLAYER, ## 只有玩家。
	PROPS, ## 只有物理道具。
	ANYTHING, ## 玩家和物理道具都可以。
}

## 什么东西能触发它。
@export var who := Who.PLAYER:
	set(value):
		who = value
		collision_mask = [Layers.PLAYER, Layers.PROPS, Layers.PLAYER | Layers.PROPS][who]
## 勾选后只触发第一次。
@export var once := true
## 取消勾选后它先不起作用，等收到“启用”才开始。比如“按下开关后，走进走廊才会触发”。
@export var enabled := true:
	set(value):
		enabled = value
		if not Engine.is_editor_hint():
			set_deferred(&"monitoring", value)
## 连线：有东西进入或离开时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

var _done := false
var _inside := 0


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	monitorable = false
	monitoring = enabled
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


## 启用。
func enable() -> void:
	enabled = true


## 停用，里面的东西不再触发事件。
func disable() -> void:
	enabled = false


func _on_body_entered(body: Node3D) -> void:
	_inside += 1
	if once and _done:
		return
	_done = true
	entered.emit(body)


func _on_body_exited(body: Node3D) -> void:
	_inside = maxi(_inside - 1, 0)
	if once and _done and _inside > 0:
		return
	exited.emit(body)
	if _inside == 0:
		emptied.emit()


func get_kind_name() -> String:
	return "触发区"


func get_editor_color() -> Color:
	return Color(1.0, 0.55, 0.1)


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if outputs.is_empty():
		problems.append("还没有连线：在下面的输入输出面板里点 + 加一条，选好有东西进入时要让哪个节点做什么。")
	return problems
