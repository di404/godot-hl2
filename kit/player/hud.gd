class_name PlayerHUD
extends CanvasLayer
## 玩家的屏幕界面：准星、交互提示、字幕和黑屏淡入淡出。
## 想改样式的话，直接打开 hud.tscn 修改里面的节点就行。

@onready var _prompt: Label = $Prompt
@onready var _subtitle_box: PanelContainer = $SubtitleBox
@onready var _subtitle: RichTextLabel = $SubtitleBox/Subtitle
@onready var _fade: ColorRect = $Fade

var _subtitle_id := 0
var _fade_tween: Tween


func _ready() -> void:
	add_to_group("hud")
	_prompt.text = ""
	_subtitle_box.visible = false
	_fade.color.a = 0.0


## Shows a short hint under the crosshair, like "[E] 开门". Empty text hides it.
func set_prompt(text: String) -> void:
	_prompt.text = text


## Shows a subtitle line. A newer line replaces an older one.
## When duration is 0 the line stays until hide_subtitle() is called.
func show_subtitle(text: String, speaker := "", duration := 3.0) -> void:
	_subtitle_id += 1
	var id := _subtitle_id
	if speaker != "":
		_subtitle.text = "[color=#f0b450]%s：[/color]%s" % [speaker, text]
	else:
		_subtitle.text = text
	_subtitle_box.visible = true
	if duration > 0.0:
		await get_tree().create_timer(duration, false).timeout
		if id == _subtitle_id:
			hide_subtitle()


func hide_subtitle() -> void:
	_subtitle_box.visible = false


## Fades the screen to black (to_black = true) or back to normal.
func fade(to_black: bool, duration := 1.0) -> void:
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade, "color:a", 1.0 if to_black else 0.0, maxf(duration, 0.01))
	await _fade_tween.finished
