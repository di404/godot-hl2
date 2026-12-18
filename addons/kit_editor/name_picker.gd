@tool
extends EditorProperty
## Inspector field for a wire's event or action: a drop-down of what the node can do,
## named in plain words, instead of a blank text box.

const Wiring := preload("res://addons/kit_editor/wiring.gd")

var _button := OptionButton.new()
var _names: Array[StringName] = []
var _updating := false


func _init() -> void:
	_button.clip_text = true
	_button.fit_to_longest_item = false
	_button.item_selected.connect(_on_selected)
	add_child(_button)
	add_focusable(_button)


func _update_property() -> void:
	var link := get_edited_object() as Link
	if link == null:
		return
	var current: StringName = link.get(get_edited_property())
	var node := _node_for(link)
	_names = []
	if node:
		_names = Wiring.events_of(node) if get_edited_property() == &"event" else Wiring.inputs_of(node)
	if current != &"" and not _names.has(current):
		_names.push_front(current)
	_updating = true
	_button.clear()
	if current == &"":
		_button.add_item("请选择…")
		_button.set_item_disabled(0, true)
	for name in _names:
		_button.add_item(Wiring.label(node, name) if node else String(name))
		_button.set_item_tooltip(_button.item_count - 1, String(name))
	_button.select(_button.item_count - _names.size() + _names.find(current) if current != &"" else 0)
	_button.disabled = _names.is_empty()
	if _names.is_empty():
		_button.text = "先选择目标节点" if get_edited_property() == &"input" else "这个节点没有事件"
	_updating = false


func _on_selected(index: int) -> void:
	if _updating:
		return
	var offset := _button.item_count - _names.size()
	if index >= offset:
		emit_changed(get_edited_property(), _names[index - offset])


# The node whose events are listed is the one being edited; for actions, the wire's target.
func _node_for(link: Link) -> Node:
	var selected := EditorInterface.get_selection().get_selected_nodes()
	if selected.size() != 1:
		return null
	var owner_node: Node = selected[0]
	if get_edited_property() == &"event":
		return Wiring.event_source(owner_node)
	return owner_node.get_node_or_null(link.target) if not link.target.is_empty() else null
