@tool
class_name Surface
extends Resource
## 物体的材质：木头、金属、玻璃、水泥……它决定了物体被撞、被拖动、被打碎时
## 发出什么声音、冒出什么灰尘或火花，以及碎成什么样的碎片。
##
## 现成的材质在 res://kit/physics/surfaces/ 里，可以直接选用，也可以复制一份改成新的材质。

## 撞到东西时的声音。
@export var impact_sound: AudioStream
## 在地上拖动或滚动时循环播放的声音。
@export var scrape_sound: AudioStream
## 被打碎时的声音。
@export var break_sound: AudioStream
## 用力撞击时冒出的特效，比如木屑灰尘或金属火花。
@export var impact_effect: PackedScene

@export_group("Debris")
## 碎片模型。文件里每一块碎片都是 1 米大小，生成时会缩放到合适的尺寸。
@export var debris_model: PackedScene = preload("res://kit/models/debris.gltf")
## 用模型里哪些碎片：名字以这几个字开头的那些，比如 Wood、Glass。
@export var debris_prefix := "Wood"
## 碎片大概多大（米）。
@export_range(0.05, 1.0, 0.01, "suffix:m") var piece_size := 0.2
## 每立方米多重（吨），用来算碎片的质量。木头约 0.6，水泥约 2。
@export_range(0.05, 8.0, 0.05) var density := 0.6

var _meshes: Array[Mesh] = []


## The debris pieces of this surface, loaded once.
func debris_meshes() -> Array[Mesh]:
	if _meshes.is_empty() and debris_model:
		var model := debris_model.instantiate()
		for part: MeshInstance3D in model.find_children(debris_prefix + "*", "MeshInstance3D", true, false):
			_meshes.append(part.mesh)
		model.free()
	return _meshes


## A random debris piece, or null.
func random_debris() -> Mesh:
	var meshes := debris_meshes()
	return meshes.pick_random() if not meshes.is_empty() else null
