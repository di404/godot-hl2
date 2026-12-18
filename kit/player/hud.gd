class_name PlayerHUD
extends CanvasLayer
## 玩家的屏幕界面：准星（看着能用的东西时会变大）、交互提示、生命值、水下的氧气、受伤时的红屏、字幕、屏幕上方的通知、黑屏淡入淡出和暂停菜单。
## 按 Esc 打开暂停菜单，菜单里可以调鼠标灵敏度、音量和鼠标上下反转，这些设置会自动保存。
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
@onready var _sensitivity: HSlider = $PauseMenu/Buttons/Settings/Sensitivity
@onready var _volume: HSlider = $PauseMenu/Buttons/Settings/Volume
@onready var _invert_y: Button = $PauseMenu/Buttons/InvertY
@onready var _crosshair: Control = $Crosshair
## Plays voice lines that come from no place in the world, like a radio in the player's ear.
@onready var voice: AudioStreamPlayer = $Voice

# Settings chosen in the pause menu are saved here and kept between plays.
const SETTINGS_PATH := "user://settings.cfg"

var _subtitle_id := 0
var _fade_tween: Tween
var _flash_tween: Tween
var _notice_id := 0
var _cross_tween: Tween


func _ready() -> void:
	Kit.hud = self
	_prompt.text = ""
	_subtitle_box.visible = false
	_fade.color.a = 0.0
	if Kit.arrival_fade > 0.0:
		_fade.color.a = 1.0
		fade(false, Kit.arrival_fade)
	_damage_flash.color.a = 0.0
	_notice.text = ""
	_pause_menu.visible = false
	_underwater.visible = false
	_air.visible = false
	if has_node("PauseMenu/Controls"):
		$PauseMenu/Controls.text = controls_text()
	# The HUD keeps working while the game is paused, so the pause menu can be used.
	process_mode = Node.PROCESS_MODE_ALWAYS
	$PauseMenu/Buttons/Resume.pressed.connect(set_paused.bind(false))
	$PauseMenu/Buttons/Restart.pressed.connect(func() -> void:
		set_paused(false)
		get_tree().reload_current_scene())
	$PauseMenu/Buttons/Quit.pressed.connect(func() -> void: get_tree().quit())
	_sensitivity.value_changed.connect(func(_v: float) -> void: _apply_settings())
	_volume.value_changed.connect(func(_v: float) -> void: _apply_settings())
	_invert_y.toggled.connect(func(_on: bool) -> void: _apply_settings())


## The list of keys shown under the pause menu. It is read from the input map,
## so it stays right when the keys are changed in the project settings.
static func controls_text() -> String:
	var k := func(action: String) -> String: return key_name(action)
	var move: String = k.call("move_forward") + k.call("move_left") + k.call("move_back") + k.call("move_right")
	return "%s 移动　%s 跑　%s 跳　%s 蹲　%s 手电筒\n%s 使用、拿起、放下　%s 扔出、推一下　%s 转动拿着的东西" % [
		move, k.call("sprint"), k.call("jump"), k.call("crouch"), k.call("flashlight"),
		k.call("interact"), k.call("primary"), k.call("turn_held")]


## The key bound to an input action, as shown to the player: "E", "空格", "左键".
static func key_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action) if InputMap.has_action(action) else []:
		if event is InputEventKey:
			var code: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
			return "空格" if code == KEY_SPACE else OS.get_keycode_string(code)
		if event is InputEventMouseButton:
			match event.button_index:
				MOUSE_BUTTON_LEFT: return "左键"
				MOUSE_BUTTON_RIGHT: return "右键"
				MOUSE_BUTTON_MIDDLE: return "中键"
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN: return "滚轮"
	return "?"


func _exit_tree() -> void:
	if Kit.hud == self:
		Kit.hud = null


## Connects the HUD to the player it belongs to. The player calls this when it is ready.
func follow(player: Player) -> void:
	player.hands.prompt_changed.connect(show_prompt)
	player.health.changed.connect(set_health)
	player.health.hurt.connect(func(hit: Hit) -> void: flash_damage(clampf(hit.amount / 40.0, 0.0, 1.0)))
	player.underwater_changed.connect(set_underwater)
	player.breath_changed.connect(set_air)
	set_health(player.health.health, player.health.max_health)
	_load_settings()


func _load_settings() -> void:
	var view := Kit.player.view if Kit.player else null
	var config := ConfigFile.new()
	var saved := FileAccess.file_exists(SETTINGS_PATH) and config.load(SETTINGS_PATH) == OK
	var default_sensitivity: float = view.mouse_sensitivity if view else 0.12
	var default_invert: bool = view.invert_y if view else false
	_sensitivity.set_value_no_signal(config.get_value("controls", "mouse_sensitivity", default_sensitivity) if saved else default_sensitivity)
	_invert_y.set_pressed_no_signal(config.get_value("controls", "invert_y", default_invert) if saved else default_invert)
	_volume.set_value_no_signal(config.get_value("audio", "volume", 1.0) if saved else 1.0)
	_apply_settings(false)


func _apply_settings(save := true) -> void:
	_invert_y.text = "鼠标上下反转：开" if _invert_y.button_pressed else "鼠标上下反转：关"
	if Kit.player:
		Kit.player.view.mouse_sensitivity = _sensitivity.value
		Kit.player.view.invert_y = _invert_y.button_pressed
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(_volume.value, 0.0001)))
	AudioServer.set_bus_mute(bus, _volume.value <= 0.0)
	if save:
		var config := ConfigFile.new()
		config.set_value("controls", "mouse_sensitivity", _sensitivity.value)
		config.set_value("controls", "invert_y", _invert_y.button_pressed)
		config.set_value("audio", "volume", _volume.value)
		config.save(SETTINGS_PATH)


## Shows what the player can do with what they look at.
func show_prompt(prompt: PlayerHands.Prompt, text: String) -> void:
	match prompt:
		PlayerHands.Prompt.USE:
			set_prompt("[%s] %s" % [key_name(&"interact"), text])
		PlayerHands.Prompt.CARRYING:
			set_prompt("[%s] 放下   [%s] 扔出   [%s] 转动" % [key_name(&"interact"), key_name(&"primary"), key_name(&"turn_held")], true)
		PlayerHands.Prompt.TOO_HEAVY:
			set_prompt("拿不动，只能推")
		_:
			set_prompt("")


## Shows a short hint under the crosshair. Empty text hides it.
## The crosshair grows while there is something to use, so you notice it.
## low puts the text further down, under a carried object instead of on top of it.
func set_prompt(text: String, low := false) -> void:
	if _prompt.text == text:
		return
	_prompt.text = text
	_prompt.offset_top = 150.0 if low else 22.0
	_prompt.offset_bottom = _prompt.offset_top + 30.0
	_crosshair.pivot_offset = _crosshair.size * 0.5
	var usable := text != "" and not low
	if _cross_tween:
		_cross_tween.kill()
	_cross_tween = create_tween().set_parallel()
	_cross_tween.tween_property(_crosshair, ^"scale", Vector2.ONE * (2.0 if usable else 1.0), 0.12)
	_cross_tween.tween_property(_crosshair, ^"modulate", Color(1.0, 0.85, 0.5) if usable else Color.WHITE, 0.12)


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
	if duration <= 0.0:
		_fade.color.a = 1.0 if to_black else 0.0
		return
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
