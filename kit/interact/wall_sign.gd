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
const MODEL := preload("res://kit/models/wall_sign.gltf")
const EDGE := 0.04 # how wide the rounded rim is in the Blender file
const THICK := 0.03 # how thick the board is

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
	board_size.z = THICK
	# On a wall the back of the board touches the wall; on a post the post stands behind it.
	var center := Vector3(0, board_size.y * 0.5 + POST_HEIGHT, 0) if on_post else Vector3(0, 0, THICK * 0.5)
	_build_board(board_size, center)
	var label := Label3D.new()
	label.text = text
	label.font_size = 26
	label.pixel_size = text_size / 26.0
	label.outline_size = 0
	label.modulate = text_color
	label.double_sided = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.line_spacing = 26 * 0.35
	label.position = center + Vector3(0, 0, THICK * 0.5 + 0.008)
	_parts.add_child(label)


# The Blender file holds the pieces of a board: a 1 m square panel, a 1 m top edge,
# a 1 m side edge, one rounded corner with its screw, and a post.
# The board is put together from them at any size, like a picture frame.
func _build_board(board_size: Vector3, center: Vector3) -> void:
	var pieces := MODEL.instantiate()
	var inner := Vector2(maxf(board_size.x - EDGE * 2.0, 0.01), maxf(board_size.y - EDGE * 2.0, 0.01))
	var half := inner * 0.5
	_piece(pieces, "Panel", center, Vector3(inner.x, inner.y, 1))
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			# The corner is modelled for the top right. Mirroring it makes the other three.
			_piece(pieces, "Corner", center + Vector3(half.x * sx, half.y * sy, 0), Vector3(sx, sy, 1))
	for sy in [-1.0, 1.0]:
		_piece(pieces, "EdgeH", center + Vector3(0, half.y * sy, 0), Vector3(inner.x, sy, 1))
	for sx in [-1.0, 1.0]:
		_piece(pieces, "EdgeV", center + Vector3(half.x * sx, 0, 0), Vector3(sx, inner.y, 1))
	if on_post:
		# The post reaches up behind the board to its middle.
		var post := _piece(pieces, "Post", Vector3(0, 0, -THICK * 0.5 - 0.035), Vector3.ONE)
		if post:
			post.scale.y = center.y / maxf(post.get_aabb().end.y, 0.01)
	pieces.free()
	KitUtil.paint(_parts, board_color)


func _piece(pieces: Node, part: String, at: Vector3, scale: Vector3) -> MeshInstance3D:
	var source := KitUtil.find_part(pieces, part) as MeshInstance3D
	if source == null:
		return null
	var copy := MeshInstance3D.new()
	copy.mesh = source.mesh
	copy.transform = Transform3D(Basis.from_scale(scale), at)
	_parts.add_child(copy)
	for child in source.get_children():
		if child is MeshInstance3D:
			var extra := MeshInstance3D.new()
			extra.mesh = child.mesh
			extra.transform = child.transform
			copy.add_child(extra)
	return copy
