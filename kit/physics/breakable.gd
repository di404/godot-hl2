@tool
@icon("res://kit/icons/breakable.svg")
class_name Breakable
extends Node
## 让父节点可以被打碎。把它作为子节点加到箱子、玻璃窗、木板墙这类物体下面就行。
##
## 父节点被撞、被砸、被玩家敲或被炸都会扣血，血扣完就碎成碎片消失。
## 碎片的样子和声音来自父节点的材质（Surface），也可以在这里另选一个。

## 碎掉时。
signal broken

const INPUTS: Array[StringName] = [&"break_apart", &"damage"]

## 血量。
@export_range(1.0, 1000.0, 1.0, "or_greater") var health := 30.0
## 勾选后只有爆炸能打碎它，比如一面有裂缝的墙。
@export var only_explosions := false
## 碎成什么样子。
@export var pieces := Shatter.Pieces.CHUNKS
## 碎片和声音用的材质。不填就用父节点的材质。
@export var surface: Surface
## 碎掉后在原地出现的东西，比如箱子里藏的回血包。
@export var spawn_on_break: PackedScene
## 连线：碎掉时让别的节点做事。
@export var outputs: Array[Output] = []:
	set(value):
		outputs = value
		update_configuration_warnings()

var is_broken := false
var _health := 0.0


func _ready() -> void:
	_health = health
	Output.bind_all(self, outputs)


## Takes damage. Called through Hit.deal() on the parent.
func take_damage(hit: Hit) -> void:
	if is_broken or Engine.is_editor_hint():
		return
	if only_explosions and not hit.explosive:
		return
	_health -= hit.amount
	if _health <= 0.0:
		break_apart(hit.position if hit.explosive else Vector3.INF)
	else:
		_hurt(hit)


## 受到伤害，参数是伤害值，比如 10。
func damage(amount: float) -> void:
	var body := get_parent() as Node3D
	take_damage(Hit.create(amount, body.global_position if body else Vector3.ZERO))


## 立刻打碎。给了 push_from 时，碎片会从那个位置往外飞。
func break_apart(push_from := Vector3.INF) -> void:
	if is_broken:
		return
	is_broken = true
	var body := get_parent() as Node3D
	var shape := Bounds.first_shape(body)
	var xform := shape.global_transform if shape else body.global_transform
	var size := Bounds.of_shape(shape)
	var surf := _surface()
	var velocity := (body as RigidBody3D).linear_velocity * 0.5 if body is RigidBody3D else Vector3.ZERO
	_before_break(xform.origin)
	if surf:
		Kit.play_sound(surf.break_sound, xform.origin)
		Shatter.box(xform, size, surf, pieces, velocity, push_from)
	if spawn_on_break:
		var thing := spawn_on_break.instantiate()
		body.add_sibling(thing)
		if thing is Node3D:
			thing.global_position = xform.origin
	broken.emit()
	body.queue_free()


# Hooks for Explosive.
func _hurt(_hit: Hit) -> void:
	pass


func _before_break(_at: Vector3) -> void:
	pass


func _surface() -> Surface:
	if surface:
		return surface
	var parent := get_parent()
	return parent.get(&"surface") as Surface if parent and &"surface" in parent else null


func _get_configuration_warnings() -> PackedStringArray:
	var problems := Output.check(self, outputs)
	if not get_parent() is CollisionObject3D:
		problems.append("要放在一个物体（比如物理道具或 StaticBody3D）下面才能起作用。")
	elif _surface() == null:
		problems.append("父节点没有材质，请在这里的 Surface 里选一个，碎掉时才有碎片和声音。")
	return problems
