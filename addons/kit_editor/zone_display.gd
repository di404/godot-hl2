@tool
extends MenuButton
## The 区域 menu in the 3D view's toolbar: how much of each zone the editor draws, and which kinds.
## The choice is kept in the editor settings, so it stays the same in every scene and project.

## Emitted when the way zones are drawn changes.
signal changed

enum Level { HIDDEN, OUTLINE, BOX, LABELS }

const LEVEL_NAMES := ["隐藏", "只画轮廓", "半透明盒子", "盒子和说明文字"]
const KINDS := ["触发区", "存档点", "室内区", "水"]
const LEVEL_SETTING := "kit_editor/zones/display"
const HIDDEN_SETTING := "kit_editor/zones/hidden_kinds"
const KIND_ID := 100

## How much every zone shows.
var level: Level = Level.LABELS
## Kinds of zone that are not drawn, by name.
var hidden_kinds := PackedStringArray()


func _init() -> void:
	text = "区域"
	flat = true
	tooltip_text = "选择 3D 视图里怎么显示触发区、存档点、室内区和水。\n选中的区域总会显示出来，方便调整。"
	switch_on_hover = true


func _ready() -> void:
	var settings := EditorInterface.get_editor_settings()
	if settings.has_setting(LEVEL_SETTING):
		level = settings.get_setting(LEVEL_SETTING)
	if settings.has_setting(HIDDEN_SETTING):
		hidden_kinds = settings.get_setting(HIDDEN_SETTING)
	icon = EditorInterface.get_editor_theme().get_icon(&"Area3D", &"EditorIcons")
	var menu := get_popup()
	menu.add_separator("显示方式")
	for i in LEVEL_NAMES.size():
		menu.add_radio_check_item(LEVEL_NAMES[i], i)
	menu.add_separator("显示哪些")
	for i in KINDS.size():
		menu.add_check_item(KINDS[i], KIND_ID + i)
	menu.id_pressed.connect(_on_pressed)
	_show_choices()


## How much of this zone to draw. A selected zone always shows its box, so it can be edited.
func level_for(zone: Zone, selected: bool) -> Level:
	if selected:
		return maxi(level, Level.BOX) as Level
	if zone.get_kind_name() in hidden_kinds:
		return Level.HIDDEN
	return level


func _on_pressed(id: int) -> void:
	if id >= KIND_ID:
		var kind: String = KINDS[id - KIND_ID]
		if kind in hidden_kinds:
			hidden_kinds.remove_at(hidden_kinds.find(kind))
		else:
			hidden_kinds.append(kind)
	else:
		level = id as Level
	var settings := EditorInterface.get_editor_settings()
	settings.set_setting(LEVEL_SETTING, level)
	settings.set_setting(HIDDEN_SETTING, hidden_kinds)
	_show_choices()
	changed.emit()


func _show_choices() -> void:
	var menu := get_popup()
	for i in LEVEL_NAMES.size():
		menu.set_item_checked(menu.get_item_index(i), i == level)
	for i in KINDS.size():
		menu.set_item_checked(menu.get_item_index(KIND_ID + i), not KINDS[i] in hidden_kinds)
