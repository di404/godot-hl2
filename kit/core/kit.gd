extends Node
## 全局的 Kit 节点（自动加载）。它记着玩家和 HUD，统一管理一次性的声音、特效和碎片，
## 用对象池反复利用它们，所以大量破坏和爆炸时也不会卡。它还管着“听觉”：
## 水下和被炸后声音发闷，以及换关卡时声音淡入淡出。

## 同时最多播放多少个一次性的 3D 声音。
const SOUND_VOICES := 24
## 场景里最多同时有多少块碎片，超过时最早的碎片先消失。
const MAX_DEBRIS := 160
## 碎片多少秒后消失。
const DEBRIS_LIFETIME := 12.0
## 地上最多留多少块焦痕。
const MAX_SCORCH_MARKS := 24

const _DEBRIS_PIECE := preload("res://kit/effects/debris_piece.tscn")
const _SCORCH := preload("res://kit/effects/scorch.tscn")

## The player of the current level, or null. The player sets this itself.
var player: Player
## The player's HUD, or null.
var hud: PlayerHUD
## While a level loads after change_level(): how long it takes to fade in. The HUD starts black.
var arrival_fade := 0.0
## While a level loads after change_level(keep_health): the health the player arrives with, or -1.
var carried_health := -1.0

var _voices: Array[AudioStreamPlayer3D] = []
var _next_voice := 0
var _effect_pools := {} # PackedScene -> Array[Effect] that are free
var _debris: Array[DebrisPiece] = []
var _free_debris: Array[DebrisPiece] = []
var _scorches: Array[Decal] = []
var _next_scorch := 0
var _next_clatter_ms := 0
# Hearing. The Master bus has a low-pass filter (Muffle) and a volume control (Fade),
# set up in res://default_bus_layout.tres.
var _muffle: AudioEffectLowPassFilter
var _fade: AudioEffectAmplify
var _underwater := false
var _stun := 0.0
const _BUS_MUFFLE := 0
const _BUS_FADE := 1
const _UNDERWATER_CUTOFF := 700.0
const _STUN_CUTOFF := 400.0
const _OPEN_CUTOFF := 20000.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for i in SOUND_VOICES:
		var voice := AudioStreamPlayer3D.new()
		voice.name = "Voice%d" % i
		add_child(voice)
		_voices.append(voice)
	get_tree().scene_changed.connect(clear)
	# Any node with an `outputs` list is wired up as it enters the game, so scripts need no setup code.
	get_tree().node_added.connect(_wire_up)
	if AudioServer.get_bus_effect_count(0) > _BUS_FADE:
		_muffle = AudioServer.get_bus_effect(0, _BUS_MUFFLE) as AudioEffectLowPassFilter
		_fade = AudioServer.get_bus_effect(0, _BUS_FADE) as AudioEffectAmplify
	else:
		push_warning("The Master bus is missing its Muffle and Fade effects (res://default_bus_layout.tres).")
	set_process(false)


## Plays a one-shot sound at a point. Pitch varies a little so repeats do not sound the same.
func play_sound(stream: AudioStream, at: Vector3, volume_db := 0.0, pitch_variation := 0.1) -> void:
	if stream == null:
		return
	var voice := _free_voice()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	voice.global_position = at
	voice.play()


## A small knock for loose pieces landing. Rate-limited, so a pile of debris clatters
## instead of roaring.
func play_clatter(stream: AudioStream, at: Vector3, volume_db: float) -> void:
	var now := Time.get_ticks_msec()
	if now < _next_clatter_ms:
		return
	_next_clatter_ms = now + 70
	play_sound(stream, at, volume_db)


## Shows an effect scene (an explosion, a puff of dust, a splash) at a place.
## Effects are reused, so this is cheap to call often.
func spawn_effect(scene: PackedScene, xform: Transform3D, strength := 1.0) -> Effect:
	if scene == null:
		return null
	var pool: Array = _effect_pools.get_or_add(scene, [])
	var effect: Effect = pool.pop_back() if not pool.is_empty() else null
	if effect == null:
		effect = scene.instantiate() as Effect
		if effect == null:
			push_error("%s 不是一个特效场景（根节点要用 Effect 脚本）。" % scene.resource_path)
			return null
		effect.finished.connect(_recycle_effect.bind(effect, pool))
		add_child(effect)
	effect.global_transform = xform
	effect.play(strength)
	return effect


## Throws out a loose piece of debris. It fades away after a while.
func spawn_debris(mesh: Mesh, xform: Transform3D, size: Vector3, velocity: Vector3, surface: Surface) -> void:
	var piece: DebrisPiece
	if not _free_debris.is_empty():
		piece = _free_debris.pop_back()
	elif _debris.size() >= MAX_DEBRIS:
		piece = _debris.pop_front()
		piece.retire()
	else:
		piece = _DEBRIS_PIECE.instantiate()
		piece.retired.connect(_recycle_debris.bind(piece))
		add_child(piece)
	_debris.append(piece)
	piece.launch(mesh, xform, size, velocity, surface, DEBRIS_LIFETIME * randf_range(0.8, 1.2))


## Leaves a burnt mark where a ray down from `at` hits the ground.
func add_scorch(at: Vector3, width: float) -> void:
	var space := get_viewport().world_3d.direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.2, at + Vector3.DOWN * 2.0, Layers.WORLD)
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return
	var decal: Decal
	if _scorches.size() < MAX_SCORCH_MARKS:
		decal = _SCORCH.instantiate()
		add_child(decal)
		_scorches.append(decal)
	else:
		decal = _scorches[_next_scorch]
		_next_scorch = (_next_scorch + 1) % MAX_SCORCH_MARKS
	var normal: Vector3 = hit.normal
	var side := normal.cross(Vector3.FORWARD if absf(normal.z) < 0.9 else Vector3.RIGHT).normalized()
	decal.global_transform = Transform3D(Basis(side, normal, side.cross(normal)), hit.position)
	decal.rotate_object_local(Vector3.UP, randf() * TAU)
	decal.size = Vector3(width, 1.0, width)
	decal.visible = true


## Shakes the player's view. amount 1 is a nearby explosion.
func shake(amount: float) -> void:
	if player:
		player.view.add_shake(amount)


## Makes everything sound dull, as heard from under water.
func set_underwater(under: bool) -> void:
	_underwater = under
	_update_muffle()


## Muffles hearing for a few seconds, as after a blast. It comes back slowly.
func stun_hearing(seconds: float) -> void:
	_stun = maxf(_stun, seconds)
	set_process(true)


## Fades all game sound out (silent = true) or back in.
func fade_sound(silent: bool, duration := 1.0) -> void:
	if _fade == null:
		return
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(func(v: float) -> void: _fade.volume_db = linear_to_db(maxf(v, 0.001)),
			db_to_linear(_fade.volume_db), 0.0 if silent else 1.0, maxf(duration, 0.01))
	await tween.finished


## Changes to another level: the screen and sound fade out, the level loads, and both fade back in.
func change_level(path: String, fade_seconds := 1.0, keep_health := false) -> void:
	carried_health = -1.0
	if player:
		player.input_locked = true
		if keep_health and player.health.health > 0.0:
			carried_health = player.health.health
	if fade_seconds > 0.0:
		fade_sound(true, fade_seconds)
		if hud:
			await hud.fade(true, fade_seconds)
	arrival_fade = fade_seconds
	get_tree().change_scene_to_file(path)


func _process(delta: float) -> void:
	_stun = maxf(_stun - delta, 0.0)
	_update_muffle()
	if _stun <= 0.0:
		set_process(false)


func _update_muffle() -> void:
	if _muffle == null:
		return
	var cutoff := _UNDERWATER_CUTOFF if _underwater else _OPEN_CUTOFF
	if _stun > 0.0:
		# Fully muffled at first; hearing comes back over the last 1.5 seconds.
		var k := clampf(_stun / 1.5, 0.0, 1.0)
		cutoff = minf(cutoff, _STUN_CUTOFF * pow(_OPEN_CUTOFF / _STUN_CUTOFF, 1.0 - k))
	_muffle.cutoff_hz = cutoff
	AudioServer.set_bus_effect_enabled(0, _BUS_MUFFLE, cutoff < _OPEN_CUTOFF * 0.95)


## Removes all debris, marks and effects, as when a new level starts.
func clear() -> void:
	_underwater = false
	_stun = 0.0
	_update_muffle()
	for piece in _debris.duplicate():
		piece.retire()
	for decal in _scorches:
		decal.visible = false
	for voice in _voices:
		voice.stop()
	if arrival_fade > 0.0:
		fade_sound(false, arrival_fade)
		arrival_fade = 0.0


func _wire_up(node: Node) -> void:
	var outputs: Variant = node.get(&"outputs")
	# A node that listens to another node's events (EventListener) wires itself.
	if outputs is Array and not outputs.is_empty() and not node.has_meta(&"_output_wires") \
			and not node.has_method(&"get_event_source"):
		Output.bind_all(node, outputs)


func _free_voice() -> AudioStreamPlayer3D:
	for i in SOUND_VOICES:
		var voice := _voices[(_next_voice + i) % SOUND_VOICES]
		if not voice.playing:
			_next_voice = (_next_voice + i + 1) % SOUND_VOICES
			return voice
	# All busy: take the one that started longest ago.
	var oldest := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % SOUND_VOICES
	return oldest


func _recycle_effect(effect: Effect, pool: Array) -> void:
	pool.append(effect)


func _recycle_debris(piece: DebrisPiece) -> void:
	_debris.erase(piece)
	_free_debris.append(piece)
