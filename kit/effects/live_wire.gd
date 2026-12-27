@icon("res://kit/icons/live_wire.svg")
class_name LiveWire
extends Node3D
## 一根垂下来还带着电的电缆：每隔一会儿冒一串火花，蓝白色的光一闪一闪，伴着噼啪声和电流的嗡嗡声。
##
## 原点在电缆顶端，末端的火花、灯光和声音都在 Tip 下面。断电时连到“断电”。

## 冒出一串火花时。
signal arced
## 断电、不再冒火花时。
signal cut_off

const INPUTS: Array[StringName] = [&"cut", &"restore"]

## 现在有没有电。
@export var live := true
## 两次打火之间最短、最长隔多少秒。
@export var interval := Vector2(0.25, 1.6)
## 打火时灯光有多亮。
@export_range(0.0, 30.0, 0.1) var flash_brightness := 9.0
## 连线：打火、断电时让别的节点做事。
@export var outputs: Array[Output] = []

@onready var _sparks: Node = $Tip/Sparks
@onready var _light: OmniLight3D = $Tip/Light
@onready var _crackle: AudioStreamPlayer3D = $Tip/Crackle
@onready var _hum: AudioStreamPlayer3D = $Tip/Hum

var _tween: Tween


func _ready() -> void:
	_light.light_energy = 0.0
	# A dark light still renders its shadow every frame, so it is hidden between sparks.
	_light.visible = false
	if live:
		_hum.play()
		_loop()


## 断电：火花、光和声音都停下。
func cut() -> void:
	if not live:
		return
	live = false
	_hum.stop()
	if _tween:
		_tween.kill()
	_light.light_energy = 0.0
	_light.visible = false
	cut_off.emit()


## 重新通电。
func restore() -> void:
	if live:
		return
	live = true
	_hum.play()
	_loop()


func _loop() -> void:
	while live and is_inside_tree():
		await get_tree().create_timer(randf_range(interval.x, interval.y)).timeout
		if live:
			_arc()


func _arc() -> void:
	_sparks.call(&"play", randf_range(0.6, 1.0))
	_crackle.pitch_scale = randf_range(0.85, 1.2)
	_crackle.play()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_light.visible = true
	for i in randi_range(2, 4):
		_tween.tween_property(_light, ^"light_energy", flash_brightness * randf_range(0.5, 1.0), 0.02)
		_tween.tween_property(_light, ^"light_energy", flash_brightness * 0.1, randf_range(0.03, 0.07))
	_tween.tween_property(_light, ^"light_energy", 0.0, 0.15)
	_tween.tween_callback(_light.hide)
	arced.emit()
