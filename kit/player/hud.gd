class_name PlayerHUD
extends CanvasLayer
## 玩家的屏幕界面：准星、交互提示、生命值、水下的氧气、受伤时的红屏、字幕、屏幕上方的通知、黑屏淡入淡出和暂停菜单。
## 按 Esc 打开暂停菜单。
## 想改样式的话，直接打开 hud.tscn 修改里面的节点就行。

@onready var _prompt: Label = $Prompt
@onready var _subtitle_box: PanelContainer = $SubtitleBox
@onready var _subtitle: RichTextLabel = $SubtitleBox/Subtitle
@onready var _fade: ColorRect = $Fade
@onready var _health: Label = $Health
@onready var _damage_flash: ColorRect = $DamageFlash
@onready var _notice: Label = $Notice
@onready var _pause_menu: Control = $PauseMenu
@onready var _underwater: ColorRect = $Underwater
@onready var _air: Label = $Air

var _subtitle_id := 0
var _fade_tween: Tween
var _flash_tween: Tween
var _notice_id := 0


func _ready() -> void:
	add_to_group("hud")
	_prompt.text = ""
	_subtitle_box.visible = false
	_fade.color.a = 0.0
	_damage_flash.color.a = 0.0
	_notice.text = ""
	_pause_menu.visible = false
	_underwater.visible = false
	_air.visible = false
	# The HUD keeps working while the game is paused, so the pause menu can be used.
	process_mode = Node.PROCESS_MODE_ALWAYS
	$PauseMenu/Buttons/Resume.pressed.connect(set_paused.bind(false))
	$PauseMenu/Buttons/Restart.pressed.connect(func() -> void:
		set_paused(false)
		get_tree().reload_current_scene())
	$PauseMenu/Buttons/Quit.pressed.connect(func() -> void: get_tree().quit())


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


## Shows the player's health. It turns red when health is low.
func set_health(value: float, max_value: float) -> void:
	_health.text = "生命 %d" % ceili(maxf(value, 0.0))
	var low := value <= max_value * 0.25
	_health.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2) if low else Color(1.0, 0.85, 0.45))


## Tints the screen while the camera is under water.
func set_underwater(under: bool) -> void:
	_underwater.visible = under


## Shows how much breath is left under water, from 0 to 1. Hidden while full.
func set_air(fraction: float) -> void:
	_air.visible = fraction < 0.999
	_air.text = "氧气 %d%%" % roundi(clampf(fraction, 0.0, 1.0) * 100.0)
	var low := fraction < 0.3
	_air.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2) if low else Color(0.6, 0.85, 1.0))


## Flashes the screen red. strength goes from 0 (barely) to 1 (very strong).
func flash_damage(strength := 0.5) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_damage_flash.color.a = clampf(0.15 + strength * 0.45, 0.0, 0.6)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_damage_flash, "color:a", 0.0, 0.6)


## Shows a short message at the top of the screen, like "已到达存档点".
func show_notice(text: String, duration := 2.5) -> void:
	_notice_id += 1
	var id := _notice_id
	_notice.text = text
	await get_tree().create_timer(duration, false).timeout
	if id == _notice_id:
		_notice.text = ""


## Pauses or unpauses the game and shows the pause menu.
func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	_pause_menu.visible = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	if paused:
		$PauseMenu/Buttons/Resume.grab_focus()


func is_paused() -> bool:
	return _pause_menu.visible


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		set_paused(not is_paused())
		get_viewport().set_input_as_handled()
