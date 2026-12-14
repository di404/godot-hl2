@tool
@icon("res://kit/icons/step_play_sound.svg")
class_name StepPlaySound
extends SequenceStep
## 播放一段声音或音乐。

## 要播放的声音。
@export var sound: AudioStream:
	set(value):
		sound = value
		update_configuration_warnings()
## 声音从哪个物体的位置发出。不填的话，声音不分方向，像背景音乐一样。
@export var at: Node3D
## 音量（分贝）。0 是原始音量，负数更小声。
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var volume_db := 0.0
## 勾选 Wait Until Done 时，会等声音播完再继续。


func run(_sequence: Sequence) -> void:
	if sound == null:
		return
	var audio: Node
	if at:
		var a3 := AudioStreamPlayer3D.new()
		a3.stream = sound
		a3.volume_db = volume_db
		at.add_child(a3)
		a3.play()
		audio = a3
	else:
		var a2 := AudioStreamPlayer.new()
		a2.stream = sound
		a2.volume_db = volume_db
		add_child(a2)
		a2.play()
		audio = a2
	await audio.finished
	audio.queue_free()


func _step_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if sound == null:
		w.append("Sound 是空的：请拖一段声音进来。")
	return w
