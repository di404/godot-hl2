@tool
class_name Output
extends Link
## 一条输出连线：某件事发生时（比如按钮被按下），让另一个节点做一件事。

## 什么时候触发。下拉菜单里列出了这个节点会发生的事。
@export var event: StringName:
	set(value):
		event = value
		emit_changed()
## 勾选后只触发第一次。
@export var once := false:
	set(value):
		once = value
		emit_changed()


## Connects every output to the signal it listens to.
## Kit calls this by itself for every node with an `outputs` list as it enters the game.
static func bind_all(source: Node, outputs: Array) -> void:
	if Engine.is_editor_hint():
		return
	var wires: Array = []
	for output: Output in outputs:
		if output == null or output.event == &"" or output.input == &"":
			continue
		if not source.has_signal(output.event):
			push_warning("%s 没有“%s”这个事件。" % [source.name, output.event])
			continue
		var wire := _Wire.new(source, output)
		source.connect(output.event, wire.fire)
		wires.append(wire)
	# A signal connection does not keep the wire alive, so the source does.
	if not wires.is_empty():
		source.set_meta(&"_output_wires", wires)


## Problems with a node's outputs, for its configuration warnings.
static func check(source: Node, outputs: Array) -> PackedStringArray:
	var problems := Link.check(source, outputs)
	for i in outputs.size():
		var output: Output = outputs[i]
		if output == null:
			continue
		if output.event == &"":
			problems.append("第 %d 条连线还没有选择什么时候触发。" % (i + 1))
		elif not source.has_signal(output.event):
			problems.append("第 %d 条连线：%s 没有“%s”这个事件。" % [i + 1, source.name, output.event])
	return problems


# One connected output. Keeps the "once" state per node, so a shared Output resource works for each.
class _Wire:
	var _source: Node
	var _output: Output
	var _done := false

	func _init(source: Node, output: Output) -> void:
		_source = source
		_output = output

	func fire(...args: Array) -> void:
		if _done:
			return
		_done = _output.once
		_output.send(_source, args)
