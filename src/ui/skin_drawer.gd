class_name SkinDrawer
extends Control

## 人物皮肤抽屉: 从左侧滑出的 380px 面板, 四个栏位 (头部 / 上装 / 下装 / 装饰) 各自选单品混搭.
## 打开时主页底色渐变撤掉, 让右侧 3D 预览里的人物保持原色.

signal closed
signal look_changed(look: Dictionary)

const WIDTH := 380.0

var _panel: Panel
var _rows: VBoxContainer
var _summary: Label
var _look: Dictionary = {}
var _buttons: Dictionary = {}
var _slot_groups: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_look = Clothing.resolve_look({})
	_build_panel()


func open(look: Dictionary) -> void:
	_look = Clothing.resolve_look(look)
	_rebuild_row_selection()


func _build_panel() -> void:
	_panel = Panel.new()
	_panel.name = "Panel"
	_panel.anchor_left = 0.0
	_panel.anchor_right = 0.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 0.0
	_panel.offset_right = WIDTH
	_panel.offset_top = 0.0
	_panel.offset_bottom = 0.0
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = UIStyle.PANEL
	panel_sb.border_color = UIStyle.LINE
	panel_sb.border_width_right = 1
	_panel.add_theme_stylebox_override("panel", panel_sb)
	add_child(_panel)

	# 头部: 标题 + 返回
	var header := HBoxContainer.new()
	header.anchor_left = 0.0
	header.anchor_right = 1.0
	header.offset_left = 24.0
	header.offset_right = -24.0
	header.offset_top = 18.0
	header.offset_bottom = 58.0
	_panel.add_child(header)

	var title := Label.new()
	title.text = "人物皮肤"
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(title, 20, UIStyle.INK, 700, 1)
	header.add_child(title)
	header.add_child(UIStyle.spacer())

	var back := Button.new()
	back.text = "返回"
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(60, 32)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UIStyle.style_pill_button(back, 13)
	back.pressed.connect(func() -> void: closed.emit())
	header.add_child(back)

	var top_line := UIStyle.hline()
	top_line.anchor_left = 0.0
	top_line.anchor_right = 1.0
	top_line.offset_top = 68.0
	top_line.offset_bottom = 69.0
	_panel.add_child(top_line)

	# 中部滚动区
	var scroll := ScrollContainer.new()
	scroll.anchor_left = 0.0
	scroll.anchor_right = 1.0
	scroll.anchor_top = 0.0
	scroll.anchor_bottom = 1.0
	scroll.offset_left = 0.0
	scroll.offset_right = 0.0
	scroll.offset_top = 70.0
	scroll.offset_bottom = -102.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	margin.add_child(col)

	# 提示行
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 8)
	col.add_child(hint_row)
	var hint_bar := ColorRect.new()
	hint_bar.color = UIStyle.BLUE
	hint_bar.custom_minimum_size = Vector2(2, 14)
	hint_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hint_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_row.add_child(hint_bar)
	var hint := Label.new()
	hint.text = "点选单品即可换装，右侧预览实时生效，退出后自动保存。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(hint, 12, UIStyle.MUTED)
	hint_row.add_child(hint)

	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 14)
	col.add_child(_rows)

	_build_slot_rows()

	# 底部: 当前搭配 + 恢复默认
	_summary = Label.new()
	_summary.anchor_left = 0.0
	_summary.anchor_right = 1.0
	_summary.anchor_top = 1.0
	_summary.anchor_bottom = 1.0
	_summary.offset_left = 24.0
	_summary.offset_right = -24.0
	_summary.offset_top = -98.0
	_summary.offset_bottom = -64.0
	_summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_summary.clip_text = true
	_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(_summary, 11, UIStyle.MUTED)
	_panel.add_child(_summary)

	var reset := Button.new()
	reset.text = "恢复默认搭配"
	reset.focus_mode = Control.FOCUS_NONE
	reset.anchor_left = 0.0
	reset.anchor_right = 1.0
	reset.anchor_top = 1.0
	reset.anchor_bottom = 1.0
	reset.offset_left = 24.0
	reset.offset_right = -24.0
	reset.offset_top = -56.0
	reset.offset_bottom = -20.0
	reset.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	reset.add_theme_font_override("font", UIStyle.font(700, 1))
	reset.add_theme_font_size_override("font_size", 13)
	reset.add_theme_color_override("font_color", Color("ffffff"))
	reset.add_theme_color_override("font_hover_color", Color("ffffff"))
	reset.add_theme_color_override("font_pressed_color", Color("ffffff"))
	reset.add_theme_color_override("font_focus_color", Color("ffffff"))
	reset.add_theme_stylebox_override("normal", UIStyle.flat_box(UIStyle.BLUE, 6, Color(0, 0, 0, 0), 0, 12, 6))
	reset.add_theme_stylebox_override("hover", UIStyle.flat_box(UIStyle.BLUE_HOVER, 6, Color(0, 0, 0, 0), 0, 12, 6))
	reset.add_theme_stylebox_override("pressed", UIStyle.flat_box(UIStyle.BLUE_DEEP, 6, Color(0, 0, 0, 0), 0, 12, 6))
	reset.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	reset.pressed.connect(_on_reset)
	_panel.add_child(reset)


func _build_slot_rows() -> void:
	for slot in Clothing.SLOTS:
		var group := ButtonGroup.new()
		_slot_groups.append(group)
		_buttons[slot] = []

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_rows.add_child(row)

		var name_label := Label.new()
		name_label.text = str(Clothing.SLOT_NAMES[slot])
		name_label.custom_minimum_size = Vector2(40, 0)
		name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIStyle.style_label(name_label, 13, UIStyle.INK, 700)
		row.add_child(name_label)

		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		row.add_child(flow)

		for item in Clothing.visible_items(slot):
			var b: Button
			if slot == "deco":
				b = _make_chip(item, slot, group)
			else:
				b = _make_swatch(item, slot, group)
			flow.add_child(b)
			_buttons[slot].append(b)

		if slot != "deco":
			var line := UIStyle.hline(Color(0.094, 0.133, 0.173, 0.08))
			_rows.add_child(line)

	_rebuild_row_selection()


func _make_swatch(item: Dictionary, slot: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_group = group
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = str(item["name"])
	b.custom_minimum_size = Vector2(34, 24)
	var c: Color = item.get("color", Color.WHITE)
	b.add_theme_stylebox_override("normal", UIStyle.flat_box(c, 5, Color(0.094, 0.133, 0.173, 0.22), 1, 0, 0))
	b.add_theme_stylebox_override("hover", UIStyle.flat_box(c.lightened(0.05), 5, UIStyle.BLUE, 2, 0, 0))
	b.add_theme_stylebox_override("pressed", UIStyle.flat_box(c, 5, UIStyle.BLUE, 2, 0, 0))
	b.add_theme_stylebox_override("hover_pressed", UIStyle.flat_box(c, 5, UIStyle.BLUE, 2, 0, 0))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.set_meta("item_id", str(item["id"]))
	b.toggled.connect(_on_item_toggled.bind(slot, str(item["id"])))
	return b


func _make_chip(item: Dictionary, slot: String, group: ButtonGroup) -> Button:
	var b := Button.new()
	b.text = str(item["name"])
	b.toggle_mode = true
	b.button_group = group
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, 30)
	b.add_theme_font_override("font", UIStyle.font(700, 1))
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", UIStyle.INK)
	b.add_theme_color_override("font_hover_color", UIStyle.BLUE_DEEP)
	b.add_theme_color_override("font_pressed_color", UIStyle.BLUE_DEEP)
	b.add_theme_color_override("font_hover_pressed_color", UIStyle.BLUE_DEEP)
	b.add_theme_color_override("font_focus_color", UIStyle.INK)
	b.add_theme_stylebox_override("normal", UIStyle.flat_box(Color(0.094, 0.133, 0.173, 0.07), 6, Color(0, 0, 0, 0), 0, 12, 5))
	b.add_theme_stylebox_override("hover", UIStyle.flat_box(Color(0.094, 0.133, 0.173, 0.11), 6, Color(0.184, 0.455, 0.741, 0.5), 1, 12, 5))
	b.add_theme_stylebox_override("pressed", UIStyle.flat_box(Color(0.184, 0.455, 0.741, 0.16), 6, UIStyle.BLUE, 2, 12, 5))
	b.add_theme_stylebox_override("hover_pressed", UIStyle.flat_box(Color(0.184, 0.455, 0.741, 0.16), 6, UIStyle.BLUE, 2, 12, 5))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.set_meta("item_id", str(item["id"]))
	b.toggled.connect(_on_item_toggled.bind(slot, str(item["id"])))
	return b


func _rebuild_row_selection() -> void:
	if _buttons.is_empty():
		return
	for slot in Clothing.SLOTS:
		var want := str(_look.get(slot, ""))
		for b in _buttons[slot]:
			b.set_pressed_no_signal(str(b.get_meta("item_id")) == want)
	_update_summary()


func _update_summary() -> void:
	if _summary != null:
		_summary.text = "当前搭配：" + Clothing.describe(_look)


func _on_item_toggled(pressed: bool, slot: String, id: String) -> void:
	if not pressed:
		return
	if str(_look.get(slot, "")) == id:
		return
	_look[slot] = id
	_update_summary()
	look_changed.emit(_look.duplicate())


func _on_reset() -> void:
	_look = Clothing.resolve_look({})
	_rebuild_row_selection()
	look_changed.emit(_look.duplicate())


func handle_escape() -> bool:
	if visible:
		closed.emit()
		return true
	return false