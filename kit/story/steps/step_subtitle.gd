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
## 同时播放的配音（可以不填）。
@export var voice: AudioStream
## 谁在说话：一个角色，或者场景里的一个声音节点（比如喇叭里的 Voice）。配音从它那里发出，角色说话时还会比划。
## 不填的话，配音直接在耳边播放。
@export var voice_from: Node3D


func run(_sequence: Sequence) -> void:
	var time := duration
	if time <= 0.0:
		time = clampf(1.2 + text.length() * 0.12, 2.0, 8.0)
		if voice:
			time = maxf(time, voice.get_length() + 0.3)
	if voice:
		var audio := _voice_player()
		if audio:
			audio.stream = voice
			audio.play()
	if voice_from is Actor:
		voice_from.talk(time)
	if Kit.hud:
		Kit.hud.show_subtitle(text, speaker, time)
	await _wait(time)


# The sound player the line comes out of: the one picked, an actor's or speaker's Voice, or the HUD's.
func _voice_player() -> Node:
	if voice_from is AudioStreamPlayer3D:
		return voice_from
	if voice_from and voice_from.has_node(^"Voice"):
		return voice_from.get_node(^"Voice")
	return Kit.hud.voice if Kit.hud else null


func _step_warnings() -> PackedStringArray:
	var w := PackedStringArray()
	if text.strip_edges() == "":
		w.append("还没有填字幕内容。")
	if voice and voice_from and not voice_from is AudioStreamPlayer3D and not voice_from.has_node(^"Voice"):
		w.append("%s 下面没有叫 Voice 的声音节点，配音会直接在耳边播放。" % voice_from.name)
	return w
