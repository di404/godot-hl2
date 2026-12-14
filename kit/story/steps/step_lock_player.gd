@tool
@icon("res://kit/icons/step_lock_player.svg")
class_name StepLockPlayer
extends SequenceStep
## 锁住或解锁玩家。锁住时玩家不能移动、转视角和使用东西，适合需要玩家专心看的演出。
## 记得在演出后面再放一个取消勾选 Lock 的步骤，把玩家解锁。

## 勾选是锁住，取消勾选是解锁。
@export var lock := true


func run(sequence: Sequence) -> void:
	var player := sequence.get_player()
	if player:
		player.input_locked = lock
