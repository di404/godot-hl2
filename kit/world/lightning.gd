@tool
@icon("res://kit/icons/lightning.svg")
class_name Lightning
extends Node3D
## 闪电和雷声。隔一阵子天空就闪一下，光从窗户和天窗打进来，过一两秒传来雷声。
##
## 子节点 Flash 是一盏平行光，转动这个节点就能改变光从哪个方向打进来。Thunder 里放雷声，
## 每次随机挑一个。

## 打了一道闪电时。
signal struck

const INPUTS: Array[StringName] = [&"strike", &"start", &"stop"]

## 进入关卡后就自己隔一阵打一次。
@export var autostart := true
## 两道闪电之间最短隔多少秒。
@export_range(1.0, 120.0, 0.5, "suffix:s") var min_interval := 9.0
## 两道闪电之间最长隔多少秒。
@export_range(1.0, 120.0, 0.5, "suffix:s") var max_interval := 22.0
## 闪光最亮时有多亮。
@export_range(0.0, 30.0, 0.1) var brightness := 6.0
## 雷声离闪电最快、最慢多少秒，越晚听起来越远。
@export var thunder_delay := Vector2(0.4, 2.5)
## 雷声。每次随机挑一个。
@export var thunder: Array[AudioStream] = []
## 连线：打闪电时让别的节点做事，比如让灯闪一下。
@export var outputs: Array[Output] = []

@onready var _flash: DirectionalLight3D = $Flash
@onready var _player: AudioStreamPlayer = $Thunder

var _running := false
var _tween: Tween


func _ready() -> void:
	_flash.light_energy = 0.0
	_flash.visible = false
	if autostart and not Engine.is_editor_hint():
		start()


## 马上打一道闪电。
func strike() -> void:
	if _tween:
		_tween.kill()
	_flash.visible = true
	_tween = create_tween()
	# A real flash flickers: a bright stroke, a dim gap, one or two return strokes.
	var peaks := [brightness, brightness * randf_range(0.2, 0.5), brightness * randf_range(0.6, 1.0)]
	for i in range(randi_range(2, 3)):
		_tween.tween_property(_flash, ^"light_energy", peaks[i], 0.03)
		_tween.tween_property(_flash, ^"light_energy", brightness * 0.08, randf_range(0.05, 0.12))
	_tween.tween_property(_flash, ^"light_energy", 0.0, 0.5)
	_tween.tween_callback(func() -> void: _flash.visible = false)
	struck.emit()
	if not thunder.is_empty() and not Engine.is_editor_hint():
		get_tree().create_timer(randf_range(thunder_delay.x, thunder_delay.y)).timeout.connect(_rumble)


## 开始隔一阵打一次。
func start() -> void:
	if _running:
		return
	_running = true
	_loop()


## 不再打闪电。
func stop() -> void:
	_running = false


func _loop() -> void:
	while _running and is_inside_tree():
		await get_tree().create_timer(randf_range(min_interval, max_interval)).timeout
		if _running:
			strike()


func _rumble() -> void:
	_player.stream = thunder.pick_random()
	_player.pitch_scale = randf_range(0.9, 1.05)
	_player.play()
