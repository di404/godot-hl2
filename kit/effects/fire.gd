@tool
class_name Fire
extends Node3D
## 一团火：往上窜的火苗、闪烁的火光和噼啪声。火苗会留在世界里，所以着火的东西移动时会拖出一道火。

## 着火的时候在编辑器和游戏里都显示。
@export var burning := false:
	set(value):
		burning = value
		if is_node_ready():
			_apply()
## 火有多旺。1 是正常，越大火光越亮、闪得越厉害。
@export_range(0.0, 3.0, 0.05) var intensity := 1.0

@onready var _flames: GPUParticles3D = $Flames
@onready var _light: OmniLight3D = $Light
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_apply()


func _process(_delta: float) -> void:
	_light.light_energy = randf_range(1.0, 2.0) * intensity


func start() -> void:
	burning = true


func stop() -> void:
	burning = false


func _apply() -> void:
	visible = burning
	_flames.emitting = burning
	set_process(burning)
	if Engine.is_editor_hint():
		return
	if burning:
		_sound.play()
	else:
		_sound.stop()
