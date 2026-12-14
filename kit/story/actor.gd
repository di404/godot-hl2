@tool
@icon("res://kit/icons/actor.svg")
class_name Actor
extends AnimatableBody3D
## 一个简单的人形替身，用来在剧情演出里当角色。它会挡住玩家，可以用 StepMove（勾选 Walk）让它走动，
## 也可以在 StepSubtitle 的 Voice From 里选它，让配音从它身上发出来。
## 玩家走近时它会转头看着玩家，说话时会轻轻点头，显得像个活人。
## 想换成自己的模型，把 MeshInstance3D 和 CollisionShape3D 作为子节点加进来，自带的样子就会消失。

## 身高（米）。
@export_range(0.5, 3.0, 0.05, "suffix:m") var height := 1.75:
	set(value):
		height = value
		_rebuild()
## 身体的颜色，用来区分不同的角色。
@export var color := Color(0.3, 0.5, 0.35):
	set(value):
		color = value
		_rebuild()
## 玩家走到这个距离以内时，它会转头看着玩家。设为 0 就不看。
@export_range(0.0, 30.0, 0.5, "suffix:m") var look_at_player_within := 8.0

## 走路时的脚步声。用 StepMove 让它走动时会自动播放。清空就没有声音。
@export var footstep_sounds: Array[AudioStream] = [
	preload("res://kit/sounds/step1.wav"), preload("res://kit/sounds/step2.wav"),
	preload("res://kit/sounds/step3.wav"), preload("res://kit/sounds/step4.wav"),
]

@export_group("Talking")
## 名字，显示在字幕前面。
@export var speaker_name := ""
## 玩家看着它按 E 时说的话，一次说一句，按顺序轮流说。不填就不能和它说话。
@export_multiline var lines: PackedStringArray = []
## 被扔过来的东西砸到、或者被玩家推一把时说的话，随机挑一句。不填就只会缩一下，不说话。
@export var hit_lines: PackedStringArray = ["嘿！", "别朝我扔东西！", "小心点！"]

var _next_line := 0

const _RADIUS := 0.3
const _MAX_TURN := deg_to_rad(75.0)
const _MAX_TILT := deg_to_rad(30.0)
const _STRIDE := 0.75

var _parts: Array[Node3D] = []
var _head: Node3D
var _look := Quaternion.IDENTITY # where the head points, before the talking nod
var _talk_time := 0.0
var _talk_phase := 0.0
var _last_feet := Vector3.INF
var _walked := 0.0
var _step_audio: AudioStreamPlayer3D
var _flinch := 0.0 # 1 right after being hit, fades to 0
var _next_hit_line_ms := 0


func _init() -> void:
	collision_layer = KitUtil.LAYER_WORLD
	collision_mask = 0


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for part in _parts:
		part.queue_free()
	_parts.clear()
	_head = null
	if KitUtil.has_custom_shape(self):
		return
	var body_height := height - _RADIUS * 2.0
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = _RADIUS
	capsule.height = body_height
	body.mesh = capsule
	body.position.y = body_height * 0.5
	body.material_override = KitUtil.color_material(color)
	_keep(body)

	var shape := CollisionShape3D.new()
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = _RADIUS
	cap_shape.height = height
	shape.shape = cap_shape
	shape.position.y = height * 0.5
	_keep(shape)

	# The head turns on its own, so it sits on a pivot at neck height.
	_head = Node3D.new()
	_head.position.y = body_height - _RADIUS * 0.3
	_keep(_head)
	var skull := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = _RADIUS * 0.9
	sphere.height = _RADIUS * 1.8
	skull.mesh = sphere
	skull.position.y = _RADIUS * 0.9
	skull.material_override = KitUtil.color_material(color.lightened(0.25))
	_head.add_child(skull)
	var eyes := MeshInstance3D.new()
	var visor := BoxMesh.new()
	visor.size = Vector3(_RADIUS * 1.3, _RADIUS * 0.3, _RADIUS * 0.4)
	eyes.mesh = visor
	eyes.position = Vector3(0, _RADIUS * 1.0, -_RADIUS * 0.75)
	eyes.material_override = KitUtil.color_material(Color(0.08, 0.08, 0.1))
	_head.add_child(eyes)


func _keep(part: Node3D) -> void:
	KitUtil.add_internal(self, part)
	_parts.append(part)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_update_footsteps()
	if _head == null:
		return
	var target := Basis.IDENTITY
	var player := KitUtil.find_player(get_tree()) as Node3D
	if player and look_at_player_within > 0.0:
		var eye: Vector3 = player.global_position + Vector3.UP * 1.6
		var local := global_basis.inverse() * (eye - _head.global_position)
		if local.length() < look_at_player_within and local.length() > 0.2:
			var yaw := atan2(-local.x, -local.z)
			var pitch := atan2(local.y, Vector2(local.x, local.z).length())
			if absf(yaw) < _MAX_TURN * 1.6: # does not look at someone right behind it
				target = Basis.from_euler(Vector3(clampf(pitch, -_MAX_TILT, _MAX_TILT), clampf(yaw, -_MAX_TURN, _MAX_TURN), 0.0))
	_look = _look.slerp(target.get_rotation_quaternion(), minf(1.0, delta * 5.0))
	# While talking, the head nods and tilts a little, so you can tell who speaks.
	var nod := Basis.IDENTITY
	if _talk_time > 0.0:
		_talk_time -= delta
		_talk_phase += delta
		var fade := minf(_talk_time * 4.0, 1.0)
		nod = Basis.from_euler(Vector3(sin(_talk_phase * 9.0) * 0.07, 0.0, sin(_talk_phase * 3.3) * 0.04) * fade)
	# A hit snaps the head back for a moment.
	if _flinch > 0.0:
		_flinch = maxf(_flinch - delta * 3.0, 0.0)
		nod = Basis.from_euler(Vector3(0.45 * _flinch * _flinch, 0.0, 0.0)) * nod
	_head.basis = Basis(_look) * nod


# Plays a step sound every stride while something moves the actor along the ground.
func _update_footsteps() -> void:
	var feet := global_position
	if _last_feet != Vector3.INF:
		_walked += Vector2(feet.x - _last_feet.x, feet.z - _last_feet.z).length()
	_last_feet = feet
	if _walked < _STRIDE:
		return
	_walked = 0.0
	if footstep_sounds.is_empty():
		return
	if _step_audio == null:
		_step_audio = AudioStreamPlayer3D.new()
		_step_audio.volume_db = -8.0
		KitUtil.add_internal(self, _step_audio)
	_step_audio.stream = footstep_sounds.pick_random()
	_step_audio.pitch_scale = randf_range(0.9, 1.05)
	_step_audio.play()


## Makes the actor nod along for a few seconds, as if it is talking.
## StepSubtitle calls this when Voice From is this actor.
func talk(seconds: float) -> void:
	_talk_time = maxf(_talk_time, seconds)


## True while the actor is talking.
func is_talking() -> bool:
	return _talk_time > 0.0


func can_interact(_player: Node) -> bool:
	return not lines.is_empty()


func get_interact_prompt() -> String:
	return "说话"


## Says the next line as a subtitle.
func interact(_player: Node) -> void:
	if lines.is_empty():
		return
	var hud := get_tree().get_first_node_in_group("hud")
	var text := lines[_next_line % lines.size()]
	_next_line += 1
	var time := clampf(1.5 + text.length() * 0.12, 2.0, 6.0)
	talk(time)
	if hud:
		hud.show_subtitle(text, speaker_name, time)


## Called when something hits the actor (a thrown crate, a shove, an explosion).
## It cannot be hurt; it flinches and says one of its hit lines.
func apply_damage(_amount: float, _at := Vector3.INF, _direction := Vector3.ZERO, _from_explosion := true) -> void:
	_flinch = 1.0
	if hit_lines.is_empty() or is_talking() or Time.get_ticks_msec() < _next_hit_line_ms:
		return
	_next_hit_line_ms = Time.get_ticks_msec() + 2500
	var text := hit_lines[randi() % hit_lines.size()]
	var time := clampf(1.0 + text.length() * 0.12, 1.5, 4.0)
	talk(time)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud:
		hud.show_subtitle(text, speaker_name, time)


## True while the actor is turning its head toward the player.
func is_looking_at_player() -> bool:
	return _head != null and _look.get_angle() > 0.05
