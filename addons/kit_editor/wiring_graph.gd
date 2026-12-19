@tool
extends VBoxContainer
## The graph view of the 输入输出 panel: the same wires as the table, drawn as blocks and lines.
##
## Each node taking part in a wire is a block. Its actions (inputs) are on the left and its
## events (outputs) on the right. Dragging from an event to an action adds a wire, dragging a
## line off an action removes it. The wires still live on the nodes in the scene, so the table,
## the 3D arrows and this graph always show the same thing.
##
## Where each block sits is kept on its scene node as hidden metadata, so the layout is saved
## with the scene and no separate graph file is needed.

const Wiring := preload("res://addons/kit_editor/wiring.gd")

## Metadata on a scene node: where its block sits in the graph.
const POSITION_META := &"_io_graph_position"
const COLUMN_WIDTH := 320.0
const ROW_GAP := 40.0
# Leaves room for the graph's own toolbar in the top left corner.
const LAYOUT_ORIGIN := Vector2(40, 70)
const EVENT_COLOR := Color(1.0, 0.72, 0.25)
const INPUT_COLOR := Color(0.45, 0.72, 1.0)

## Set by the panel. Adding, changing and removing wires goes through it, with undo.
var panel: Control

var _graph: GraphEdit
var _labels: Control
var _strip: HBoxContainer
var _strip_text: Label
var _delay: SpinBox
var _once: CheckBox
var _parameter: LineEdit
# Block name -> scene node, and scene node -> block.
var _nodes := {}
var _blocks := {}
# Per block: the event names behind its right ports and the action names behind its left ports.
var _events := {}
var _inputs := {}
# Wires drawn in the graph, keyed by "from|port|to|port".
var _lines := {}
var _selected: Wiring.Wire
var _syncing := false


func _ready() -> void:
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(holder)

	_graph = GraphEdit.new()
	_graph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_graph.right_disconnects = true
	_graph.show_arrange_button = false
	_graph.minimap_enabled = false
	_graph.connection_lines_thickness = 3.0
	_graph.connection_request.connect(_on_connection_request)
	_graph.disconnection_request.connect(_on_disconnection_request)
	_graph.node_selected.connect(_on_block_selected)
	_graph.end_node_move.connect(_on_blocks_moved)
	_graph.delete_nodes_request.connect(_on_delete_request)
	_graph.gui_input.connect(_on_graph_input)
	_graph.scroll_offset_changed.connect(func(_offset: Vector2) -> void: _labels.queue_redraw())
	_graph.set_drag_forwarding(Callable(), _can_drop, _drop)
	holder.add_child(_graph)

	var tools := _graph.get_menu_hbox()
	var arrange := Button.new()
	arrange.text = "自动排布"
	arrange.tooltip_text = "按连线的先后从左到右重新摆放所有方块。"
	arrange.flat = true
	arrange.pressed.connect(arrange_all)
	tools.add_child(arrange)
	var add := Button.new()
	add.text = "加入选中的节点"
	add.tooltip_text = "把场景里选中的节点放进图里，没有连线的也行。也可以直接从场景面板把节点拖进来。"
	add.flat = true
	add.pressed.connect(_add_selected)
	tools.add_child(add)

	# Delay and "only once" written on the lines, drawn over the graph.
	_labels = Control.new()
	_labels.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_labels.draw.connect(_draw_labels)
	holder.add_child(_labels)

	# The settings of the clicked line.
	_strip = HBoxContainer.new()
	_strip.visible = false
	add_child(_strip)
	_strip_text = Label.new()
	_strip_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strip_text.clip_text = true
	_strip.add_child(_strip_text)
	_strip.add_child(_caption("参数"))
	_parameter = LineEdit.new()
	_parameter.custom_minimum_size.x = 140
	_parameter.placeholder_text = "留空转交事件的值"
	_parameter.text_submitted.connect(func(text: String) -> void: _edit(&"parameter", text.strip_edges()))
	_parameter.focus_exited.connect(func() -> void: _edit(&"parameter", _parameter.text.strip_edges()))
	_strip.add_child(_parameter)
	_strip.add_child(_caption("延时"))
	_delay = SpinBox.new()
	_delay.max_value = 600.0
	_delay.step = 0.05
	_delay.suffix = "秒"
	_delay.value_changed.connect(func(value: float) -> void: _edit(&"delay", value))
	_strip.add_child(_delay)
	_once = CheckBox.new()
	_once.text = "只触发一次"
	_once.toggled.connect(func(on: bool) -> void: _edit(&"once", on))
	_strip.add_child(_once)
	var remove := Button.new()
	remove.text = "删掉这条连线"
	remove.pressed.connect(func() -> void:
		if _selected:
			panel.remove_wire(_selected)
			_select_wire(null))
	_strip.add_child(remove)

	EditorInterface.get_selection().selection_changed.connect(_sync_selection)


## Redraws the graph for these wires. Blocks keep their places; new ones are laid out.
func show_wires(wires: Array, extra_nodes: Array, with_pinned := true) -> void:
	var root := EditorInterface.get_edited_scene_root()
	var keep := _wire_key(_selected) if _selected else ""
	_selected = null
	_graph.clear_connections()
	for block in _blocks.values():
		_graph.remove_child(block)
		block.queue_free()
	_nodes.clear()
	_blocks.clear()
	_events.clear()
	_inputs.clear()
	_lines.clear()
	if root == null:
		_select_wire(null)
		return

	# Every node taking part, in scene order: senders, targets, and pinned or dropped-in nodes.
	var members: Array[Node] = []
	for wire: Wiring.Wire in wires:
		for node: Node in [wire.source, wire.target()]:
			if node and not members.has(node):
				members.append(node)
	for node: Node in extra_nodes:
		if is_instance_valid(node) and not members.has(node):
			members.append(node)
	if with_pinned:
		for node in _pinned(root):
			if not members.has(node):
				members.append(node)

	# The ports each block needs: everything it offers, plus any name a wire uses that it lacks.
	var wanted_events := {}
	var wanted_inputs := {}
	for wire: Wiring.Wire in wires:
		_add_name(wanted_events, wire.source, wire.event() if wire.link is Output else &"")
		if wire.target():
			_add_name(wanted_inputs, wire.target(), wire.link.input)

	var fresh: Array[Node] = []
	for node in members:
		var block := _make_block(node, wanted_events.get(node, []), wanted_inputs.get(node, []))
		if node.has_meta(POSITION_META):
			block.position_offset = node.get_meta(POSITION_META)
		else:
			fresh.append(node)

	for wire: Wiring.Wire in wires:
		var target := wire.target()
		if target == null or wire.link.input == &"":
			continue
		var from: StringName = _blocks[wire.source].name
		var to: StringName = _blocks[target].name
		var from_port: int = _events[from].find(wire.event() if wire.link is Output else &"")
		var to_port: int = _inputs[to].find(wire.link.input)
		if from_port < 0 or to_port < 0:
			continue
		_graph.connect_node(from, from_port, to, to_port)
		var key := "%s|%d|%s|%d" % [from, from_port, to, to_port]
		if not _lines.has(key):
			_lines[key] = []
		_lines[key].append(wire)
		if _wire_key(wire) == keep:
			_selected = wire

	if not fresh.is_empty():
		_layout(fresh, wires, members.size() == fresh.size())
	_sync_selection()
	_select_wire(_selected)


## Lays every block out again from left to right, following the wires. Can be undone.
func arrange_all() -> void:
	var nodes: Array[Node] = []
	for node in _blocks:
		nodes.append(node)
	var undo: EditorUndoRedoManager = panel.plugin.get_undo_redo()
	undo.create_action("自动排布输入输出图", UndoRedo.MERGE_DISABLE, EditorInterface.get_edited_scene_root())
	for node in nodes:
		undo.add_undo_method(self, &"_restore_position", node, _position_of(node))
	_layout(nodes, panel.all_wires(), true)
	for node in nodes:
		undo.add_do_method(node, &"set_meta", POSITION_META, node.get_meta(POSITION_META))
	undo.add_do_method(panel, &"refresh")
	undo.add_undo_method(panel, &"refresh")
	undo.commit_action(false)


func _position_of(node: Node) -> Variant:
	return node.get_meta(POSITION_META) if node.has_meta(POSITION_META) else null


func _restore_position(node: Node, position: Variant) -> void:
	if position == null:
		node.remove_meta(POSITION_META)
	else:
		node.set_meta(POSITION_META, position)


func _make_block(node: Node, wanted_events: Array, wanted_inputs: Array) -> GraphNode:
	var block := GraphNode.new()
	block.name = "n%d" % node.get_instance_id()
	block.title = node.name
	block.tooltip_text = String(EditorInterface.get_edited_scene_root().get_path_to(node))
	block.resizable = false

	var events: Array[StringName] = []
	var lists := Wiring.wire_lists(node)
	if not lists.is_empty():
		var list: Array = node.get(lists[0])
		if list.get_typed_script() == Output:
			var listened := Wiring.event_source(node)
			if listened:
				events = Wiring.events_of(listened)
		else:
			events = [&""]          # A sequence step's links run when the step is reached.
	for name: StringName in wanted_events:
		if not events.has(name):
			events.append(name)
	var inputs: Array[StringName] = Wiring.inputs_of(node)
	for name: StringName in wanted_inputs:
		if not inputs.has(name):
			inputs.append(name)

	var listened_node := Wiring.event_source(node)
	for row in maxi(maxi(events.size(), inputs.size()), 1):
		var line := HBoxContainer.new()
		line.add_theme_constant_override(&"separation", 24)
		var left := Label.new()
		var right := Label.new()
		right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var has_input := row < inputs.size()
		var has_event := row < events.size()
		if has_input:
			left.text = Wiring.label(node, inputs[row])
			left.tooltip_text = String(inputs[row])
		if has_event:
			right.text = "执行到这一步时" if events[row] == &"" else Wiring.label(listened_node, events[row])
			right.tooltip_text = String(events[row])
		line.add_child(left)
		line.add_child(right)
		block.add_child(line)
		var bad_input := has_input and not node.has_method(inputs[row])
		var bad_event := has_event and events[row] != &"" and listened_node and not listened_node.has_signal(events[row])
		block.set_slot(row, has_input, 0, _error_color() if bad_input else INPUT_COLOR,
				has_event, 0, _error_color() if bad_event else EVENT_COLOR)
		if bad_input:
			left.modulate = _error_color()
		if bad_event:
			right.modulate = _error_color()

	var icon := TextureRect.new()
	icon.texture = panel.icon_of(node)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	block.get_titlebar_hbox().add_child(icon)
	block.get_titlebar_hbox().move_child(icon, 0)

	_graph.add_child(block)
	_nodes[block.name] = node
	_blocks[node] = block
	_events[block.name] = events
	_inputs[block.name] = inputs
	block.position_offset_changed.connect(_labels.queue_redraw)
	return block


# Columns by how far along the chain of wires a node is; rows in scene order.
func _layout(nodes: Array[Node], wires: Array, everything: bool) -> void:
	var depth := {}
	for node in _blocks:
		depth[node] = 0
	for pass_index in _blocks.size():
		var moved := false
		for wire: Wiring.Wire in wires:
			var target := wire.target()
			if target and depth.has(wire.source) and depth.has(target) and target != wire.source:
				if depth[target] < depth[wire.source] + 1 and depth[wire.source] + 1 < _blocks.size():
					depth[target] = depth[wire.source] + 1
					moved = true
		if not moved:
			break
	var start := LAYOUT_ORIGIN
	if not everything:
		# New blocks go below what is already placed.
		for node in _blocks:
			if not nodes.has(node):
				var block: GraphNode = _blocks[node]
				start.y = maxf(start.y, block.position_offset.y + block.get_combined_minimum_size().y + ROW_GAP * 2.0)
	var column_y := {}
	for node in nodes:
		var column: int = depth.get(node, 0)
		var block: GraphNode = _blocks[node]
		var y: float = column_y.get(column, start.y)
		var at := Vector2(start.x + column * COLUMN_WIDTH, y)
		block.position_offset = at
		node.set_meta(POSITION_META, at)
		column_y[column] = y + block.get_combined_minimum_size().y + ROW_GAP
	_labels.queue_redraw()


func _on_connection_request(from: StringName, from_port: int, to: StringName, to_port: int) -> void:
	var source: Node = _nodes[from]
	var target: Node = _nodes[to]
	panel.add_wire(source, target, _events[from][from_port], _inputs[to][to_port])


func _on_disconnection_request(from: StringName, from_port: int, to: StringName, to_port: int) -> void:
	var key := "%s|%d|%s|%d" % [from, from_port, to, to_port]
	if _lines.has(key):
		panel.remove_wires(_lines[key])


func _on_block_selected(block: Node) -> void:
	if _syncing or not _nodes.has(block.name):
		return
	var node: Node = _nodes[block.name]
	var selection := EditorInterface.get_selection()
	if not selection.get_selected_nodes().has(node):
		selection.clear()
		selection.add_node(node)


# Mirrors the scene selection onto the blocks.
func _sync_selection() -> void:
	if not is_inside_tree():
		return
	_syncing = true
	var selected := EditorInterface.get_selection().get_selected_nodes()
	for node in _blocks:
		_blocks[node].selected = selected.has(node)
	_syncing = false
	_labels.queue_redraw()


func _on_blocks_moved() -> void:
	var undo: EditorUndoRedoManager = panel.plugin.get_undo_redo()
	var moved := false
	for node in _blocks:
		var block: GraphNode = _blocks[node]
		var old: Variant = _position_of(node)
		if old == null or old != block.position_offset:
			if not moved:
				undo.create_action("移动输入输出图里的方块", UndoRedo.MERGE_DISABLE, EditorInterface.get_edited_scene_root())
				moved = true
			undo.add_do_method(node, &"set_meta", POSITION_META, block.position_offset)
			undo.add_undo_method(self, &"_restore_position", node, old)
	if moved:
		undo.add_undo_method(panel, &"refresh")
		undo.commit_action()


# Delete takes a block out of the graph. Blocks that still have wires stay, because the wires are real.
func _on_delete_request(names: Array) -> void:
	var undo: EditorUndoRedoManager = panel.plugin.get_undo_redo()
	undo.create_action("从输入输出图里拿掉方块", UndoRedo.MERGE_DISABLE, EditorInterface.get_edited_scene_root())
	for name in names:
		var node: Node = _nodes.get(name)
		if node and node.has_meta(POSITION_META):
			undo.add_do_method(node, &"remove_meta", POSITION_META)
			undo.add_undo_method(node, &"set_meta", POSITION_META, node.get_meta(POSITION_META))
	undo.add_do_method(panel, &"refresh")
	undo.add_undo_method(panel, &"refresh")
	undo.commit_action()


# Clicking near a line picks its wire, so its settings show in the strip below the graph.
func _on_graph_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var hit := _graph.get_closest_connection_at_point(click.position, 8.0)
		if hit.is_empty():
			_select_wire(null)
		else:
			var key := "%s|%d|%s|%d" % [hit.from_node, hit.from_port, hit.to_node, hit.to_port]
			if _lines.has(key):
				_select_wire(_lines[key][0])


func _select_wire(wire: Wiring.Wire) -> void:
	_selected = wire
	_strip.visible = wire != null
	if wire:
		var target := wire.target()
		_syncing = true
		_strip_text.text = "%s %s → %s %s" % [wire.source.name,
				"执行到这一步时" if wire.event() == &"" else Wiring.label(wire.event_node(), wire.event()),
				target.name, Wiring.label(target, wire.link.input)]
		_parameter.text = wire.link.parameter
		_delay.set_value_no_signal(wire.link.delay)
		_once.set_pressed_no_signal(wire.link.once if wire.link is Output else false)
		_once.disabled = not wire.link is Output
		_syncing = false
	_labels.queue_redraw()


func _edit(property: StringName, value: Variant) -> void:
	if _selected and not _syncing and is_instance_valid(_selected.source):
		panel.change_link(_selected.link, property, value)
		_labels.queue_redraw()


# Writes the delay and "only once" on each line, and marks the picked line.
func _draw_labels() -> void:
	var font := get_theme_font(&"font", &"Label")
	var size := get_theme_font_size(&"font_size", &"Label") - 2
	var zoom := _graph.zoom
	for key: String in _lines:
		var parts := key.split("|")
		var from: GraphNode = _graph.get_node_or_null(NodePath(parts[0]))
		var to: GraphNode = _graph.get_node_or_null(NodePath(parts[2]))
		if from == null or to == null:
			continue
		var a := from.position + from.get_output_port_position(int(parts[1])) * zoom
		var b := to.position + to.get_input_port_position(int(parts[3])) * zoom
		var points := _graph.get_connection_line(a, b)
		if points.is_empty():
			continue
		var wires: Array = _lines[key]
		if wires.has(_selected):
			_labels.draw_polyline(points, Color(1, 1, 1, 0.9), 2.0, true)
		var notes := PackedStringArray()
		for wire: Wiring.Wire in wires:
			var note := PackedStringArray()
			if wire.link.delay > 0.0:
				note.append("%s 秒后" % String.num(wire.link.delay, 2))
			if wire.link is Output and wire.link.once:
				note.append("只一次")
			if wire.link.parameter != "":
				note.append("参数 %s" % wire.link.parameter)
			if not note.is_empty():
				notes.append("，".join(note))
		if notes.is_empty():
			continue
		var text := "；".join(notes)
		var mid := points[points.size() / 2]
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var box := Rect2(mid - Vector2(width * 0.5 + 6, size * 0.5 + 4), Vector2(width + 12, size + 8))
		_labels.draw_rect(box, Color(0.1, 0.1, 0.12, 0.85))
		_labels.draw_string(font, box.position + Vector2(6, size + 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, EVENT_COLOR)


func _add_selected() -> void:
	_pin(EditorInterface.get_selection().get_selected_nodes())


func _can_drop(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type") == "nodes"


func _drop(at: Vector2, data: Variant) -> void:
	var nodes: Array[Node] = []
	for path in data.get("nodes", []):
		var node := get_tree().root.get_node_or_null(path)
		if node:
			nodes.append(node)
	_pin(nodes, (at + _graph.scroll_offset) / _graph.zoom)


# Puts nodes into the graph by giving them a place, so they show even without wires.
func _pin(nodes: Array, at: Variant = null) -> void:
	var root := EditorInterface.get_edited_scene_root()
	var undo: EditorUndoRedoManager = panel.plugin.get_undo_redo()
	undo.create_action("把节点放进输入输出图", UndoRedo.MERGE_DISABLE, root)
	var offset := Vector2.ZERO
	for node: Node in nodes:
		if node == root or node.has_meta(POSITION_META) and at == null:
			continue
		var place: Vector2 = (at + offset) if at != null else _free_spot() + offset
		undo.add_do_method(node, &"set_meta", POSITION_META, place)
		undo.add_undo_method(self, &"_restore_position", node, _position_of(node))
		offset += Vector2(40, 40)
	undo.add_do_method(panel, &"refresh")
	undo.add_undo_method(panel, &"refresh")
	undo.commit_action()


func _free_spot() -> Vector2:
	var spot := (_graph.scroll_offset + _graph.size * 0.3) / _graph.zoom
	return spot


# Nodes the user placed in the graph by hand, which show even without wires.
func _pinned(root: Node) -> Array[Node]:
	var found: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node != root and node.has_meta(POSITION_META):
			found.append(node)
		for child in node.get_children():
			if child.owner == root:
				stack.append(child)
	return found


func _add_name(names: Dictionary, node: Node, name: StringName) -> void:
	if not names.has(node):
		names[node] = []
	if not names[node].has(name):
		names[node].append(name)


func _wire_key(wire: Wiring.Wire) -> String:
	if wire == null or not is_instance_valid(wire.source):
		return ""
	return "%d:%s:%d" % [wire.source.get_instance_id(), wire.property, wire.index]


func _caption(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


func _error_color() -> Color:
	return EditorInterface.get_editor_theme().get_color(&"error_color", &"Editor")
