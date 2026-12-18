class_name Shatter
## 把一个盒子大小的东西打碎成碎片。可破坏物（Breakable）会用到它，一般不需要直接调用。

## 碎成什么样子。
enum Pieces {
	CHUNKS, ## 碎成大小不一的块，比如水泥和金属。
	SHARDS, ## 碎成和原来一样薄的碎片，比如玻璃。
	BOARDS, ## 碎成木板，比如木箱。
	PLANKS, ## 每块横着的木板断成两三截，比如钉在门洞上的木板。
}


## Breaks a box of `size`, centered at `xform`, into loose pieces.
## Pieces fly away from `push_from` when it is given.
static func box(xform: Transform3D, size: Vector3, surface: Surface, pieces: Pieces,
		base_velocity := Vector3.ZERO, push_from := Vector3.INF) -> void:
	match pieces:
		Pieces.BOARDS:
			_boards(xform, size, surface, base_velocity, push_from)
		Pieces.PLANKS:
			_planks(xform, size, surface, push_from)
		_:
			_grid(xform, size, surface, pieces == Pieces.SHARDS, base_velocity, push_from)


static func _grid(xform: Transform3D, size: Vector3, surface: Surface, shards: bool,
		base_velocity: Vector3, push_from: Vector3) -> void:
	var grid := Vector3i(
		clampi(roundi(size.x / surface.piece_size), 1, 6),
		clampi(roundi(size.y / surface.piece_size), 1, 6),
		1 if shards else clampi(roundi(size.z / surface.piece_size), 1, 6))
	var piece := size / Vector3(grid)
	for ix in grid.x:
		for iy in grid.y:
			for iz in grid.z:
				var local := (Vector3(ix, iy, iz) + Vector3.ONE * 0.5) * piece - size * 0.5
				var piece_size := piece * Vector3(randf_range(0.6, 1.0), randf_range(0.6, 1.0), randf_range(0.6, 1.0))
				if shards:
					piece_size.z = size.z
				var at := xform * local
				var velocity := base_velocity + Vector3(randf_range(-1, 1), randf_range(0, 1.5), randf_range(-1, 1))
				_spawn(surface, Transform3D(xform.basis, at), piece_size, velocity, push_from)


# A crate falls apart into the boards it was nailed from.
static func _boards(xform: Transform3D, size: Vector3, surface: Surface, base_velocity: Vector3,
		push_from: Vector3) -> void:
	const THICK := 0.05
	var half := size * 0.5
	for a in 3:
		var b := (a + 1) % 3
		var c := (a + 2) % 3
		var count := clampi(roundi(size[b] / 0.22), 2, 4)
		for side: float in [-1.0, 1.0]:
			for i in count:
				var local := Vector3.ZERO
				local[a] = side * (half[a] - THICK * 0.5)
				local[b] = -half[b] + THICK + (i + 0.5) * (size[b] - THICK * 2.0) / count
				var board := Vector3.ZERO
				board[a] = THICK
				board[b] = (size[b] - THICK * 2.0) / count * 0.92
				board[c] = size[c] - THICK * 2.0
				# Some boards snap in two.
				var parts := 2 if randf() < 0.4 else 1
				for k in parts:
					var part := board
					var part_local := local
					if parts == 2:
						part[c] = board[c] * 0.48
						part_local[c] = (k - 0.5) * board[c] * 0.5
					var at := xform * part_local
					var outward := xform.basis * part_local.normalized()
					var velocity := base_velocity + outward * randf_range(0.5, 1.5) + Vector3.UP * randf_range(0.0, 1.0)
					_spawn(surface, Transform3D(xform.basis, at), part, velocity, push_from)


static func _planks(xform: Transform3D, size: Vector3, surface: Surface, push_from: Vector3) -> void:
	var count := maxi(1, roundi(size.y / 0.22))
	var height := size.y / count
	for i in count:
		var parts := randi_range(2, 3)
		var y := -size.y * 0.5 + height * (i + 0.5)
		var length := size.x / parts
		for k in parts:
			var at := xform * Vector3(-size.x * 0.5 + length * (k + 0.5), y, 0)
			var velocity := Vector3(randf_range(-0.5, 0.5), randf_range(0.0, 1.0), randf_range(-0.5, 0.5))
			_spawn(surface, Transform3D(xform.basis, at), Vector3(length * 0.95, height * 0.85, size.z), velocity, push_from)


static func _spawn(surface: Surface, xform: Transform3D, size: Vector3, velocity: Vector3, push_from: Vector3) -> void:
	if push_from != Vector3.INF:
		velocity += (xform.origin - push_from).normalized() * randf_range(1.0, 3.0)
	Kit.spawn_debris(surface.random_debris(), xform, size, velocity, surface)
