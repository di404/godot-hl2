@tool
class_name Link
extends Resource
## 一条连线：让场景里的某个节点做一件事，比如让门打开、让灯熄灭。

## 要控制的节点。
@export_node_path var target: NodePath:
	set(value):
		target = value
		emit_changed()
		# The action drop-down lists what the new target can do.
		notify_property_list_changed()
## 让它做什么。下拉菜单里列出了这个节点能做的事。
@export var input: StringName:
	set(value):
		input = value
		emit_changed()
## 交给它的值，比如 0.5、true 或者动画名。留空时会转交事件本身带的值。
@export var parameter := "":
	set(value):
		parameter = value
		_parsed = null
		_has_parsed = false
		emit_changed()
## 等几秒再执行。
@export_range(0.0, 60.0, 0.05, "or_greater", "suffix:s") var delay := 0.0:
	set(value):
		delay = value
		emit_changed()

var _parsed: Variant
var _has_parsed := false


## Runs this link. Paths are relative to `from`, the node that owns the link.
## `args` are the values the event carried; they are passed on when no parameter is set.
func send(from: Node, args: Array = []) -> void:
	if input == &"":
		return
	if delay > 0.0:
		await from.get_tree().create_timer(delay, false).timeout
		if not is_instance_valid(from):
			return
	var node := from.get_node_or_null(target)
	if node == null:
		push_warning("%s: 连线的目标 %s 不存在。" % [from.name, target])
		return
	if not node.has_method(input):
		push_warning("%s: %s 没有“%s”这个动作。" % [from.name, node.name, input])
		return
	var values: Array = [_value()] if parameter != "" else args
	var count := node.get_method_argument_count(input)
	if values.size() > count:
		values = values.slice(0, count)
	node.callv(input, values)


## Runs every link in a list, as a sequence step or a script would.
static func send_all(from: Node, links: Array, args: Array = []) -> void:
	for link: Link in links:
		if link:
			link.send(from, args)


## Problems with a list of links, for a node's configuration warnings.
static func check(from: Node, links: Array) -> PackedStringArray:
	var problems := PackedStringArray()
	if not from.is_inside_tree():
		return problems
	for i in links.size():
		var link: Link = links[i]
		if link == null:
			continue
		var node := from.get_node_or_null(link.target)
		if link.target.is_empty() or node == null:
			problems.append("第 %d 条连线还没有选择目标节点。" % (i + 1) if link.target.is_empty() \
					else "第 %d 条连线的目标节点找不到了。" % (i + 1))
		elif link.input == &"":
			problems.append("第 %d 条连线还没有选择要做的事。" % (i + 1))
		elif not node.has_method(link.input):
			problems.append("第 %d 条连线：%s 没有“%s”这个动作。" % [i + 1, node.name, link.input])
	return problems


func _value() -> Variant:
	if not _has_parsed:
		_parsed = str_to_var(parameter)
		# Plain words like Walk are not valid Variant text; they are meant as a string.
		if _parsed == null and parameter != "null":
			_parsed = parameter
		_has_parsed = true
	return _parsed
