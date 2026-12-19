@tool
extends VBoxContainer
## The 输入输出 panel (named after Hammer's entity inputs and outputs): every wire in the open scene in one table, grouped by the node that sends it.
## Events and actions are picked from drop-down lists; a target is picked from the scene tree.

const Wiring := preload("res://addons/kit_editor/wiring.gd")
const WiringGraph := preload("res://addons/kit_editor/wiring_graph.gd")
const VIEW_SETTING := "kit_editor/io/view"

enum Column { SOURCE, EVENT, TARGET, INPUT, PARAMETER, DELAY, ONCE }
enum Button_ { ADD, PICK, REMOVE }

## Emitted when the wires or the selection the viewport should highlight change.
signal display_changed

var plugin: EditorPlugin
## Draw every wire in the 3D view, not only those of the selected nodes.
var show_all := false

var _tree: Tree
var _graph: WiringGraph
var _graph_button: Button
var _search: LineEdit
var _only_selected: CheckButton
var _connect: Button
var _summary: Label
var _wires: Array = []
var _watched: Array[Link] = []
var _dirty := false
var _picking: Wiring.Wire
var _building := false
var _icons := {}


func _ready() -> void:
	var bar := HBoxContainer.new()
	add_child(bar)
	# Table or graph: two ways to look at the same wires.
	var views := ButtonGroup.new()
	var table_button := Button.new()
	table_button.text = "表格"
	table_button.toggle_mode = true
	table_button.button_group = views
	table_button.tooltip_text = "一条连线一行，适合快速填写。"
	bar.add_child(table_button)
	_graph_button = Button.new()
	_graph_button.text = "图"
	_graph_button.toggle_mode = true
	_graph_button.button_group = views
	_graph_button.tooltip_text = "每个节点一个方块，左边是它能做的事，右边是它会发出的事件。从事件拖到动作上就是一条连线。"
	bar.add_child(_graph_button)
	bar.add_child(VSeparator.new())
	_search = LineEdit.new()
	_search.placeholder_text = "搜索节点、事件或动作"
	_search.clear_button_enabled = true
	_search.custom_minimum_size.x = 220
	_search.text_changed.connect(func(_text: String) -> void: refresh())
	bar.add_child(_search)
	_only_selected = CheckButton.new()
	_only_selected.text = "只看选中的节点"
	_only_selected.toggled.connect(func(_on: bool) -> void: refresh())
	bar.add_child(_only_selected)
	var all := CheckButton.new()
	all.text = "视图里显示全部连线"
	all.tooltip_text = "关掉时，3D 视图只画选中节点的连线。"
	all.toggled.connect(func(on: bool) -> void:
		show_all = on
		display_changed.emit())
	bar.add_child(all)
	_connect = Button.new()
	_connect.text = "连接选中的两个节点"
	_connect.tooltip_text = "先选发出事件的节点，再按住 Ctrl 选要控制的节点。"
	_connect.pressed.connect(_connect_selected)
	bar.add_child(_connect)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	_summary = Label.new()
	_summary.modulate = Color(1, 1, 1, 0.6)
	bar.add_child(_summary)

	_tree = Tree.new()
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.columns = Column.size()
	_tree.column_titles_visible = true
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_ROW
	for column in Column.size():
		_tree.set_column_title(column, ["来源", "什么时候", "目标", "做什么", "参数", "延时", "只一次"][column])
		_tree.set_column_expand(column, column <= Column.PARAMETER)
	_tree.set_column_custom_minimum_width(Column.DELAY, 80)
	_tree.set_column_custom_minimum_width(Column.ONCE, 70)
	_tree.item_edited.connect(_on_item_edited)
	_tree.button_clicked.connect(_on_button_clicked)
	_tree.item_selected.connect(_on_item_selected)
	add_child(_tree)

	_graph = WiringGraph.new()
	_graph.panel = self
	_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_graph)

	var settings := EditorInterface.get_editor_settings()
	var graph_first: bool = settings.has_setting(VIEW_SETTING) and settings.get_setting(VIEW_SETTING) == "graph"
	_graph_button.button_pressed = graph_first
	table_button.button_pressed = not graph_first
	_show_view(graph_first)
	_graph_button.toggled.connect(func(on: bool) -> void:
		EditorInterface.get_editor_settings().set_setting(VIEW_SETTING, "graph" if on else "table")
		_show_view(on))

	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)
	custom_minimum_size.y = 200
	refresh()


## Rebuilds the table on the next frame. Cheap to call often.
func refresh() -> void:
	if not _dirty:
		_dirty = true
		_rebuild.call_deferred()


## The wires to draw in the viewport, and which of them are highlighted.
func wires_to_draw() -> Array:
	var selected := EditorInterface.get_selection().get_selected_nodes()
	var drawn := []
	for wire: Wiring.Wire in _wires:
		var lit := selected.has(wire.source) or selected.has(wire.target())
		if lit or show_all:
			drawn.append([wire, lit])
	return drawn


## Every wire in the open scene.
func all_wires() -> Array:
	return _wires


## True while the graph is shown instead of the table.
func is_graph_shown() -> bool:
	return _graph_button.button_pressed


func _show_view(graph: bool) -> void:
	_tree.visible = not graph
	_graph.visible = graph
	refresh()


func _root() -> Node:
	return EditorInterface.get_edited_scene_root()


func _rebuild() -> void:
	_dirty = false
	if not is_inside_tree():
		return
	var keep := _selected_key()
	for link in _watched:
		if is_instance_valid(link) and link.changed.is_connected(refresh):
			link.changed.disconnect(refresh)
	_watched.clear()
	_tree.clear()
	_wires = Wiring.collect(_root())
	var root_item := _tree.create_item()
	var groups := {}
	var problems := 0
	var selected := EditorInterface.get_selection().get_selected_nodes()
	var query := _search.text.strip_edges().to_lower()
	var shown := []

	for wire: Wiring.Wire in _wires:
		_watched.append(wire.link)
		wire.link.changed.connect(refresh)
		var problem := wire.problem()
		if problem != "":
			problems += 1
		if _only_selected.button_pressed and not (selected.has(wire.source) or selected.has(wire.target())):
			continue
		if query != "" and not _describe(wire).to_lower().contains(query):
			continue
		shown.append(wire)
		var group: TreeItem = groups.get(wire.source)
		if group == null:
			group = _group_item(root_item, wire.source)
			groups[wire.source] = group
		var item := _wire_item(group, wire, problem)
		if keep == _key(wire):
			_building = true
			item.select(Column.EVENT)
			_building = false
	# Nodes that can send wires but have none yet still get a row, so they can be wired from here.
	if query == "" and _root():
		for node in selected:
			if not groups.has(node) and not Wiring.wire_lists(node).is_empty():
				groups[node] = _group_item(root_item, node)

	if _graph.visible:
		var extra := []
		for node in selected:
			if not Wiring.wire_lists(node).is_empty():
				extra.append(node)
		_graph.show_wires(shown, extra, query == "" and not _only_selected.button_pressed)

	_summary.text = "共 %d 条连线" % _wires.size() + ("，%d 条有问题" % problems if problems else "")
	_connect.disabled = _connect_pair().is_empty()
	display_changed.emit()


func _group_item(parent: TreeItem, node: Node) -> TreeItem:
	var item := _tree.create_item(parent)
	item.set_text(Column.SOURCE, node.name)
	item.set_icon(Column.SOURCE, icon_of(node))
	item.set_tooltip_text(Column.SOURCE, String(_root().get_path_to(node)))
	item.set_metadata(Column.SOURCE, node)
	item.add_button(Column.SOURCE, get_theme_icon(&"Add", &"EditorIcons"), Button_.ADD, false, "给它加一条连线")
	for column in Column.size():
		item.set_custom_bg_color(column, get_theme_color(&"prop_subsection", &"Editor"))
	return item


func _wire_item(group: TreeItem, wire: Wiring.Wire, problem: String) -> TreeItem:
	var item := _tree.create_item(group)
	item.set_metadata(Column.SOURCE, wire)
	var target := wire.target()

	if wire.link is Output:
		var listened := wire.event_node()
		if listened:
			_set_choices(item, Column.EVENT, Wiring.events_of(listened), wire.event(), listened)
		else:
			item.set_text(Column.EVENT, "先选择要监听的节点")
	else:
		item.set_text(Column.EVENT, "执行到这一步时")
		item.set_custom_color(Column.EVENT, get_theme_color(&"font_disabled_color", &"Editor"))

	item.set_text(Column.TARGET, target.name if target else ("选择目标…" if wire.link.target.is_empty() else String(wire.link.target)))
	if target:
		item.set_icon(Column.TARGET, icon_of(target))
	item.add_button(Column.TARGET, get_theme_icon(&"Edit", &"EditorIcons"), Button_.PICK, false, "选择目标节点")

	if target:
		_set_choices(item, Column.INPUT, Wiring.inputs_of(target), wire.link.input, target)
	else:
		item.set_text(Column.INPUT, String(wire.link.input))

	item.set_text(Column.PARAMETER, wire.link.parameter)
	item.set_editable(Column.PARAMETER, true)
	item.set_tooltip_text(Column.PARAMETER, "留空时转交事件带的值。可以填数字、true/false、文字或 Vector3(1, 0, 0)。")

	item.set_cell_mode(Column.DELAY, TreeItem.CELL_MODE_RANGE)
	item.set_range_config(Column.DELAY, 0.0, 600.0, 0.05)
	item.set_range(Column.DELAY, wire.link.delay)
	item.set_editable(Column.DELAY, true)
	item.set_suffix(Column.DELAY, "秒")

	if wire.link is Output:
		item.set_cell_mode(Column.ONCE, TreeItem.CELL_MODE_CHECK)
		item.set_checked(Column.ONCE, wire.link.once)
		item.set_editable(Column.ONCE, true)
	item.add_button(Column.ONCE, get_theme_icon(&"Remove", &"EditorIcons"), Button_.REMOVE, false, "删掉这条连线")

	if problem != "":
		var red := get_theme_color(&"error_color", &"Editor")
		for column in [Column.EVENT, Column.TARGET, Column.INPUT]:
			item.set_custom_color(column, red)
			item.set_tooltip_text(column, problem)
	return item


# A drop-down cell. The choices are shown by name; the current value stays listed even if unknown.
func _set_choices(item: TreeItem, column: int, names: Array[StringName], current: StringName, node: Node) -> void:
	var choices: Array[StringName] = names.duplicate()
	if current != &"" and not choices.has(current):
		choices.push_front(current)
	if current == &"":
		choices.push_front(&"")
	var labels := PackedStringArray()
	for name in choices:
		labels.append("请选择…" if name == &"" else Wiring.label(node, name).replace(",", "，"))
	item.set_cell_mode(column, TreeItem.CELL_MODE_RANGE)
	item.set_text(column, ",".join(labels))
	item.set_range(column, choices.find(current))
	item.set_metadata(column, choices)
	item.set_editable(column, true)
	item.set_tooltip_text(column, String(current))


func _on_item_edited() -> void:
	var item := _tree.get_edited()
	var column := _tree.get_edited_column()
	var wire: Wiring.Wire = item.get_metadata(Column.SOURCE)
	match column:
		Column.EVENT:
			change_link(wire.link, &"event", item.get_metadata(column)[int(item.get_range(column))])
		Column.INPUT:
			change_link(wire.link, &"input", item.get_metadata(column)[int(item.get_range(column))])
		Column.PARAMETER:
			change_link(wire.link, &"parameter", item.get_text(column).strip_edges())
		Column.DELAY:
			change_link(wire.link, &"delay", item.get_range(column))
		Column.ONCE:
			change_link(wire.link, &"once", item.is_checked(column))


func _on_button_clicked(item: TreeItem, _column: int, id: int, _mouse: int) -> void:
	match id:
		Button_.ADD:
			add_wire(item.get_metadata(Column.SOURCE), null)
		Button_.REMOVE:
			remove_wire(item.get_metadata(Column.SOURCE))
		Button_.PICK:
			_picking = item.get_metadata(Column.SOURCE)
			EditorInterface.popup_node_selector(_on_target_picked)


func _on_target_picked(path: NodePath) -> void:
	var wire := _picking
	_picking = null
	if wire == null or path.is_empty() or not is_instance_valid(wire.source):
		return
	var node := _root().get_node_or_null(path)
	if node:
		change_link(wire.link, &"target", wire.source.get_path_to(node))
		if wire.link.input != &"" and not node.has_method(wire.link.input):
			var inputs := Wiring.inputs_of(node)
			change_link(wire.link, &"input", inputs[0] if inputs.size() else &"")


# Clicking a row selects its node, so its settings show in the inspector.
func _on_item_selected() -> void:
	if _building:
		return
	var item := _tree.get_selected()
	var data: Variant = item.get_metadata(Column.SOURCE)
	var node: Node = data if data is Node else (data as Wiring.Wire).source
	var selection := EditorInterface.get_selection()
	if selection.get_selected_nodes() == [node]:
		return
	selection.clear()
	selection.add_node(node)


func _on_selection_changed() -> void:
	if _only_selected.button_pressed:
		refresh()
	else:
		_connect.disabled = _connect_pair().is_empty()
		display_changed.emit()


func _connect_selected() -> void:
	var pair := _connect_pair()
	if not pair.is_empty():
		add_wire(pair[0], pair[1])


# The first selected node sends, the second is controlled. Either order works if only one can send.
func _connect_pair() -> Array:
	var nodes := EditorInterface.get_selection().get_selected_nodes()
	if nodes.size() != 2:
		return []
	if not Wiring.wire_lists(nodes[0]).is_empty():
		return nodes
	if not Wiring.wire_lists(nodes[1]).is_empty():
		return [nodes[1], nodes[0]]
	return []


## Adds a wire from source to target. Without an event or action, the first one offered is used.
func add_wire(source: Node, target: Node, event := &"", input := &"") -> void:
	var lists := Wiring.wire_lists(source)
	if lists.is_empty():
		return
	var property := lists[0]
	var old: Array = source.get(property)
	var list := old.duplicate()
	var link: Link = Output.new() if (list.get_typed_script() == Output) else Link.new()
	if link is Output:
		var listened := Wiring.event_source(source)
		var events: Array[StringName] = Wiring.events_of(listened) if listened else []
		link.event = event if event != &"" else (events[0] if events.size() else &"")
	if target:
		link.target = source.get_path_to(target)
		var inputs := Wiring.inputs_of(target)
		link.input = input if input != &"" else (inputs[0] if inputs.size() else &"")
	list.append(link)
	var undo := plugin.get_undo_redo()
	undo.create_action("添加连线", UndoRedo.MERGE_DISABLE, _root())
	undo.add_do_property(source, property, list)
	undo.add_undo_property(source, property, old)
	undo.add_do_method(self, &"refresh")
	undo.add_undo_method(self, &"refresh")
	undo.commit_action()


## Removes one wire, with undo.
func remove_wire(wire: Wiring.Wire) -> void:
	remove_wires([wire])


## Removes several wires as one undo step.
func remove_wires(wires: Array) -> void:
	# Group by the list they sit in, and remove from the back so the indices stay right.
	var lists := {}
	for wire: Wiring.Wire in wires:
		var key := [wire.source, wire.property]
		if not lists.has(key):
			lists[key] = []
		lists[key].append(wire.index)
	var undo := plugin.get_undo_redo()
	undo.create_action("删除连线", UndoRedo.MERGE_DISABLE, _root())
	for key: Array in lists:
		var old: Array = key[0].get(key[1])
		var list := old.duplicate()
		var indices: Array = lists[key]
		indices.sort()
		indices.reverse()
		for index: int in indices:
			list.remove_at(index)
		undo.add_do_property(key[0], key[1], list)
		undo.add_undo_property(key[0], key[1], old)
	undo.add_do_method(self, &"refresh")
	undo.add_undo_method(self, &"refresh")
	undo.commit_action()


## Changes one setting of a wire, with undo.
func change_link(link: Link, property: StringName, value: Variant) -> void:
	if link.get(property) == value:
		return
	var undo := plugin.get_undo_redo()
	undo.create_action("修改连线", UndoRedo.MERGE_DISABLE, _root())
	undo.add_do_property(link, property, value)
	undo.add_undo_property(link, property, link.get(property))
	undo.commit_action()


func _describe(wire: Wiring.Wire) -> String:
	var target := wire.target()
	return " ".join([wire.source.name, wire.event(), Wiring.label(wire.event_node(), wire.event()),
			target.name if target else "", wire.link.input, Wiring.label(target, wire.link.input)])


## A kit node's own icon, from its @icon, or the engine's icon for its type.
func icon_of(node: Node) -> Texture2D:
	if _icons.is_empty():
		for item in ProjectSettings.get_global_class_list():
			if item.icon != "":
				_icons[item.path] = item.icon
	var script := node.get_script() as Script
	while script:
		if _icons.has(script.resource_path):
			return load(_icons[script.resource_path])
		script = script.get_base_script()
	return EditorInterface.get_editor_theme().get_icon(node.get_class(), &"EditorIcons")


func _key(wire: Wiring.Wire) -> String:
	return "%s:%s:%d" % [_root().get_path_to(wire.source), wire.property, wire.index]


func _selected_key() -> String:
	var item := _tree.get_selected() if _tree else null
	if item and item.get_metadata(Column.SOURCE) is Wiring.Wire:
		var wire: Wiring.Wire = item.get_metadata(Column.SOURCE)
		if is_instance_valid(wire.source) and _root():
			return _key(wire)
	return ""
