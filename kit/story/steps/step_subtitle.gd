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


func run(sequence: Sequence) -> void:
	var time := duration
	if time <= 0.0:
		time = clampf(1.2 + text.length() * 0.12, 2.0, 8.0)
	if voice:
		var audio := AudioStreamPlayer.new()
		audio.stream = voice
		add_child(audio)
		audio.play()
		audio.finished.connect(audio.queue_free)
		if duration <= 0.0:
			time = maxf(time, voice.get_length() + 0.3)
	var hud := sequence.get_hud()
	if hud:
		hud.show_subtitle(text, speaker, time)
	await _wait(time)


func _step_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if text.strip_edges() == "":
		w.append("Text 是空的：请填写字幕内容。")
	return w
