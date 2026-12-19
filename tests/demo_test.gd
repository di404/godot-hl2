extends Node
# Plays through the demo level by script and checks that each module still does its job.
# Run it from the project folder:  godot --headless --path . res://tests/demo_test.tscn
# The exit code is the number of failed checks.

var level: Node3D
var player: Player
var failures := 0


func _ready() -> void:
	level = load("res://demo/demo_level.tscn").instantiate()
	add_child(level)
	player = Kit.player
	await _wait(2.0)

	_check("player spawned", player != null and player.is_on_floor())

	# Buttons wired to a gate and a lamp.
	var gate: Door = _n("Interactive/Gate")
	_n("Interactive/GateButton").press()
	await _wait(3.0)
	_check("gate button opens the gate", gate.get_open_amount() > 0.99)
	var lamp: Lamp = _n("Interactive/SideRoomLamp")
	_n("Interactive/LampButton").press()
	await _wait(0.5)
	_check("lamp button turns the lamp on", lamp.on)

	# Valve held by the player lifts the shutter, which falls back after letting go.
	var valve: Valve = _n("Interactive/StoreValve")
	var shutter: Door = _n("Interactive/StoreShutter")
	player.global_position = valve.global_position + Vector3(0, -1.15, -1.0)
	player.view.look_toward(valve.global_position, 0.0)
	await _wait(0.3)
	player.hands.using = valve
	valve.interact(player)
	await _wait(1.0)
	var mid := shutter.get_open_amount()
	await _wait(1.2)
	_check("valve lifts the shutter as it turns (%.2f then %.2f)" % [mid, shutter.get_open_amount()],
			mid > 0.2 and shutter.get_open_amount() > 0.95)
	player.hands.using = null
	await _wait(2.0)
	_check("shutter sinks after letting go", shutter.get_open_amount() < 0.95)

	# Three crates on the pressure plate open the closet.
	var plate: Node3D = _n("Interactive/PressurePlate")
	var closet: Door = _n("Interactive/ClosetShutter")
	var i := 0
	for crate_name in ["SideCrate1", "SideCrate2", "SideCrate3"]:
		var crate: RigidBody3D = _n("Props/" + crate_name)
		crate.global_position = plate.global_position + Vector3((i - 1) * 0.45, 0.5 + i * 0.7, 0)
		crate.linear_velocity = Vector3.ZERO
		i += 1
	await _wait(3.0)
	_check("crates on the plate open the closet (weight %.0f)" % plate.get_weight(), closet.get_open_amount() > 0.9)

	# The explosive barrel blows open the cracked wall.
	var wall := _n("Interactive/CrackedWall")
	_n("Props/ExplosiveBarrel/Explosive").explode()
	await _wait(1.0)
	_check("explosion breaks the cracked wall", not is_instance_valid(wall))

	# A crate breaks into boards; a supply box drops a health kit.
	var crate := _n("Props/Crate1")
	Hit.deal(crate, Hit.create(100.0, crate.global_position, Vector3.DOWN))
	await _wait(0.2)
	_check("crate breaks", not is_instance_valid(crate))
	var kits_before := _count(HealthPickup)
	var box := _n("Props/StoreCrate")
	Hit.deal(box, Hit.create(100.0, box.global_position, Vector3.DOWN))
	await _wait(0.5)
	_check("supply box leaves a health kit", _count(HealthPickup) == kits_before + 1)

	# Things float in the pool and the iron block sinks.
	var floater: RigidBody3D = _n("Props/FloatingCrate1")
	var iron: RigidBody3D = _n("Props/IronBlock")
	iron.global_position = Vector3(-16, 0.5, 5)
	await _wait(5.0)
	_check("crate floats (y %.2f)" % floater.global_position.y, absf(floater.global_position.y + 0.25) < 0.3)
	_check("iron block sinks (y %.2f)" % iron.global_position.y, iron.global_position.y < -1.5)

	# A crate dropped in tumbling comes to rest floating flat.
	floater.global_position += Vector3(0, 1.5, 0)
	floater.rotation = Vector3(0.6, 0.3, 0.9)
	floater.linear_velocity = Vector3.ZERO
	await _wait(5.0)
	var up := floater.global_basis.orthonormalized()
	var level := maxf(maxf(absf(up.x.y), absf(up.y.y)), absf(up.z.y))
	_check("dropped crate floats flat and still (level %.3f, spin %.2f)" % [level, floater.angular_velocity.length()],
			level > 0.99 and floater.angular_velocity.length() < 0.2 and absf(floater.global_position.y + 0.25) < 0.1)

	# Walking into room B plays the scripted scene, which ends with the exit open.
	var scene: Sequence = _n("Story/RoomBScene")
	var exit: Door = _n("Interactive/ExitDoor")
	player.global_position = Vector3(0, 0.1, -12.5)
	await _wait(0.5)
	_check("trigger starts the scene", scene.is_playing)
	await _wait(9.0)
	_check("scene locks and then frees the player", not player.input_locked)
	var helper: Node3D = _n("Interactive/Helper")
	_check("helper walked to the marker", helper.global_position.distance_to(Vector3(-1.5, 0, -19)) < 0.3)
	player.global_position = helper.global_position + Vector3(0, 0.1, 2.0)
	await _wait(8.0)
	_check("scene finishes and opens the exit (playing %s, exit %.2f)" % [scene.is_playing, exit.get_open_amount()],
			not scene.is_playing and exit.get_open_amount() > 0.99)

	# Dying after passing the room B checkpoint brings the player back there.
	var checkpoint: Node3D = _n("Interactive/RoomBCheckpoint")
	player.health.take_damage(Hit.create(1000.0, player.global_position))
	await _wait(4.0)
	_check("player comes back at the checkpoint (%.2f m away)" % player.global_position.distance_to(checkpoint.global_position),
			player.global_position.distance_to(checkpoint.global_position) < 0.6 and not player.is_dead)

	# Pressing E at a door opens it.
	var door: Door = _n("Interactive/SideDoor")
	var middle := door.global_position + door.global_basis.x * 0.5 + Vector3.UP * 1.2
	for side in [1.0, -1.0]:
		if door.get_open_amount() < 0.5:
			player.global_position = middle + door.global_basis.z * side * 1.3 - Vector3.UP * 1.2
			player.view.look_toward(middle, 0.0)
			await _wait(0.4)
			_tap(&"interact")
			await _wait(1.5)
	_check("pressing E opens the side door (%.2f)" % door.get_open_amount(), door.get_open_amount() > 0.9)

	# Walking into the ladder climbs it.
	var ladder: Node3D = _n("Interactive/Ladder")
	player.global_position = ladder.global_position - ladder.global_basis.z * 0.7 + Vector3.UP * 0.1
	player.view.look_toward(ladder.global_position + Vector3.UP * 2.0, 0.0)
	await _wait(0.3)
	var start_y := player.global_position.y
	Input.action_press(&"move_forward")
	await _wait(2.0)
	Input.action_release(&"move_forward")
	_check("walking into the ladder climbs it (%.2f m up)" % (player.global_position.y - start_y),
			player.global_position.y - start_y > 1.2)

	# Standing on one end tips the seesaw.
	var seesaw: Seesaw = _n("Interactive/Seesaw")
	player.global_position = seesaw.global_position + seesaw.global_basis.z * 1.4 + Vector3.UP * 1.2
	await _wait(2.5)
	_check("standing on the seesaw tips it (%.1f degrees)" % seesaw.get_tilt(), seesaw.get_tilt() > 8.0)

	# Picking up a crate and throwing it.
	var thrown: RigidBody3D = _n("Props/SmallBox1")
	if thrown:
		player.global_position = Vector3(3, 0.1, 6)
		await _wait(0.5)
		thrown.global_position = player.global_position + Vector3(0, 1, -1.2)
		thrown.linear_velocity = Vector3.ZERO
		player.view.look_toward(thrown.global_position, 0.0)
		await _wait(0.1)
		player.hands.pick_up(thrown)
		await _wait(0.5)
		var carried := player.hands.held == thrown
		player.hands.throw()
		await _wait(0.1)
		_check("picks up and throws a crate (speed %.1f)" % thrown.linear_velocity.length(),
				carried and thrown.linear_velocity.length() > 5.0)

	print("TEST DONE, %d failure(s)" % failures)
	get_tree().quit(failures)


func _tap(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().physics_frame
	var release := InputEventAction.new()
	release.action = action
	Input.parse_input_event(release)


func _n(path: String) -> Node:
	return level.get_node_or_null(path)


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, true, true).timeout


func _count(type: Variant) -> int:
	return level.find_children("*", "", true, false).filter(func(n: Node) -> bool: return is_instance_of(n, type)).size()


func _check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1
