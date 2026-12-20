extends Node
# Plays the four chapter levels by script and checks each puzzle still works.
# Run it from the project folder:  godot --headless --path . res://tests/chapter_test.tscn
# The exit code is the number of failed checks.

var level: Node3D
var player: Player
var failures := 0


func _ready() -> void:
	await _pump_hall()
	await _workshop()
	await _apartments()
	await _freight_yard()
	print("TEST DONE, %d failure(s)" % failures)
	get_tree().quit(failures)


func _pump_hall() -> void:
	await _open("res://demo/chapter/01_pump_hall.tscn")
	var water: Water = _n("Machines/Water")
	var lever: Lever = _n("Interactive/PowerLever")
	var valve: Valve = _n("Interactive/DrainValve")
	var gate: Door = _n("Machines/DrainGate")

	# The live water hurts; the power lever makes it safe and frees the valve.
	player.global_position = Vector3(5, -1.6, -5)
	await _wait(1.0)
	_check("live water hurts the player (health %.0f)" % player.health.health, player.health.health < 100.0)
	player.health.restore()
	lever.switch_off()
	await _wait(0.3)
	_check("power lever makes the water safe and frees the valve", not water.is_hurting() and not valve.locked)
	var crate: RigidBody3D = _n("Props/Crate1")
	crate.global_position = Vector3(-4, 0.5, -5)
	await _wait(4.0)
	_check("crate floats in the basin (y %.2f)" % crate.global_position.y, absf(crate.global_position.y + 0.65) < 0.4)

	# Turning the valve drains the basin, which opens the drain gate.
	player.global_position = valve.global_position + Vector3(0, -0.85, -1.0)
	player.view.look_toward(valve.global_position, 0.0)
	await _wait(0.3)
	player.hands.using = valve
	valve.interact(player)
	await _wait(2.6)
	player.hands.using = null
	await _wait(10.0)
	_check("valve drains the basin (%.2f) and opens the gate (%.2f)" % [water.get_drained(), gate.get_open_amount()],
			water.get_drained() > 0.99 and gate.get_open_amount() > 0.5)


func _workshop() -> void:
	# The health left at the end of a level comes along to the next one.
	Kit.carried_health = 55.0
	await _open("res://demo/chapter/02_workshop.tscn")
	_check("health carries over between levels (%.0f)" % player.health.health, is_equal_approx(player.health.health, 55.0))
	player.health.restore()

	var box: RigidBody3D = _n("Props/Box1")
	var start_z := box.global_position.z
	await _wait(3.0)
	_check("conveyor carries a box (%.2f m)" % (start_z - box.global_position.z), start_z - box.global_position.z > 1.0)

	var press: Crusher = _n("Machines/Press/Press")
	var post: RigidBody3D = _n("Props/Post1")
	post.global_transform = Transform3D(Basis(), Vector3(5, 0.9, -12))
	post.linear_velocity = Vector3.ZERO
	await _wait(6.0)
	var head: Node3D = press.get_node("Head")
	_check("a post jams the press, low enough to crawl under (head at %.2f)" % head.global_position.y,
			press.is_jammed and head.global_position.y > 1.2)

	var fan: Fan = _n("Machines/Fan")
	_n("Interactive/FanLever").switch_off()
	await _wait(0.5)
	var conveyor: Conveyor = _n("Machines/Conveyor1")
	_check("fan lever stops the fan and the conveyors", not fan.running and not conveyor.running)


func _apartments() -> void:
	await _open("res://demo/chapter/03_apartments.tscn")
	var socket: ItemSocket = _n("Interactive/BreakerBox/Socket")
	var fuse: RigidBody3D = _n("Props/Fuse")
	var button: PushButton = _n("Interactive/Lift/Button")
	_check("lift button is dead before the power is on", button.locked)
	fuse.global_position = socket.global_position + Vector3(-0.15, 0.1, 0)
	fuse.linear_velocity = Vector3.ZERO
	await _wait(1.0)
	var light: Lamp = _n("Lights/LobbyLight1")
	_check("fuse goes into the breaker box and turns the power on", socket.item == fuse and light.on and not button.locked)

	var lift: Mover = _n("Interactive/Lift")
	player.global_position = lift.global_position + Vector3(0, 0.1, 0.2)
	await _wait(0.5)
	button.press()
	await _wait(7.5)
	_check("lift carries the player upstairs (y %.2f)" % player.global_position.y, player.global_position.y > 3.8)

	var runner: Node3D = _n("Cast/Runner")
	player.global_position = Vector3(3.0, 4.1, -6.7)
	await _wait(4.0)
	_check("someone runs past and is gone", not runner.visible)


func _freight_yard() -> void:
	await _open("res://demo/chapter/04_freight_yard.tscn")
	var load: Node3D = _n("Machines/Crane/Trolley/Hook/Load")
	var start := load.global_position
	_n("Machines/CraneLever").switch_on()
	await _wait(15.0)
	var moved := load.global_position - start
	_check("crane lifts the container aside and sets it down (moved %.1f, height %.2f)" % [moved.x, moved.y],
			moved.x > 4.5 and absf(moved.y) < 0.05)

	var barrel: RigidBody3D = _n("Props/FuelBarrel1")
	barrel.global_position = Vector3(0, 0.6, -28.6)
	barrel.linear_velocity = Vector3.ZERO
	var boards := [_n("Interactive/GateBoards1"), _n("Interactive/GateBoards2")]
	Hit.deal(boards[0], Hit.create(100.0, boards[0].global_position))
	await _wait(0.2)
	_check("the gate boards shrug off a plain hit", is_instance_valid(boards[0]))
	_n("Props/FuelBarrel1/Explosive").explode()
	await _wait(1.0)
	_check("a fuel barrel blows the gate open", not is_instance_valid(boards[0]) and not is_instance_valid(boards[1]))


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
