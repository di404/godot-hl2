@tool
@icon("res://kit/icons/lift_bridge.svg")
class_name LiftBridge
extends Node3D
## 升降桥：桥面挂在两座塔之间，降下来就能过河，升上去船才能过。
##
## 降桥时铃声响起、塔顶的警示灯转起来，桥面慢慢落下，塔里的配重同时升上去。
## 桥面 Deck 和两块配重 Counterweight 都是移动平台，在它们上面改行程和速度。

## 桥面降到底、可以通行时。
signal lowered
## 桥面升到顶时。
signal raised

const INPUTS: Array[StringName] = [&"lower", &"raise"]

## 连线：桥降下或升起时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

@onready var _deck: Mover = $Deck
@onready var _weights: Array[Mover] = [$CounterweightWest, $CounterweightEast]
@onready var _bell: AudioStreamPlayer3D = $Bell

var _busy := false


## 降下桥面。
func lower() -> void:
	_move(false)


## 升起桥面。
func raise() -> void:
	_move(true)


func is_lowered() -> bool:
	return is_zero_approx(_deck.progress)


func _move(up: bool) -> void:
	if _busy or (up and is_equal_approx(_deck.progress, 1.0)) or (not up and is_zero_approx(_deck.progress)):
		return
	_busy = true
	_set_beacons(true)
	_bell.play()
	await get_tree().create_timer(2.5).timeout
	for w in _weights:
		if up:
			w.go_to_start()
		else:
			w.go_to_end()
	if up:
		_deck.go_to_end()
		await _deck.arrived_at_end
	else:
		_deck.go_to_start()
		await _deck.arrived_at_start
	_bell.stop()
	_set_beacons(false)
	_busy = false
	if up:
		raised.emit()
	else:
		lowered.emit()


func _set_beacons(on: bool) -> void:
	for b in find_children("Beacon*", "", false):
		b.call(&"turn_on" if on else &"turn_off")


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	for n in ["Deck", "CounterweightWest", "CounterweightEast", "Bell"]:
		if not has_node(n):
			problems.append("缺少子节点 %s。" % n)
	return problems
