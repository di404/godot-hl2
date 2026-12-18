class_name Hit
extends RefCounted
## 一次伤害：伤害多少、打在哪里、从哪个方向来，以及是不是爆炸造成的。

var amount := 0.0
var position := Vector3.ZERO
var direction := Vector3.ZERO
var explosive := false
## What caused it, when known. Breakables use it to avoid hurting themselves.
var source: Node


static func create(amount_: float, position_: Vector3, direction_ := Vector3.ZERO, explosive_ := false,
		source_: Node = null) -> Hit:
	var hit := Hit.new()
	hit.amount = amount_
	hit.position = position_
	hit.direction = direction_
	hit.explosive = explosive_
	hit.source = source_
	return hit


## Damages a body. Bodies that can be hurt have a take_damage(hit) method themselves
## (the player, actors) or a child that has one (a Breakable or Explosive part).
static func deal(target: Node, hit: Hit) -> void:
	if target == null or hit.amount <= 0.0:
		return
	if target.has_method(&"take_damage"):
		target.take_damage(hit)
		return
	for child in target.get_children():
		if child.has_method(&"take_damage"):
			child.take_damage(hit)
