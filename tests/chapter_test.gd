extends Node
# Plays the three levels of chapter 1 by script and checks each puzzle still works.
# Run it from the project folder:  godot --headless --path . res://tests/chapter_test.tscn
# The exit code is the number of failed checks.

var level: Node3D
var player: Player
var failures := 0


func _ready() -> void:
	await _pump_station()
	await _canal()
	await _station()
	print("TEST DONE, %d failure(s)" % failures)
	get_tree().quit(failures)


func _pump_station() -> void:
	await _open("res://demo/chapter/01_pump_station.tscn")
	var water: Water = _n("Machines/Water")
	var crane: Crane = _n("Machines/Crane")
	var wire: LiveWire = _n("Machines/LiveWire")
	var gate: Mover = _n("Machines/SluiceGate")

	# The flooded hall is live: falling in hurts.
	player.global_position = Vector3(-7, 1.6, -11)
	await _wait(1.0)
	_check("live water hurts the player (health %.0f)" % player.health.health, player.health.health < 100.0)
	player.health.restore()

	# The crane carries the deck plate over the gap in the gallery.
	player.global_position = Vector3(8.0, 4.6, -1.4)
	await _wait(0.5)
	_n("Interactive/CraneButton").call(&"interact", player)
	await _wait(17.0)
	var plate: Node3D = crane.get_node("Trolley/Hook")
	_check("crane lays the plate across the gap (%s)" % str(plate.global_position.snapped(Vector3.ONE * 0.1)),
			plate.global_position.distance_to(Vector3(10.6, 4.56, -12.0)) < 0.3 and not crane.is_busy())
	player.global_transform = Transform3D(Basis(), Vector3(10.6, 4.9, -12.0))
	player.velocity = Vector3.ZERO
	await _wait(1.0)
	_check("the plate holds the player (y %.2f)" % player.global_position.y, player.global_position.y > 4.4)

	# Pulling the main switch kills the lights and the live wire, then the emergency lights come on.
	var lever: Lever = _n("Interactive/MainSwitch")
	lever.switch_off()
	await _wait(0.3)
	var lamp: Lamp = _n("Lights/HallLamp0")
	_check("main switch cuts the power (water hurts: %s, wire live: %s, lamp on: %s)" % [water.is_hurting(), wire.live, lamp.on],
			not water.is_hurting() and not wire.live and not lamp.on)
	await _wait(6.0)
	var red: Lamp = _n("Lights/Emergency5")
	_check("emergency lights come on after the blackout", red.on)

	# The drain valve empties the hall and the sluice gate lifts.
	var valve: Valve = _n("Interactive/DrainValve")
	player.global_transform = Transform3D(Basis(), valve.global_position + Vector3(0, -0.85, 0.9))
	player.view.look_toward(valve.global_position, 0.0)
	await _wait(0.3)
	player.hands.using = valve
	valve.interact(player)
	await _wait(4.6)
	player.hands.using = null
	await _wait(20.0)
	_check("valve drains the hall (%.2f) and the gate lifts (%.2f)" % [water.get_drained(), gate.progress],
			water.get_drained() > 0.99 and gate.progress > 0.9)
	player.global_transform = Transform3D(Basis(), Vector3(0, 0.0, -32.0))
	await _wait(1.5)
	_check("the culvert floor carries the player (y %.2f)" % player.global_position.y, player.global_position.y > -0.6)


func _canal() -> void:
	Kit.carried_health = 70.0
	await _open("res://demo/chapter/02_canal.tscn")
	_check("health carries over between levels (%.0f)" % player.health.health, is_equal_approx(player.health.health, 70.0))
	player.health.restore()

	var lever: Lever = _n("Interactive/BridgeLever")
	var bridge: LiftBridge = _n("Machines/LiftBridge")
	_check("bridge starts raised and its lever locked", not bridge.is_lowered() and lever.locked)

	# Walking over the quay edge onto the ladder while looking down climbs down to the barge,
	# and the barge's side walkway leads to the wheelhouse door.
	player.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-7.6, 0.0, -38.0))
	player.velocity = Vector3.ZERO
	player.view.set_pitch(deg_to_rad(-60.0))
	await _wait(0.3)
	Input.action_press(&"move_forward")
	await _wait(3.0)
	Input.action_release(&"move_forward")
	_check("the ladder takes the player down onto the barge (y %.2f)" % player.global_position.y, player.global_position.y < -3.0 and player.global_position.y > -3.5)
	player.global_transform = Transform3D(Basis(), Vector3(-6.35, -3.3, -40.0))
	player.view.set_pitch(0.0)
	await _wait(0.3)
	Input.action_press(&"move_forward")
	await _wait(1.6)
	Input.action_release(&"move_forward")
	_check("the side walkway runs past the hold (z %.1f)" % player.global_position.z, player.global_position.z < -45.5)

	# The fuse from the barge goes into the box in the control house.
	var fuse: RigidBody3D = _n("Interactive/Fuse")
	_check("the fuse waits on the barge's shelf (y %.2f)" % fuse.global_position.y, fuse.global_position.y > -2.6)
	var socket: Node3D = _n("Interactive/BridgePower/Socket")
	fuse.global_position = socket.global_position
	fuse.linear_velocity = Vector3.ZERO
	await _wait(1.0)
	_check("the fuse unlocks the bridge lever", not lever.locked)
	lever.switch_on()
	await _wait(21.0)
	_check("the lever lowers the bridge", bridge.is_lowered())
	player.global_transform = Transform3D(Basis(), Vector3(0, 0.6, -70))
	player.velocity = Vector3.ZERO
	await _wait(1.0)
	_check("the deck carries the player across (y %.2f)" % player.global_position.y, absf(player.global_position.y) < 0.3)


func _station() -> void:
	await _open("res://demo/chapter/03_station.tscn")
	# The red barrel blows the boards out of the gate.
	var barrel: RigidBody3D = _n("Interactive/RedBarrel")
	barrel.global_position = Vector3(0, 0.6, 15.0)
	barrel.linear_velocity = Vector3.ZERO
	await _wait(0.5)
	Hit.deal(barrel, Hit.create(500.0, barrel.global_position, Vector3.UP, false, null))
	await _wait(1.0)
	var left := 0
	for i in 6:
		var b := level.get_node_or_null("Interactive/GateBoards%d" % i)
		if b and not b.is_queued_for_deletion() and b.is_inside_tree():
			left += 1
	_check("the explosion clears the boards (%d left)" % left, left == 0)

	# The crane lifts the container off the platform steps.
	var crane: Crane = _n("Machines/Crane")
	_n("Interactive/CraneLever").switch_on()
	await _wait(16.0)
	var load: Node3D = crane.get_node("Trolley/Hook/Load")
	_check("the crane moves the container aside (x %.1f)" % load.global_position.x, load.global_position.x > 9.0 and not crane.is_busy())

	# Stepping into the coach starts the ending: the train pulls away.
	var train: Mover = _n("Machines/Train")
	player.global_transform = Transform3D(Basis(), train.global_position + Vector3(6, 1.6, 0))
	player.velocity = Vector3.ZERO
	await _wait(6.0)
	_check("boarding sets the train moving (%.3f)" % train.progress, train.progress > 0.0)


func _open(path: String) -> void:
	if level:
		level.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	level = load(path).instantiate()
	add_child(level)
	player = Kit.player
	await _wait(2.0)
	_check("%s loads with the player on the floor" % path.get_file(), player != null and player.is_on_floor())


func _n(path: String) -> Node:
	var node := level.get_node_or_null(path)
	if node == null:
		push_error("missing node " + path)
	return node


func _wait(seconds: float) -> Signal:
	return get_tree().create_timer(seconds, true, true).timeout


func _check(what: String, ok: bool) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failures += 1
