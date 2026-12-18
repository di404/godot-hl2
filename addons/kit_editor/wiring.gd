@tool
extends RefCounted
## Finds the wiring in a scene and names events and actions in plain words.
##
## A wire is one Output or Link inside a node's exported list. Any export typed
## Array[Output] or Array[Link] counts, so new kinds of nodes show up without changes here.

## One Output or Link and the node that owns it.
class Wire:
	var source: Node
	var property: StringName
	var index: int
	var link: Link

	func _init(owner_node: Node, list_property: StringName, at: int, wire_link: Link) -> void:
		source = owner_node
		property = list_property
		index = at
		link = wire_link

	## The node this wire acts on, or null when the path is empty or broken.
	func target() -> Node:
		if link.target.is_empty():
			return null
		return source.get_node_or_null(link.target)

	## The node whose event starts this wire. Usually the source itself; an EventListener listens to another.
	func event_node() -> Node:
		return source.get_event_source() if source.has_method(&"get_event_source") else source

	## What starts it: an event name, or empty for a sequence step's links.
	func event() -> StringName:
		return link.event if link is Output else &""

	## The first problem with this wire, or an empty string when it is fine.
	func problem() -> String:
		var node := target()
		if link is Output:
			if link.event == &"":
				return "还没有选择什么时候触发。"
			var listened := event_node()
			if listened == null:
				return "还没有选择要监听的节点。"
			if not listened.has_signal(link.event):
				return "%s 没有“%s”这个事件。" % [listened.name, link.event]
		if node == null:
			return "还没有选择目标。" if link.target.is_empty() else "目标节点找不到了。"
		if link.input == &"":
			return "还没有选择要做的事。"
		if not node.has_method(link.input):
			return "%s 没有“%s”这个动作。" % [node.name, link.input]
		return ""


# Readable names of common engine methods and signals that kit nodes do not document.
const ENGINE_NAMES := {
	&"show": "显示", &"hide": "隐藏", &"queue_free": "删除", &"play": "播放", &"stop": "停止",
	&"restart": "重新播放", &"animation_finished": "动画播完时", &"finished": "播完时",
}
# Engine methods offered for nodes that list no inputs of their own, by class.
const ENGINE_INPUTS := {
	&"AnimationPlayer": [&"play", &"stop"],
	&"AudioStreamPlayer": [&"play", &"stop"],
	&"AudioStreamPlayer3D": [&"play", &"stop"],
	&"GPUParticles3D": [&"restart"],
	&"CPUParticles3D": [&"restart"],
	&"Node3D": [&"show", &"hide"],
	&"Node": [&"queue_free"],
}

static var _doc_cache := {}


## Every wire in the edited scene, in tree order.
static func collect(root: Node) -> Array[Wire]:
	var wires: Array[Wire] = []
	if root:
		_collect(root, root, wires)
	return wires


static func _collect(node: Node, root: Node, wires: Array[Wire]) -> void:
	if node == root or node.owner == root:
		for property in wire_lists(node):
			var list: Array = node.get(property)
			for i in list.size():
				if list[i] is Link:
					wires.append(Wire.new(node, property, i, list[i]))
	for child in node.get_children():
		_collect(child, root, wires)


## The exported lists of a node that hold wires, like "outputs" or "links".
static func wire_lists(node: Node) -> Array[StringName]:
	var found: Array[StringName] = []
	for property in node.get_property_list():
		if property.type == TYPE_ARRAY and property.usage & PROPERTY_USAGE_EDITOR:
			var hint: String = property.hint_string
			if hint.ends_with(":Output") or hint.ends_with(":Link"):
				found.append(StringName(property.name))
	return found


## The node whose events a node's wires listen to: itself, or what it says in get_event_source().
static func event_source(node: Node) -> Node:
	return node.get_event_source() if node.has_method(&"get_event_source") else node


## Events a node can start a wire with: its own signals first, engine signals only when it has none.
static func events_of(node: Node) -> Array[StringName]:
	var names: Array[StringName] = []
	var script := node.get_script() as Script
	while script:
		for item in script.get_script_signal_list():
			if not names.has(StringName(item.name)) and not String(item.name).begins_with("_"):
				names.append(StringName(item.name))
		script = script.get_base_script()
	if names.is_empty():
		for item in ClassDB.class_get_signal_list(node.get_class()):
			names.append(StringName(item.name))
	return names


## Actions a wire can ask a node to do. Kit nodes list them in INPUTS and MORE_INPUTS.
static func inputs_of(node: Node) -> Array[StringName]:
	var names: Array[StringName] = []
	var script := node.get_script() as Script
	if script:
		var constants := script.get_script_constant_map()
		for key in [&"INPUTS", &"MORE_INPUTS"]:
			for name: StringName in constants.get(key, []):
				if not names.has(name):
					names.append(name)
		# A base script's MORE_INPUTS is hidden behind the subclass's own, so walk the chain.
		var base := script.get_base_script()
		while base:
			for name: StringName in base.get_script_constant_map().get(&"MORE_INPUTS", []):
				if not names.has(name):
					names.append(name)
			base = base.get_base_script()
	if names.is_empty():
		for type: StringName in ENGINE_INPUTS:
			if node.is_class(type):
				for name: StringName in ENGINE_INPUTS[type]:
					if not names.has(name):
						names.append(name)
	return names


## A short readable name for an event or action, from the first line of its ## comment.
static func label(node: Node, name: StringName) -> String:
	if name == &"":
		return ""
	var script := node.get_script() as Script if node else null
	while script:
		var docs := _docs(script)
		if docs.has(name):
			return docs[name]
		script = script.get_base_script()
	return ENGINE_NAMES.get(name, String(name))


# Maps each documented signal and function of a script to the start of its first doc line,
# cut at the first comma or full stop: "## 被按下时。" names "pressed" as "被按下时".
static func _docs(script: Script) -> Dictionary:
	var key := script.resource_path
	if _doc_cache.has(key):
		return _doc_cache[key]
	var docs := {}
	var doc := ""
	for line in script.source_code.split("\n"):
		var text := line.strip_edges()
		if text.begins_with("##"):
			if doc == "":
				doc = text.trim_prefix("##").strip_edges()
			continue
		var name := ""
		if line.begins_with("signal "):
			name = line.trim_prefix("signal ")
		elif line.begins_with("func ") or line.begins_with("static func "):
			name = line.get_slice("func ", 1)
		if name != "" and doc != "":
			name = name.get_slice("(", 0).get_slice(" ", 0).get_slice(":", 0).strip_edges()
			docs[StringName(name)] = _short(doc)
		doc = ""
	_doc_cache[key] = docs
	return docs


static func _short(doc: String) -> String:
	var cut := doc.length()
	for mark in ["，", "。", "：", "；", ". ", ", "]:
		var at := doc.find(mark)
		if at > 0:
			cut = mini(cut, at)
	return doc.substr(0, cut)


## Forgets parsed docs, after scripts are saved.
static func clear_cache() -> void:
	_doc_cache.clear()
