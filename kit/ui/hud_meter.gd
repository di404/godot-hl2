@tool
class_name HudMeter
extends PanelContainer
## 一块 HUD 读数：左边一个小标题，右边一个大数字，比如“生命 100”。
##
## 颜色和字号来自界面主题（kit/ui/theme.tres）里的 HudPanel、HudCaption、HudValue 和 HudValueLow。

## 数字左边的小标题。
@export var caption := "生命":
	set(value):
		caption = value
		if is_node_ready():
			_caption.text = value

@onready var _caption: Label = $Row/Caption
@onready var _value: Label = $Row/Value


func _ready() -> void:
	_caption.text = caption


## Shows a number. Low values turn red so the player notices.
func show_value(text: String, low := false) -> void:
	_value.text = text
	_value.theme_type_variation = &"HudValueLow" if low else &"HudValue"
