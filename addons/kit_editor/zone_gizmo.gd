@tool
extends EditorNode3DGizmoPlugin
## Box outline and drag handles for zones: triggers, checkpoints, rooms and water.
## Width and depth grow evenly on both sides; height grows away from the origin.

const AXES := [Vector3.RIGHT, Vector3.BACK, Vector3.UP]
const NAMES := ["宽", "深", "高"]

var plugin: EditorPlugin
var _made := {}


func _init() -> void:
	create_handle_material(&"handles")


func _get_gizmo_name() -> String:
	return "Zone"


func _has_gizmo(node: Node3D) -> bool:
	return node is Zone


func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var zone := gizmo.get_node_3d() as Zone
	var box := AABB(_bottom(zone), zone.size)
	var lines := PackedVector3Array()
	for i in 12:
		var edge := box.get_endpoint(_EDGES[i * 2])
		lines.append(edge)
		lines.append(box.get_endpoint(_EDGES[i * 2 + 1]))
	gizmo.add_lines(lines, _line_material(zone, gizmo))
	var handles := PackedVector3Array()
	for axis in 3:
		handles.append(_handle_position(zone, axis))
	gizmo.add_handles(handles, get_material(&"handles", gizmo), [])


func _get_handle_name(_gizmo: EditorNode3DGizmo, id: int, _secondary: bool) -> String:
	return NAMES[id]


func _get_handle_value(gizmo: EditorNode3DGizmo, _id: int, _secondary: bool) -> Variant:
	return (gizmo.get_node_3d() as Zone).size


func _set_handle(gizmo: EditorNode3DGizmo, id: int, _secondary: bool, camera: Camera3D, point: Vector2) -> void:
	var zone := gizmo.get_node_3d() as Zone
	var to_local := zone.global_transform.affine_inverse()
	var ray_from := to_local * camera.project_ray_origin(point)
	var ray_to := to_local * (camera.project_ray_origin(point) + camera.project_ray_normal(point) * 4096.0)
	var start := Vector3.ZERO if id == 2 else Vector3(0, _handle_position(zone, id).y, 0)
	var direction: Vector3 = AXES[id] * (-1.0 if id == 2 and zone.hangs_down() else 1.0)
	var closest := Geometry3D.get_closest_points_between_segments(start, start + direction * 4096.0, ray_from, ray_to)
	var distance := maxf((closest[0] - start).dot(direction), 0.05)
	var size := zone.size
	size[id] = snappedf(distance * (1.0 if id == 2 else 2.0), 0.05)
	zone.size = size


func _commit_handle(gizmo: EditorNode3DGizmo, _id: int, _secondary: bool, restore: Variant, cancel: bool) -> void:
	var zone := gizmo.get_node_3d() as Zone
	if cancel:
		zone.size = restore
		return
	var undo := plugin.get_undo_redo()
	undo.create_action("调整区域大小")
	undo.add_do_property(zone, &"size", zone.size)
	undo.add_undo_property(zone, &"size", restore)
	undo.commit_action()


# The twelve edges of a box, as pairs of AABB corner numbers.
const _EDGES := [0, 1, 1, 3, 3, 2, 2, 0, 4, 5, 5, 7, 7, 6, 6, 4, 0, 4, 1, 5, 2, 6, 3, 7]


func _bottom(zone: Zone) -> Vector3:
	return Vector3(-zone.size.x * 0.5, -zone.size.y if zone.hangs_down() else 0.0, -zone.size.z * 0.5)


func _handle_position(zone: Zone, axis: int) -> Vector3:
	var middle_y := zone.size.y * (-0.5 if zone.hangs_down() else 0.5)
	match axis:
		0:
			return Vector3(zone.size.x * 0.5, middle_y, 0)
		1:
			return Vector3(0, middle_y, zone.size.z * 0.5)
	return Vector3(0, -zone.size.y if zone.hangs_down() else zone.size.y, 0)


# The outline takes the colour of the zone's own collision box, made solid.
func _line_material(zone: Zone, gizmo: EditorNode3DGizmo) -> StandardMaterial3D:
	var shape := zone.get_node_or_null(^"Shape") as CollisionShape3D
	var color := shape.debug_color if shape else Color.ORANGE
	color.a = 1.0
	var name := "lines_" + color.to_html(false)
	if not _made.has(name):
		create_material(name, color)
		_made[name] = true
	return get_material(name, gizmo)
