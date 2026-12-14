@tool
@icon("res://kit/icons/wall_sign.svg")
class_name WallSign
extends Node3D
## 告示牌。一块写着字的牌子，可以挂在墙上，也可以立在地上。
##
## 用来给玩家提示操作，或者做海报、标语、门牌这类讲故事的小细节。
## 文字写在牌子的正面，也就是节点的 +Z 方向。牌子大小会跟着文字自动变化。

## 牌子上的文字。按回车可以换行。
@export_multiline var text := "写点什么":
	set(value):
		text = value
		_rebuild()
## 文字大小，也就是每个汉字大约多宽（米）。
@export_range(0.03, 1.0, 0.01) var text_size := 0.13:
	set(value):
		text_size = value
		_rebuild()
## 牌子的颜色。
@export var board_color := Color(0.13, 0.15, 0.17):
	set(value):
		board_color = value
		_rebuild()
## 文字的颜色。
@export var text_color := Color(0.95, 0.92, 0.82):
	set(value):
		text_color = value
		_rebuild()
## 勾选后牌子立在一根杆子上，节点原点在地面上；不勾选就是挂在墙上，原点在牌子中间。
@export var on_post := false:
	set(value):
		on_post = value
		_rebuild()

const POST_HEIGHT := 1.1

var _parts: Node3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _parts:
		_parts.queue_free()
	_parts = KitUtil.add_internal(self, Node3D.new())
	# Size the board to the text: a Chinese character is about one text_size wide,
	# a Latin letter or digit about half.
	var lines := text.split("\n")
	var widest := 0.0
	for line in lines:
		var w := 0.0
		for ch in line:
			w += 0.5 if ch.unicode_at(0) < 128 else 1.0
		widest = maxf(widest, w)
	var board_size := Vector3(widest * text_size + text_size * 2.7, lines.size() * text_size * 1.35 + text_size * 1.9, 0.04)
	var center := Vector3(0, board_size.y * 0.5 + POST_HEIGHT, 0) if on_post else Vector3.ZERO
	if on_post:
		var pole := MeshInstance3D.new()
		var pole_mesh := BoxMesh.new()
		pole_mesh.size = Vector3(0.08, POST_HEIGHT, 0.08)
		pole.mesh = pole_mesh
		pole.material_override = KitUtil.color_material(Color(0.2, 0.2, 0.22))
		pole.position = Vector3(0, POST_HEIGHT * 0.5, -0.03)
		_parts.add_child(pole)
	var board := MeshInstance3D.new()
	var board_mesh := BoxMesh.new()
	board_mesh.size = board_size
	board.mesh = board_mesh
	board.material_override = KitUtil.color_material(board_color)
	board.position = center + Vector3(0, 0, 0.0 if on_post else board_size.z * 0.5)
	_parts.add_child(board)
	var label := Label3D.new()
	label.text = text
	label.font_size = 26
	label.pixel_size = text_size / 26.0
	label.outline_size = 0
	label.modulate = text_color
	label.double_sided = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.line_spacing = 26 * 0.35
	label.position = center + Vector3(0, 0, (board_size.z * 0.5 if on_post else board_size.z) + 0.005)
	_parts.add_child(label)
