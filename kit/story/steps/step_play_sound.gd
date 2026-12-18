@tool
@icon("res://kit/icons/step_play_sound.svg")
class_name StepPlaySound
extends SequenceStep
## 播放场景里的一个声音节点。先把 AudioStreamPlayer3D 放到声音该发出的位置（背景音乐用 AudioStreamPlayer），再在这里选它。

## 要播放的声音节点。
@export var sound_player: Node:
	set(value):
		sound_player = value
		update_configuration_warnings()
## 换成另一段声音来播放。不填就播放声音节点自己的声音。
@export var sound: AudioStream


func run(_sequence: Sequence) -> void:
	if not _is_player(sound_player):
		return
	if sound:
		sound_player.stream = sound
	sound_player.play()
	if wait_until_done:
		await sound_player.finished


func _step_warnings() -> PackedStringArray:
	if not _is_player(sound_player):
		return ["请选择一个声音节点（AudioStreamPlayer 或 AudioStreamPlayer3D）。"]
	return []


static func _is_player(node: Node) -> bool:
	return node is AudioStreamPlayer or node is AudioStreamPlayer3D or node is AudioStreamPlayer2D
