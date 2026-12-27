@icon("res://kit/icons/structure.svg")
class_name Structure
extends StaticBody3D
## 建筑件：墙、柱子、屋架、楼梯、走道这类不会动的模型，带着自己的碰撞盒。
##
## 从 kit/architecture 拖进关卡就行。模型和碰撞都在场景文件里，模型的 Blender 源文件在
## art/blender/arch，用 art/blender/build_arch.sh 重新生成。

## 走在上面、东西砸在上面时用哪种材质的声音和特效。
@export var surface: Surface
