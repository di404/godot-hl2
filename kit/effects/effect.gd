class_name Effect
extends Node3D
## 一次性的特效，比如爆炸、灰尘、火花或水花。
##
## 播放时会重新开始所有子节点里的粒子和声音，如果有名叫 play 的动画也会播放它。
## 用 Kit.spawn_effect() 生成，播完后会自动回收再利用。

signal finished

const INPUTS: Array[StringName] = [&"play"]

## 特效持续几秒，之后被回收。
@export var duration := 2.0
## 勾选后，力度越大的撞击，粒子越多。
@export var amount_follows_strength := false

var _particles: Array[GPUParticles3D] = []
var _sounds: Array[AudioStreamPlayer3D] = []
var _animation: AnimationPlayer
var _timer: SceneTreeTimer


func _ready() -> void:
	for node in find_children("*", "GPUParticles3D", true, false):
		_particles.append(node)
	for node in find_children("*", "AudioStreamPlayer3D", true, false):
		_sounds.append(node)
	_animation = get_node_or_null(^"AnimationPlayer")


## 播放一次，比如让一处漏电的电缆冒一下火花。力度 1 是正常大小，撞击时大约传入速度除以 6。
func play(strength := 1.0) -> void:
	visible = true
	for particles in _particles:
		if amount_follows_strength:
			particles.amount_ratio = clampf(strength, 0.2, 1.0)
		particles.restart()
	for sound in _sounds:
		sound.play()
	if _animation:
		_animation.stop()
		_animation.play(&"play")
	_timer = get_tree().create_timer(duration, false)
	_timer.timeout.connect(_end)


func _end() -> void:
	visible = false
	for particles in _particles:
		particles.emitting = false
	finished.emit()
