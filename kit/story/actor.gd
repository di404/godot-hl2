@tool
@icon("res://kit/icons/actor.svg")
class_name Actor
extends AnimatableBody3D
## 剧情里的角色。用演出步骤“移动”让它走动，在“字幕”的说话者里选它，配音就从它身上发出。
## 它会自己挑动作：走动时走路，说话时比划，被砸到会缩一下；玩家走近时会转头看着玩家。
## 想换模型，就把 Model 换成自己的角色场景，带上 Idle、Walk、Talk、Hit 这几个动画。

## 显示在字幕前面的名字。
@export var speaker_name := ""
## 玩家看着它按使用键时说的话，按顺序一次说一句。不填就不能和它说话。
@export_multiline var lines: PackedStringArray = []
## 被东西砸到时随机说的一句话。不填就只缩一下。
@export var hit_lines: PackedStringArray = []
## 玩家走到这个距离以内时，它会转头看着玩家。填 0 就不看。
@export_range(0.0, 30.0, 0.5, "suffix:m") var look_within := 8.0

## The bones that turn toward the player, and how much of the turn each takes.
const LOOK_BONES := {&"neck_01": 0.4, &"Head": 0.6}
## How fast the walk animation moves its feet, in m/s.
const WALK_ANIMATION_SPEED := 1.3
const STRIDE := 0.75
const _MAX_TURN := deg_to_rad(75.0)
const _MAX_TILT := deg_to_rad(30.0)
const _EYE_HEIGHT := 1.6

@onready var _model: Node3D = $Model
@onready var _step_sound: AudioStreamPlayer3D = $StepSound

var _skeleton: Skeleton3D
var _animations: AnimationPlayer
var _look_bones: Array[Vector3] = [] # bone, its parent, and its share of the turn
var _speed := 0.0
var _last_position := Vector3.INF
var _walked := 0.0
var _look := Quaternion.IDENTITY # where the head points, in the actor's space
var _head := Basis.IDENTITY # the look with the talking nod and the flinch
var _talk_time := 0.0
var _talk_phase := 0.0
var _flinch := 0.0 # 1 right after a hit, fades to 0
var _next_line := 0
var _next_hit_line_ms := 0


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_skeleton = _first(_model, "Skeleton3D")
	_animations = _first(_model, "AnimationPlayer")
	if _skeleton:
		for bone_name: StringName in LOOK_BONES:
			var bone := _skeleton.find_bone(bone_name)
			if bone >= 0:
				_look_bones.append(Vector3(bone, _skeleton.get_bone_parent(bone), LOOK_BONES[bone_name]))
	if _animations:
		_animations.play(&"Idle")
		# The head turns after the animation has posed the body for the frame.
		_animations.mixer_applied.connect(_turn_head)
	_last_position = global_position


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var moved := global_position - _last_position
	moved.y = 0.0
	_last_position = global_position
	_speed = lerpf(_speed, moved.length() / delta, minf(1.0, delta * 8.0))
	_walked += moved.length()
	if _walked >= STRIDE:
		_walked = 0.0
		_step_sound.play()
	_update_look(delta)
	_update_animation()


## Makes the actor gesture and nod for a while, as if talking.
func talk(seconds: float) -> void:
	_talk_time = maxf(_talk_time, seconds)


func is_talking() -> bool:
	return _talk_time > 0.0


func can_interact(_player: Player) -> bool:
	return not lines.is_empty()


func get_interact_prompt() -> String:
	return "说话"


## Says the next line.
func interact(_player: Player) -> void:
	if lines.is_empty():
		return
	_say(lines[_next_line % lines.size()])
	_next_line += 1


## It can't be hurt; it flinches and says one of its hit lines.
func take_damage(_hit: Hit) -> void:
	_flinch = 1.0
	if _animations and _animations.has_animation(&"Hit"):
		_animations.play(&"Hit", 0.1)
	if hit_lines.is_empty() or is_talking() or Time.get_ticks_msec() < _next_hit_line_ms:
		return
	_next_hit_line_ms = Time.get_ticks_msec() + 2500
	_say(hit_lines[randi() % hit_lines.size()])


func _say(text: String) -> void:
	var seconds := clampf(1.2 + text.length() * 0.12, 1.5, 6.0)
	talk(seconds)
	if Kit.hud:
		Kit.hud.show_subtitle(text, speaker_name, seconds)


func _update_look(delta: float) -> void:
	var target := Quaternion.IDENTITY
	if Kit.player and look_within > 0.0:
		var eye := global_position + Vector3.UP * _EYE_HEIGHT
		var to_player := global_basis.inverse() * (Kit.player.view.camera.global_position - eye)
		var distance := to_player.length()
		var yaw := atan2(-to_player.x, -to_player.z)
		# Someone right behind it is not looked at.
		if distance > 0.2 and distance < look_within and absf(yaw) < _MAX_TURN * 1.6:
			var pitch := atan2(to_player.y, Vector2(to_player.x, to_player.z).length())
			target = Quaternion.from_euler(Vector3(clampf(pitch, -_MAX_TILT, _MAX_TILT), clampf(yaw, -_MAX_TURN, _MAX_TURN), 0.0))
	_look = _look.slerp(target, minf(1.0, delta * 5.0))
	var nod := Basis.IDENTITY
	if _talk_time > 0.0:
		_talk_time -= delta
		_talk_phase += delta
		var fade := minf(_talk_time * 4.0, 1.0)
		nod = Basis.from_euler(Vector3(sin(_talk_phase * 9.0) * 0.07, 0.0, sin(_talk_phase * 3.3) * 0.04) * fade)
	if _flinch > 0.0:
		_flinch = maxf(_flinch - delta * 3.0, 0.0)
		nod = Basis.from_euler(Vector3(0.45 * _flinch * _flinch, 0.0, 0.0)) * nod
	_head = Basis(_look) * nod


# Walks while moving, gestures while talking, stands otherwise. A hit plays through first.
func _update_animation() -> void:
	if _animations == null or (_animations.current_animation == &"Hit" and _animations.is_playing()):
		return
	var next := &"Idle"
	if _speed > 0.3:
		next = &"Walk"
	elif is_talking():
		next = &"Talk"
	if _animations.current_animation != next and _animations.has_animation(next):
		_animations.play(next, 0.3)
	_animations.speed_scale = clampf(_speed / WALK_ANIMATION_SPEED, 0.6, 2.0) if next == &"Walk" else 1.0


# Turns the neck and head toward where the actor looks.
func _turn_head() -> void:
	# The look is in the actor's space; turn it into the model's, which may face another way.
	var to_model := _model.basis.orthonormalized()
	var turn := (to_model.inverse() * _head * to_model).get_rotation_quaternion()
	for entry in _look_bones:
		var bone := int(entry.x)
		var parent := int(entry.y)
		var share := Quaternion.IDENTITY.slerp(turn, entry.z)
		var parent_rotation := _skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion() \
				if parent >= 0 else Quaternion.IDENTITY
		var pose := _skeleton.get_bone_pose_rotation(bone)
		_skeleton.set_bone_pose_rotation(bone, parent_rotation.inverse() * share * parent_rotation * pose)


static func _first(root: Node, type: String) -> Node:
	var found := root.find_children("*", type, true, false)
	return found.front() if not found.is_empty() else null
