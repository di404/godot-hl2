class_name PlayerHealth
extends Node
## 玩家的生命值。被炸、被重物砸、摔下来、淹水都会扣血，掉到 0 就死，然后回到出生点。

## 生命值变化时。
signal changed(health: float, max_health: float)
## 受伤时。
signal hurt(hit: Hit)
## 死掉时。
signal died

## 最大生命值。
@export var max_health := 100.0
## 勾选后，离爆炸很近时声音会闷住几秒，像耳朵被震到一样。
@export var blasts_muffle_hearing := true
## 受伤时的声音。
@export var hurt_sound: AudioStreamPlayer

var health := 0.0


func _ready() -> void:
	health = max_health
	# Arriving from another level that keeps the player's health.
	if Kit.carried_health > 0.0:
		health = minf(Kit.carried_health, max_health)
		Kit.carried_health = -1.0


## Takes damage. Things call this through Hit.deal() on the player.
func take_damage(hit: Hit) -> void:
	if health <= 0.0 or hit.amount <= 0.0:
		return
	health -= hit.amount
	var strength := clampf(hit.amount / 30.0, 0.25, 1.0)
	if hurt_sound:
		hurt_sound.volume_db = linear_to_db(0.4 + 0.6 * strength) - 2.0
		hurt_sound.play()
	if hit.explosive and blasts_muffle_hearing and hit.amount >= 10.0:
		Kit.stun_hearing(lerpf(1.8, 3.5, strength))
	hurt.emit(hit)
	changed.emit(health, max_health)
	if health <= 0.0:
		died.emit()


## Gives health back, up to the maximum. Returns false when health was already full.
func heal(amount: float) -> bool:
	if health <= 0.0 or health >= max_health:
		return false
	health = minf(health + amount, max_health)
	changed.emit(health, max_health)
	return true


## Back to full health.
func restore() -> void:
	health = max_health
	changed.emit(health, max_health)
