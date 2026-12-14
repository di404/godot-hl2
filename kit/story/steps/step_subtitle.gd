@tool
@icon("res://kit/icons/step_subtitle.svg")
class_name StepSubtitle
extends SequenceStep
## 在屏幕下方显示一句字幕，可以同时播放一段配音。

## 说话的人，会显示在字幕前面。可以不填。
@export var speaker := ""
## 字幕内容。
@export_multiline var text := "":
	set(value):
		text = value
		update_configuration_warnings()
## 字幕显示几秒。填 0 会根据字数自动决定。
@export var duration := 0.0
## 同时播放的配音或音效（可以不填）。
@export var voice: AudioStream
## 说话的角色或喇叭。配音会从它身上发出；如果它是 Actor，说话时还会点头。不填的话，配音直接在耳边播放。
@export var voice_from: Node3D


func run(sequence: Sequence) -> void:
	var time := duration
	if time <= 0.0:
		time = clampf(1.2 + text.length() * 0.12, 2.0, 8.0)
	if voice:
		var audio: Node
		if voice_from:
			var audio_3d := AudioStreamPlayer3D.new()
			audio_3d.stream = voice
			audio_3d.unit_size = 4.0 # stays clear across a room
			voice_from.add_child(audio_3d)
			audio_3d.play()
			audio = audio_3d
		else:
			var audio_2d := AudioStreamPlayer.new()
			audio_2d.stream = voice
			add_child(audio_2d)
			audio_2d.play()
			audio = audio_2d
		audio.finished.connect(audio.queue_free)
		if duration <= 0.0:
			time = maxf(time, voice.get_length() + 0.3)
	if voice_from and voice_from.has_method("talk"):
		voice_from.talk(time)
	var hud := sequence.get_hud()
	if hud:
		hud.show_subtitle(text, speaker, time)
	await _wait(time)


func _step_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if text.strip_edges() == "":
		w.append("Text 是空的：请填写字幕内容。")
	return w
