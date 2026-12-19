@tool
extends EditorPlugin
## Kit editor tools: the 输入输出 (inputs and outputs) panel, wire arrows in the 3D view, drop-downs for events and
## actions in the inspector, and zones drawn as see-through boxes with drag handles.

const Wiring := preload("res://addons/kit_editor/wiring.gd")
const WiringPanel := preload("res://addons/kit_editor/wiring_panel.gd")
const NamePicker := preload("res://addons/kit_editor/name_picker.gd")
const ZoneGizmo := preload("res://addons/kit_editor/zone_gizmo.gd")
const ZoneDisplay := preload("res://addons/kit_editor/zone_display.gd")
# Zone names are only written for zones this close to the camera, in metres.
const ZONE_LABEL_DISTANCE := 60.0

const LINE_COLOR := Color(0.45, 0.8, 1.0, 0.5)
const LIT_COLOR := Color(1.0, 0.78, 0.25)
const ARROW_SIZE := 9.0
const LABEL_SIZE := 13

var _panel: WiringPanel
var _inspector := LinkInspector.new()
var _gizmo := ZoneGizmo.new()
## The 区域 menu in the 3D toolbar.
var zone_display: ZoneDisplay


func _enter_tree() -> void:
	_panel = WiringPanel.new()
	_panel.name = "输入输出"
	_panel.plugin = self
	_panel.display_changed.connect(update_overlays)
	add_control_to_bottom_panel(_panel, "输入输出")
	add_inspector_plugin(_inspector)
	zone_display = ZoneDisplay.new()
	zone_display.changed.connect(_refresh_zones)
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, zone_display)
	EditorInterface.get_selection().selection_changed.connect(_refresh_zones)
	_gizmo.plugin = self
	add_node_3d_gizmo_plugin(_gizmo)
	set_force_draw_over_forwarding_enabled()
	scene_changed.connect(_on_scene_changed)
	resource_saved.connect(_on_resource_saved)
	get_tree().node_added.connect(_on_tree_changed)
	get_tree().node_removed.connect(_on_tree_changed)
	get_tree().node_renamed.connect(_on_tree_changed)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_tree_changed)
	get_tree().node_removed.disconnect(_on_tree_changed)
	get_tree().node_renamed.disconnect(_on_tree_changed)
	EditorInterface.get_selection().selection_changed.disconnect(_refresh_zones)
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, zone_display)
	zone_display.queue_free()
	remove_node_3d_gizmo_plugin(_gizmo)
	remove_inspector_plugin(_inspector)
	remove_control_from_bottom_panel(_panel)
	_panel.queue_free()


# Redraws every zone, after the 区域 menu or the selection changes.
func _refresh_zones() -> void:
	for zone in _zones():
		zone.update_gizmos()
	update_overlays()


func _zones() -> Array[Zone]:
	var found: Array[Zone] = []
	var root := EditorInterface.get_edited_scene_root()
	if root:
		_find_zones(root, found)
	return found


func _find_zones(node: Node, found: Array[Zone]) -> void:
	if node is Zone:
		found.append(node)
	for child in node.get_children():
		_find_zones(child, found)


func _on_scene_changed(_root: Node) -> void:
	_panel.refresh()


func _on_resource_saved(resource: Resource) -> void:
	if resource is Script:
		Wiring.clear_cache()
		_panel.refresh()


# Only changes inside the edited scene matter; the editor adds and removes its own nodes all the time.
func _on_tree_changed(node: Node) -> void:
	var root := EditorInterface.get_edited_scene_root()
	if root and (node == root or root.is_ancestor_of(node)):
		if node.owner == root and node.is_node_ready():
			_make_wires_unique.call_deferred(node)
		_panel.refresh()


# A copied node shares its wire resources with the original, so editing one would edit both.
# Each copy gets wires of its own.
func _make_wires_unique(node: Node) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var root := EditorInterface.get_edited_scene_root()
	var used := {}
	for wire in Wiring.collect(root):
		if wire.source != node:
			used[wire.link] = true
	for property in Wiring.wire_lists(node):
		var list: Array = node.get(property)
		var shared := false
		for link in list:
			shared = shared or used.has(link)
		if shared:
			var copy := list.duplicate()
			for i in copy.size():
				if copy[i] != null:
					copy[i] = copy[i].duplicate()
			node.set(property, copy)


func _forward_3d_force_draw_over_viewport(overlay: Control) -> void:
	var camera := _camera_for(overlay)
	if camera == null:
		return
	var font := overlay.get_theme_default_font()
	var bends := {}
	var labels: Array = [] # [where, words, color], drawn last so none hides under a line
	_add_zone_labels(camera, labels)
	for entry in _panel.wires_to_draw():
		var wire: Wiring.Wire = entry[0]
		var lit: bool = entry[1]
		var target := wire.target()
		var color := LIT_COLOR if lit else LINE_COLOR
		if wire.problem() != "":
			color = overlay.get_theme_color(&"error_color", &"Editor")
		var words := _words(wire, target)
		if wire.source is Node3D and target is Node3D:
			# Several wires between the same two nodes bend apart so each stays readable.
			var pair := [wire.source, target]
			bends[pair] = bends.get(pair, -1) + 1
			var middle: Variant = _draw_wire(overlay, camera, _anchor(wire.source), _anchor(target), color, lit, bends[pair])
			if lit and middle != null:
				labels.append([middle, words, color])
		elif lit and (wire.source is Node3D or target is Node3D):
			# One end is not in the 3D world, like a sequence: name it beside the end that is.
			var end: Node3D = wire.source if wire.source is Node3D else target
			if not camera.is_position_behind(_anchor(end)):
				var at := camera.unproject_position(_anchor(end))
				labels.append([at + Vector2(14, -14), words, color])
	# Labels that would cover each other are moved apart, top to bottom.
	var taken: Array[Rect2] = []
	for label in labels:
		var box := _label_box(label[0], label[1], font)
		var moved := true
		while moved:
			moved = false
			for other in taken:
				if box.intersects(other):
					box.position.y = other.end.y + 3.0
					moved = true
		taken.append(box)
		_draw_label(overlay, box, label[1], label[2], font)


# At the 盒子和说明文字 level, each zone is named above its box, with what its wires do.
func _add_zone_labels(camera: Camera3D, labels: Array) -> void:
	var selected := EditorInterface.get_selection().get_selected_nodes()
	var wires := {}
	for wire in _panel.all_wires():
		wires.get_or_add(wire.source, []).append(wire)
	for zone in _zones():
		if zone_display.level_for(zone, zone in selected) < ZoneDisplay.Level.LABELS:
			continue
		var top: Vector3 = zone.global_transform * Vector3(0, 0.0 if zone.hangs_down() else zone.size.y, 0)
		if camera.is_position_behind(top) or camera.global_position.distance_to(top) > ZONE_LABEL_DISTANCE:
			continue
		var words := "%s：%s" % [zone.get_kind_name(), zone.name]
		var said: Array = wires.get(zone, [])
		for i in mini(said.size(), 2):
			words += "，" + _words(said[i], said[i].target())
		if said.size() > 2:
			words += "，还有 %d 条" % (said.size() - 2)
		var color := zone.get_editor_color().lightened(0.2)
		# A zone behind a wall still gets its name, faded, so it does not crowd the room in view.
		if zone not in selected and _hidden_from(camera, top):
			color.a = 0.35
		labels.append([camera.unproject_position(top) + Vector2(0, -12), words, color])


func _hidden_from(camera: Camera3D, point: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.position.distance_to(point) > 0.5


# Where a wire starts or ends on a node: the middle of its box, or its origin.
func _anchor(node: Node3D) -> Vector3:
	var shape := node.get_node_or_null(^"Shape") as Node3D
	return shape.global_position if shape else node.global_position


func _words(wire: Wiring.Wire, target: Node) -> String:
	var action := Wiring.label(target, wire.link.input) if wire.link.input != &"" else "？"
	var event := Wiring.label(wire.event_node(), wire.event()) if wire.link is Output else "%s 执行到这一步" % wire.source.name
	var target_name: String = target.name if target and not target is Node3D else ""
	var delay := "，%s 秒后" % snappedf(wire.link.delay, 0.01) if wire.link.delay > 0.0 else ""
	if not wire.source is Node3D and target is Node3D:
		return "%s%s：%s" % [event, delay, action]
	return "%s%s → %s%s" % [event, delay, (target_name + " ") if target_name else "", action]


# Draws a curved arrow and returns the screen point halfway along it, or null when not drawn.
func _draw_wire(overlay: Control, camera: Camera3D, from: Vector3, to: Vector3, color: Color,
		lit: bool, bend_index: int) -> Variant:
	if camera.is_position_behind(from) or camera.is_position_behind(to):
		return null
	var a := camera.unproject_position(from)
	var b := camera.unproject_position(to)
	var length := a.distance_to(b)
	if length < 4.0:
		return null
	var side := (b - a).orthogonal().normalized()
	var bend := side * length * (0.15 + 0.12 * bend_index)
	var control := (a + b) * 0.5 + bend
	var points := PackedVector2Array()
	for i in 21:
		var t := i / 20.0
		points.append(a.lerp(control, t).lerp(control.lerp(b, t), t))
	overlay.draw_polyline(points, color, 2.5 if lit else 1.5, true)
	overlay.draw_circle(a, 3.5 if lit else 2.5, color)
	var tip := points[20]
	var back := (points[18] - tip).normalized() * ARROW_SIZE
	overlay.draw_colored_polygon(PackedVector2Array([tip, tip + back + back.orthogonal() * 0.55,
			tip + back - back.orthogonal() * 0.55]), color)
	return points[10]


func _label_box(at: Vector2, words: String, font: Font) -> Rect2:
	var text_size := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE)
	return Rect2(at - text_size * 0.5 - Vector2(6, 3), text_size + Vector2(12, 6))


func _draw_label(overlay: Control, box: Rect2, words: String, color: Color, font: Font) -> void:
	overlay.draw_rect(box, Color(0.08, 0.09, 0.11, 0.85 * color.a))
	overlay.draw_rect(box, color, false, 1.0)
	overlay.draw_string(font, Vector2(box.position.x + 6, box.position.y + 3 + font.get_ascent(LABEL_SIZE)),
			words, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, Color(0.95, 0.95, 0.95, color.a))


# The camera of the 3D view this overlay belongs to; there can be up to four.
func _camera_for(overlay: Control) -> Camera3D:
	for i in 4:
		var viewport := EditorInterface.get_editor_viewport_3d(i)
		if viewport and overlay.get_parent().is_ancestor_of(viewport):
			return viewport.get_camera_3d()
	return null


## Shows events and actions of wires as drop-downs in the inspector.
class LinkInspector:
	extends EditorInspectorPlugin

	func _can_handle(object: Object) -> bool:
		return object is Link

	func _parse_property(_object: Object, _type: Variant.Type, name: String, _hint: PropertyHint,
			_hint_string: String, _usage: int, _wide: bool) -> bool:
		if name == "event" or name == "input":
			add_property_editor(name, NamePicker.new())
			return true
		return false
