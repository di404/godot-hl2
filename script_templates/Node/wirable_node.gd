# meta-name: 可连线的节点
# meta-description: 带事件和动作的节点（2D、3D 节点都能用），放进场景后可以在“输入输出”面板里接到别的节点上。
# meta-default: false
extends _BASE_

# 事件：每个 signal 都会出现在“什么时候”的下拉菜单里，名字取自它上一行 ## 注释的第一句话。

## 做好了时。
signal done

# 动作：这里列出的方法会出现在“做什么”的下拉菜单里，名字同样取自方法上一行的 ## 注释。
const INPUTS: Array[StringName] = [&"start"]

## 连线：这个节点发生某件事时，让别的节点做事。游戏运行时会自动接好。
@export var outputs: Array[Output] = []


## 开始。
func start() -> void:
	done.emit()
