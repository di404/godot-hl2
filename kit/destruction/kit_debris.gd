class_name KitDebris
## 碎片和爆炸效果的生成工具。可破坏的道具和墙板会用到它，一般不需要直接使用。

## 材质决定了东西碎成什么样子、发出什么声音。
enum BreakMaterial {
	WOOD, ## 木头：碎成块状和长条。
	GLASS, ## 玻璃：碎成很多薄片，很容易碎。
	CONCRETE, ## 水泥或石头：碎成大块，很难打碎。
	METAL, ## 金属：碎成少量的片。
}

## 场景里最多同时存在多少块碎片。超过时最早的碎片会先消失。
static var max_debris := 160
## 碎片多少秒后消失。
static var debris_lifetime := 12.0

## 爆炸最多在地上留下多少块焦痕。超过时最早的会先消失。
static var max_scorch_marks := 24

static var _alive: Array[RigidBody3D] = []
static var _scorches: Array[Decal] = []
static var _next_clatter_ms := 0
static var _pieces := {} # material -> the debris meshes modelled in Blender for it
static var _sprite_materials := {}

# Broken pieces, modelled in Blender: a few chunks for each material, each one fitting a 1 m box.
const _DEBRIS_MODEL := preload("res://kit/models/debris.gltf")
const _PIECE_NAMES := {
	BreakMaterial.WOOD: "Wood",
	BreakMaterial.GLASS: "Glass",
	BreakMaterial.CONCRETE: "Concrete",
	BreakMaterial.METAL: "Metal",
}
# Sprites from the Kenney Particle Pack (CC0) for fire, smoke, sparks and scorch marks.
const _SMOKE := [preload("res://kit/effects/smoke_02.png"), preload("res://kit/effects/smoke_04.png"),
		preload("res://kit/effects/smoke_07.png")]
const _FIRE := preload("res://kit/effects/fire_01.png")
const _FLAME := preload("res://kit/effects/flame_05.png")
const _FLASH := preload("res://kit/effects/star_06.png")
const _DOT := preload("res://kit/effects/circle_05.png")
const _DIRT := preload("res://kit/effects/dirt_01.png")
const _SCORCH := [preload("res://kit/effects/scorch_02.png"), preload("res://kit/effects/scorch_03.png")]

const _SOUNDS := {
	BreakMaterial.WOOD: preload("res://kit/sounds/break_wood.wav"),
	BreakMaterial.GLASS: preload("res://kit/sounds/break_glass.wav"),
	BreakMaterial.CONCRETE: preload("res://kit/sounds/break_concrete.wav"),
	BreakMaterial.METAL: preload("res://kit/sounds/break_concrete.wav"),
}
const _IMPACT_SOUNDS := {
	BreakMaterial.WOOD: preload("res://kit/sounds/impact_wood.wav"),
	BreakMaterial.GLASS: preload("res://kit/sounds/impact_glass.wav"),
	BreakMaterial.CONCRETE: preload("res://kit/sounds/impact.wav"),
	BreakMaterial.METAL: preload("res://kit/sounds/impact_metal.wav"),
}
const _SLIDE_WOOD := preload("res://kit/sounds/scrape_wood.wav")
const _SLIDE_METAL := preload("res://kit/sounds/scrape_metal.wav")
const _EXPLOSION_SOUND := preload("res://kit/sounds/explosion.wav")


static func default_color(material: BreakMaterial) -> Color:
	match material:
		BreakMaterial.GLASS: return Color(0.7, 0.85, 0.95, 0.35)
		BreakMaterial.CONCRETE: return Color(0.55, 0.55, 0.53)
		BreakMaterial.METAL: return Color(0.45, 0.48, 0.5)
	return Color(0.62, 0.45, 0.28)


static func break_sound(material: BreakMaterial) -> AudioStream:
	return _SOUNDS[material]


## The sound something of this material makes when it bumps into things.
static func impact_sound(material: BreakMaterial) -> AudioStream:
	return _IMPACT_SOUNDS[material]


## The looping sound something of this material makes when it slides or rolls.
static func slide_sound(material: BreakMaterial) -> AudioStream:
	return _SLIDE_METAL if material == BreakMaterial.METAL else _SLIDE_WOOD


## Splits a box of the given size into pieces and throws them out.
## xform is the global transform of the box center.
static func shatter_box(world_parent: Node, xform: Transform3D, size: Vector3, material: BreakMaterial,
		color: Color, base_velocity := Vector3.ZERO, push_from := Vector3.INF) -> void:
	# A wooden box (a crate) breaks into the boards it was made of.
	if material == BreakMaterial.WOOD and minf(size.x, minf(size.y, size.z)) > 0.2:
		_shatter_crate(world_parent, xform, size, color, base_velocity, push_from)
		return
	var grid := _grid_for(size, material)
	var piece := Vector3(size.x / grid.x, size.y / grid.y, size.z / grid.z)
	var density := 0.2 if material == BreakMaterial.GLASS else 0.6
	if material == BreakMaterial.CONCRETE:
		density = 2.0
	for ix in grid.x:
		for iy in grid.y:
			for iz in grid.z:
				var local := Vector3(
					(ix + 0.5) * piece.x - size.x * 0.5,
					(iy + 0.5) * piece.y - size.y * 0.5,
					(iz + 0.5) * piece.z - size.z * 0.5)
				var jitter := Vector3(randf_range(0.6, 1.0), randf_range(0.6, 1.0), randf_range(0.6, 1.0))
				var piece_size := piece * jitter
				if material == BreakMaterial.GLASS:
					piece_size.z = size.z # shards keep the pane's thickness
				var pos := xform * local
				var vel := base_velocity + Vector3(randf_range(-1, 1), randf_range(0, 1.5), randf_range(-1, 1))
				if push_from != Vector3.INF:
					vel += (pos - push_from).normalized() * randf_range(1.0, 3.0)
				spawn_piece(world_parent, Transform3D(xform.basis, pos), piece_size, color, density, vel, material)


static func _shatter_crate(world_parent: Node, xform: Transform3D, size: Vector3, color: Color,
		base_velocity: Vector3, push_from: Vector3) -> void:
	const THICK := 0.05
	var half := size * 0.5
	for a in 3:
		var b := (a + 1) % 3
		var c := (a + 2) % 3
		var boards := clampi(roundi(size[b] / 0.22), 2, 4)
		for side in [-1.0, 1.0]:
			for i in boards:
				var local := Vector3.ZERO
				local[a] = side * (half[a] - THICK * 0.5)
				local[b] = -half[b] + THICK + (i + 0.5) * (size[b] - THICK * 2.0) / boards
				var piece := Vector3.ZERO
				piece[a] = THICK
				piece[b] = (size[b] - THICK * 2.0) / boards * 0.92
				piece[c] = size[c] - THICK * 2.0
				# Some boards snap in two.
				var parts := 2 if randf() < 0.4 else 1
				for k in parts:
					var part_piece := piece
					var part_local := local
					if parts == 2:
						part_piece[c] = piece[c] * 0.5 * 0.96
						part_local[c] = (k - 0.5) * piece[c] * 0.5
					var pos := xform * part_local
					var outward := xform.basis * (Vector3.ZERO if part_local == Vector3.ZERO else part_local.normalized())
					var vel := base_velocity + outward * randf_range(0.5, 1.5) + Vector3(0, randf_range(0.0, 1.0), 0)
					if push_from != Vector3.INF:
						vel += (pos - push_from).normalized() * randf_range(1.0, 3.0)
					var tint := color.darkened(randf_range(0.0, 0.15))
					spawn_piece(world_parent, Transform3D(xform.basis, pos), part_piece, tint, 0.6, vel, BreakMaterial.WOOD)


## Boards nailed across a doorway: each board snaps into two or three pieces.
static func shatter_planks(world_parent: Node, xform: Transform3D, size: Vector3, color: Color,
		push_from := Vector3.INF) -> void:
	var count := maxi(1, roundi(size.y / 0.22))
	var plank_h := size.y / count
	for i in count:
		var parts := randi_range(2, 3)
		var y := -size.y * 0.5 + plank_h * (i + 0.5)
		for k in parts:
			var length := size.x / parts
			var local := Vector3(-size.x * 0.5 + length * (k + 0.5), y, 0)
			var pos := xform * local
			var vel := Vector3(randf_range(-0.5, 0.5), randf_range(0.0, 1.0), randf_range(-0.5, 0.5))
			if push_from != Vector3.INF:
				vel += (pos - push_from).normalized() * randf_range(1.5, 3.5)
			spawn_piece(world_parent, Transform3D(xform.basis, pos), Vector3(length * 0.95, plank_h * 0.85, size.z),
					color.darkened(randf_range(0.0, 0.15)), 0.6, vel, BreakMaterial.WOOD)


## Makes one loose piece of debris. With a material (not -1), it clatters when it lands.
static func spawn_piece(world_parent: Node, xform: Transform3D, size: Vector3, color: Color,
		density: float, velocity: Vector3, material: int = -1) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.collision_layer = KitUtil.LAYER_PROPS
	body.collision_mask = KitUtil.LAYER_WORLD | KitUtil.LAYER_PROPS
	body.mass = clampf(size.x * size.y * size.z * 1000.0 * density, 0.05, 20.0)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _piece_mesh(material)
	mesh.scale = size # every piece in the Blender file fits a 1 m box
	KitUtil.paint(mesh, color) # glass and painted metal take the color; wood and concrete keep their look
	body.add_child(mesh)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	if material >= 0:
		body.contact_monitor = true
		body.max_contacts_reported = 1
		body.body_entered.connect(_clatter.bind(body, material))
	world_parent.add_child(body)
	body.global_transform = xform
	body.linear_velocity = velocity
	body.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	_track(body, mesh)
	return body


# One of the broken pieces modelled for this material, picked at random.
static func _piece_mesh(material: int) -> Mesh:
	if _pieces.is_empty():
		var model := _DEBRIS_MODEL.instantiate()
		for kind: int in _PIECE_NAMES:
			var meshes: Array[Mesh] = []
			for part: MeshInstance3D in model.find_children(_PIECE_NAMES[kind] + "*", "MeshInstance3D", true, false):
				meshes.append(part.mesh)
			_pieces[kind] = meshes
		model.free()
	var list: Array = _pieces.get(material if material >= 0 else BreakMaterial.CONCRETE, [])
	return list.pick_random() if not list.is_empty() else null


## A material for a camera-facing sprite. Particles tint it with their color.
static func sprite_material(texture: Texture2D, additive := false) -> StandardMaterial3D:
	var key := "%d/%s" % [texture.get_instance_id(), additive]
	if _sprite_materials.has(key):
		return _sprite_materials[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = texture
	_sprite_materials[key] = mat
	return mat


static func _sprite(texture: Texture2D, size: float, additive := false) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = sprite_material(texture, additive)
	return quad


# Pieces landing make small knocks, but only a few at a time, so a big break
# sounds like a clatter and not like a wall of noise.
static func _clatter(_other: Node, body: RigidBody3D, material: int) -> void:
	var speed := body.linear_velocity.length()
	if speed < 1.2:
		return
	var now := Time.get_ticks_msec()
	if now < _next_clatter_ms:
		return
	_next_clatter_ms = now + 70
	var volume := linear_to_db(clampf(speed / 6.0, 0.1, 0.6) * clampf(body.mass * 2.0, 0.3, 1.0))
	play_sound_at(body.get_parent(), impact_sound(material), body.global_position, volume)


static func _track(body: RigidBody3D, mesh: MeshInstance3D) -> void:
	var still_alive: Array[RigidBody3D] = []
	for b in _alive:
		if is_instance_valid(b):
			still_alive.append(b)
	_alive = still_alive
	_alive.append(body)
	while _alive.size() > max_debris:
		var old: RigidBody3D = _alive.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	_fade_later(body, mesh, debris_lifetime * randf_range(0.8, 1.2))


# Shrinks a piece away after a while, but never while the player holds it.
static func _fade_later(body: RigidBody3D, mesh: MeshInstance3D, delay: float) -> void:
	var tween := body.create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		var player := KitUtil.find_player(body.get_tree())
		if player and player.has_method("get_held") and player.get_held() == body:
			_fade_later(body, mesh, 3.0)
			return
		var fade := body.create_tween()
		fade.tween_property(mesh, "scale", Vector3.ZERO, 0.6)
		fade.tween_callback(body.queue_free))


static func _grid_for(size: Vector3, material: BreakMaterial) -> Vector3i:
	var piece := 0.2
	match material:
		BreakMaterial.GLASS: piece = 0.18
		BreakMaterial.CONCRETE: piece = 0.35
		BreakMaterial.METAL: piece = 0.4
	var g := Vector3i(
		clampi(roundi(size.x / piece), 1, 6),
		clampi(roundi(size.y / piece), 1, 6),
		clampi(roundi(size.z / piece), 1, 6))
	if material == BreakMaterial.GLASS:
		g.z = 1
	return g


## Plays a one-shot sound at a point in the world.
static func play_sound_at(world_parent: Node, stream: AudioStream, position: Vector3, volume_db := 0.0) -> void:
	if stream == null:
		return
	var audio := AudioStreamPlayer3D.new()
	audio.stream = stream
	audio.volume_db = volume_db
	audio.pitch_scale = randf_range(0.9, 1.1)
	world_parent.add_child(audio)
	audio.global_position = position
	audio.play()
	audio.finished.connect(audio.queue_free)


## Pushes and damages everything around a point. Used by explosive props.
## Damage falls off with distance. Things with apply_damage() take damage,
## physics bodies get pushed, and the player gets knocked back.
static func explode(world: Node3D, center: Vector3, radius: float, force: float, damage: float,
		ignore: Node = null) -> void:
	var space := world.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	query.shape = sphere
	query.transform = Transform3D(Basis(), center)
	query.collide_with_areas = false
	var hits := space.intersect_shape(query, 128)
	var seen := {}
	for hit in hits:
		var body: Node = hit.collider
		if body == null or body == ignore or seen.has(body):
			continue
		seen[body] = true
		var target: Vector3 = body.global_position
		var offset := target - center
		# Measure to the nearest surface we can see, so big walls count as close.
		var distance := offset.length()
		var ray := PhysicsRayQueryParameters3D.create(center, target)
		if ignore is CollisionObject3D:
			ray.exclude = [ignore.get_rid()]
		var ray_hit := space.intersect_ray(ray)
		if not ray_hit.is_empty() and ray_hit.collider == body:
			distance = center.distance_to(ray_hit.position)
		var falloff := clampf(1.0 - distance / radius, 0.0, 1.0)
		if falloff <= 0.0:
			continue
		var dir := offset.normalized() if offset.length() > 0.01 else Vector3.UP
		dir = (dir + Vector3.UP * 0.4).normalized()
		if body is RigidBody3D:
			body.apply_central_impulse(dir * force * falloff * minf(body.mass, 15.0) * 0.5)
		elif body.has_method("apply_knockback"):
			body.apply_knockback(dir * force * 0.4 * falloff)
		if body.has_method("apply_damage"):
			# Deferred so chains of explosions do not all run inside one call.
			body.apply_damage.call_deferred(damage * falloff, center, dir)

	# Shake the view of a nearby player, even outside the blast.
	var player := world.get_tree().get_first_node_in_group("player") as Node3D
	if player and player.has_method("add_shake"):
		var near := clampf(1.0 - player.global_position.distance_to(center) / (radius * 3.0), 0.0, 1.0)
		player.add_shake(near)
	play_sound_at(KitUtil.level_of(world), _EXPLOSION_SOUND, center, 6.0)
	_flash(KitUtil.level_of(world), center, radius)
	_scorch(world, center, radius)


# Leaves a burnt mark on the ground under an explosion.
static func _scorch(world: Node3D, center: Vector3, radius: float) -> void:
	var ray := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.2, center + Vector3.DOWN * 2.0)
	ray.collision_mask = KitUtil.LAYER_WORLD
	var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return
	var decal := Decal.new()
	decal.texture_albedo = _SCORCH.pick_random()
	decal.modulate = Color(0.06, 0.05, 0.04, 0.9) # the sprite is white; the mark is soot
	var width := radius * randf_range(0.9, 1.2)
	decal.size = Vector3(width, 1.0, width)
	decal.cull_mask = 1
	KitUtil.level_of(world).add_child(decal)
	var normal: Vector3 = hit.normal
	var side := normal.cross(Vector3.FORWARD if absf(normal.z) < 0.9 else Vector3.RIGHT).normalized()
	decal.global_transform = Transform3D(Basis(side, normal, side.cross(normal)), hit.position)
	decal.rotate_object_local(Vector3.UP, randf() * TAU)
	var alive: Array[Decal] = []
	for d in _scorches:
		if is_instance_valid(d):
			alive.append(d)
	alive.append(decal)
	while alive.size() > max_scorch_marks:
		alive.pop_front().queue_free()
	_scorches = alive


static func _flash(parent: Node, center: Vector3, radius: float) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = center
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 8.0
	light.omni_range = radius * 2.5
	root.add_child(light)
	var tween := root.create_tween().set_parallel(true)
	tween.tween_property(light, "light_energy", 0.0, 0.5)
	# A bright star of light and a ball of fire that blow up and fade in a moment.
	for layer in [[_FLASH, radius * 1.6, Color(1.0, 0.85, 0.6), 0.25], [_FIRE, radius * 1.1, Color(1.0, 0.6, 0.25), 0.45]]:
		var sprite := MeshInstance3D.new()
		sprite.mesh = _sprite(layer[0], 1.0, true)
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: StandardMaterial3D = sprite_material(layer[0], true).duplicate()
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.vertex_color_use_as_albedo = false
		mat.albedo_color = layer[2]
		sprite.material_override = mat
		sprite.scale = Vector3.ONE * layer[1] * 0.3
		root.add_child(sprite)
		tween.tween_property(sprite, "scale", Vector3.ONE * layer[1], layer[3]).set_ease(Tween.EASE_OUT)
		tween.tween_property(mat, "albedo_color:a", 0.0, layer[3]).set_ease(Tween.EASE_IN)
	# Smoke that billows up and fades, and a spray of hot sparks.
	for texture in _SMOKE:
		var smoke := _burst(root, _sprite(texture, 1.6), 5, 2.8)
		smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		smoke.emission_sphere_radius = radius * 0.2
		smoke.direction = Vector3.UP
		smoke.spread = 60.0
		smoke.initial_velocity_min = 0.6
		smoke.initial_velocity_max = 1.8
		smoke.gravity = Vector3(0, 0.35, 0)
		smoke.damping_min = 0.6
		smoke.damping_max = 1.0
		smoke.angle_min = -180.0
		smoke.angle_max = 180.0
		smoke.scale_amount_curve = _curve(0.5, 2.4)
		smoke.color_ramp = _fade(Color(0.22, 0.21, 0.2, 0.75), Color(0.45, 0.44, 0.43, 0.0))
	var sparks := _burst(root, _sprite(_DOT, 0.07, true), 28, 0.9)
	sparks.spread = 180.0
	sparks.initial_velocity_min = 4.0
	sparks.initial_velocity_max = 9.0
	sparks.gravity = Vector3(0, -9.8, 0)
	sparks.color_ramp = _fade(Color(1.0, 0.85, 0.5, 1.0), Color(1.0, 0.35, 0.1, 0.0))
	tween.chain().tween_interval(2.6)
	tween.chain().tween_callback(root.queue_free)


# A one-shot burst of particles that starts right away.
static func _burst(parent: Node, mesh: Mesh, amount: int, lifetime: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = lifetime
	p.mesh = mesh
	parent.add_child(p)
	p.emitting = true
	return p


static func _curve(from: float, to: float) -> Curve:
	var curve := Curve.new()
	curve.max_value = maxf(from, to)
	curve.add_point(Vector2(0, from))
	curve.add_point(Vector2(1, to))
	return curve


static func _fade(from: Color, to: Color) -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, from)
	ramp.set_color(1, to)
	return ramp


## A small burst where something hit hard: sparks for metal, dust for wood and concrete.
## strength is roughly the impact speed in m/s.
static func impact_puff(parent: Node, at: Vector3, material: BreakMaterial, strength: float) -> void:
	if material == BreakMaterial.GLASS:
		return
	var sparks := material == BreakMaterial.METAL
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 1.0
	p.amount = int(clampf(strength * 3.0, 10.0, 30.0))
	p.lifetime = 0.45 if sparks else 0.9
	p.spread = 70.0 if sparks else 180.0
	p.direction = Vector3.UP
	p.initial_velocity_min = strength * (0.5 if sparks else 0.1)
	p.initial_velocity_max = strength * (1.0 if sparks else 0.3)
	p.gravity = Vector3(0, -9.8, 0) if sparks else Vector3(0, 0.3, 0)
	p.damping_min = 0.0 if sparks else 2.0
	p.damping_max = 0.0 if sparks else 3.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	if not sparks:
		p.scale_amount_curve = _curve(0.4, 1.6)
	if sparks:
		# Sparks are small hot dots that fall as they cool.
		p.mesh = _sprite(_DOT, 0.04, true)
		p.color_ramp = _fade(Color(1.0, 0.85, 0.5, 1.0), Color(1.0, 0.35, 0.1, 0.0))
	else:
		# Dust: a little puff of smoke, and grit for concrete.
		p.mesh = _sprite(_DIRT if material == BreakMaterial.CONCRETE else _SMOKE[1], 0.3)
		p.angle_min = -180.0
		p.angle_max = 180.0
		var tint := default_color(material).lerp(Color(0.6, 0.58, 0.55), 0.6)
		p.color_ramp = _fade(Color(tint.r, tint.g, tint.b, 0.55), Color(tint.r, tint.g, tint.b, 0.0))
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


## A small fire that sticks to `parent`: rising flames, a flickering light and a crackle.
## Flames are left behind in the world, so a burning thing that moves trails fire.
## Remove it with queue_free(). Used by burning explosive barrels.
static func make_fire(parent: Node3D, offset: Vector3, width := 0.4) -> Node3D:
	var root := Node3D.new()
	root.name = "Fire"
	parent.add_child(root, false, Node.INTERNAL_MODE_BACK)
	root.position = offset
	var p := CPUParticles3D.new()
	p.local_coords = false
	p.amount = 40
	p.lifetime = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = width * 0.5
	p.direction = Vector3.UP
	p.spread = 15.0
	p.gravity = Vector3(0, 2.5, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1.0))
	shrink.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = shrink
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.9, 0.5, 1.0))
	ramp.add_point(0.4, Color(1.0, 0.45, 0.1, 0.9))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.3, 0.1, 0.05, 0.0))
	p.color_ramp = ramp
	p.mesh = _sprite(_FLAME, 0.4, true)
	p.angle_min = -12.0
	p.angle_max = 12.0
	root.add_child(p)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color(1.0, 0.55, 0.2)
	light.light_energy = 1.5
	light.omni_range = 4.0
	light.position = Vector3(0, 0.3, 0)
	root.add_child(light)
	var audio := AudioStreamPlayer3D.new()
	audio.stream = preload("res://kit/sounds/fire.wav")
	audio.volume_db = -4.0
	audio.max_distance = 15.0
	audio.autoplay = true
	root.add_child(audio)
	return root
