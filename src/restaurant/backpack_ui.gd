class_name BackpackUI
extends Control

## 背包面板: 显示 3 格快捷栏加 9 格背包. 按住拖动换位, 单击显示简介与丢弃按钮.
## 面板只改 Inventory 与发信号, 往地上生成实体与刷新 HUD 由 RestaurantGame 处理.

signal close_requested
signal inventory_changed
signal drop_requested(slot_index: int)

const SLOT_SIZE := 74.0
const SLOT_GAP := 10.0

var inventory: Inventory
var _built := false
var _panels: Array = []
var _name_labels: Array = []
var _uses_labels: Array = []
var _selected := -1
var _drag_from := -1
var _drag_start := Vector2.ZERO
var _dragging := false
var _ghost: Label
var _info_name: Label
var _info_desc: Label
var _info_uses: Label
var _drop_btn: Button


func _ready() -> void:
	name = "BackpackUI"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	if not _built:
		_build()


func open(inv: Inventory) -> void:
	if not _built:
		_build()
	inventory = inv
	_selected = -1
	_drag_from = -1
	_dragging = false
	if _ghost != null:
		_ghost.visible = false
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	refresh()


func close() -> void:
	_drag_from = -1
	_dragging = false
	if _ghost != null:
		_ghost.visible = false
	visible = false


func refresh() -> void:
	if not _built:
		return
	for i in Inventory.TOTAL_SIZE:
		var inst = null
		if inventory != null:
			inst = inventory.get_slot(i)
		var panel: Panel = _panels[i]
		var nm: Label = _name_labels[i]
		var uses: Label = _uses_labels[i]
		var selected := i == _selected
		if inst == null:
			nm.text = "空"
			nm.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.24))
			uses.text = ""
			panel.add_theme_stylebox_override("panel", _slot_style(false, selected))
		else:
			nm.text = Items.short_name(inst)
			nm.add_theme_color_override("font_color", Color(0.96, 0.97, 0.99))
			var n := int(inst.get("uses", 1))
			uses.text = ("×%d" % n) if n > 1 else ""
			panel.add_theme_stylebox_override("panel", _slot_style(true, selected))
	_refresh_info()


func _build() -> void:
	_built = true
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.07, 0.58)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.flat_box(Color(0.07, 0.12, 0.18, 0.97), 16, Color(0.78, 0.64, 0.38, 0.65), 1, 32, 24))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var title := Label.new()
	UIStyle.style_label(title, 26, Color("ffffff"), 700, 2)
	title.text = "背 包"
	head.add_child(title)
	head.add_child(UIStyle.spacer(true))
	var sub := Label.new()
	UIStyle.style_label(sub, 13, Color("a9c4de"), 500, 0)
	sub.text = "快捷栏 3 格 + 背包 9 格 · 按住拖动换位 · 单击查看说明"
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)

	v.add_child(_caption("快捷栏（按 1-3 或滚轮切换手持）"))
	var hotbar_row := HBoxContainer.new()
	hotbar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar_row.add_theme_constant_override("separation", int(SLOT_GAP))
	v.add_child(hotbar_row)
	for i in Inventory.HOTBAR_SIZE:
		var slot := _make_slot(i, str(i + 1))
		hotbar_row.add_child(slot)

	v.add_child(_caption("背包"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", int(SLOT_GAP))
	grid.add_theme_constant_override("v_separation", int(SLOT_GAP))
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	for i in range(Inventory.HOTBAR_SIZE, Inventory.TOTAL_SIZE):
		var slot := _make_slot(i, "")
		grid.add_child(slot)

	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", UIStyle.flat_box(Color(1.0, 1.0, 1.0, 0.05), 10, Color(1.0, 1.0, 1.0, 0.12), 1, 16, 10))
	v.add_child(info_panel)
	var info_v := VBoxContainer.new()
	info_v.add_theme_constant_override("separation", 5)
	info_panel.add_child(info_v)
	_info_name = Label.new()
	UIStyle.style_label(_info_name, 18, Color("fff6dc"), 700, 0)
	info_v.add_child(_info_name)
	_info_desc = Label.new()
	UIStyle.style_label(_info_desc, 13, Color("c9d8e6"), 400, 0)
	_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_desc.custom_minimum_size = Vector2(360.0, 0.0)
	info_v.add_child(_info_desc)
	_info_uses = Label.new()
	UIStyle.style_label(_info_uses, 13, Color("f0d99a"), 600, 0)
	info_v.add_child(_info_uses)
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	info_v.add_child(btn_row)
	_drop_btn = Button.new()
	_drop_btn.text = "丢 弃"
	_drop_btn.custom_minimum_size = Vector2(120.0, 38.0)
	_drop_btn.focus_mode = Control.FOCUS_NONE
	_drop_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_drop_btn.add_theme_font_override("font", UIStyle.font(700, 1))
	_drop_btn.add_theme_font_size_override("font_size", 15)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_drop_btn.add_theme_color_override(key, Color("ffffff"))
	_drop_btn.add_theme_color_override("font_disabled_color", Color(1.0, 1.0, 1.0, 0.3))
	_drop_btn.add_theme_stylebox_override("normal", UIStyle.flat_box(Color(0.62, 0.24, 0.20, 1.0), 8, Color(0, 0, 0, 0), 0, 16, 8))
	_drop_btn.add_theme_stylebox_override("hover", UIStyle.flat_box(Color(0.72, 0.29, 0.24, 1.0), 8, Color(0, 0, 0, 0), 0, 16, 8))
	_drop_btn.add_theme_stylebox_override("pressed", UIStyle.flat_box(Color(0.50, 0.19, 0.16, 1.0), 8, Color(0, 0, 0, 0), 0, 16, 8))
	_drop_btn.add_theme_stylebox_override("disabled", UIStyle.flat_box(Color(1.0, 1.0, 1.0, 0.08), 8, Color(0, 0, 0, 0), 0, 16, 8))
	_drop_btn.add_theme_stylebox_override("focus", UIStyle.flat_box(Color(0, 0, 0, 0), 8, Color(0, 0, 0, 0), 0, 16, 8))
	_drop_btn.pressed.connect(_on_drop_pressed)
	btn_row.add_child(_drop_btn)
	btn_row.add_child(UIStyle.spacer(true))
	var close_btn := Button.new()
	close_btn.text = "关闭（B）"
	close_btn.custom_minimum_size = Vector2(130.0, 38.0)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.add_theme_font_override("font", UIStyle.font(600, 0))
	close_btn.add_theme_font_size_override("font_size", 14)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		close_btn.add_theme_color_override(key, Color(0.88, 0.93, 0.98))
	close_btn.add_theme_stylebox_override("normal", UIStyle.flat_box(Color(1, 1, 1, 0.06), 8, Color(1, 1, 1, 0.22), 1, 16, 8))
	close_btn.add_theme_stylebox_override("hover", UIStyle.flat_box(Color(1, 1, 1, 0.12), 8, Color(1, 1, 1, 0.32), 1, 16, 8))
	close_btn.add_theme_stylebox_override("pressed", UIStyle.flat_box(Color(1, 1, 1, 0.18), 8, Color(1, 1, 1, 0.36), 1, 16, 8))
	close_btn.add_theme_stylebox_override("focus", UIStyle.flat_box(Color(0, 0, 0, 0), 8, Color(0, 0, 0, 0), 0, 16, 8))
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	btn_row.add_child(close_btn)

	_ghost = Label.new()
	UIStyle.style_label(_ghost, 14, Color("fff6dc"), 700, 0)
	_ghost.add_theme_color_override("font_outline_color", Color(0.04, 0.07, 0.10, 0.95))
	_ghost.add_theme_constant_override("outline_size", 6)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.z_index = 30
	_ghost.visible = false
	add_child(_ghost)

	refresh()


func _caption(text: String) -> Label:
	var l := Label.new()
	UIStyle.style_label(l, 13, Color("f0d99a"), 600, 1)
	l.text = text
	return l


func _make_slot(index: int, badge: String) -> Panel:
	var p := Panel.new()
	p.name = "Slot_%d" % index
	p.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", _slot_style(false, false))
	var nm := Label.new()
	nm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	nm.offset_left = 4.0
	nm.offset_top = 4.0
	nm.offset_right = -4.0
	nm.offset_bottom = -10.0
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(nm, 13, Color(0.96, 0.97, 0.99), 600, 0)
	p.add_child(nm)
	var uses := Label.new()
	uses.anchor_left = 1.0
	uses.anchor_right = 1.0
	uses.anchor_top = 1.0
	uses.anchor_bottom = 1.0
	uses.offset_left = -44.0
	uses.offset_top = -24.0
	uses.offset_right = -6.0
	uses.offset_bottom = -4.0
	uses.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	uses.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(uses, 12, Color("f0d99a"), 600, 0)
	p.add_child(uses)
	if badge != "":
		var b := Label.new()
		b.offset_left = 8.0
		b.offset_top = 4.0
		b.offset_right = 28.0
		b.offset_bottom = 22.0
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIStyle.style_label(b, 12, Color(1.0, 1.0, 1.0, 0.5), 600, 0)
		b.text = badge
		p.add_child(b)
	_panels.append(p)
	_name_labels.append(nm)
	_uses_labels.append(uses)
	return p


func _slot_style(filled: bool, selected: bool) -> StyleBoxFlat:
	var bg := Color(1.0, 1.0, 1.0, 0.04)
	var border := Color(1.0, 1.0, 1.0, 0.12)
	var width := 1
	if filled:
		bg = Color(1.0, 1.0, 1.0, 0.10)
		border = Color(1.0, 1.0, 1.0, 0.28)
	if selected:
		bg = Color(0.98, 0.84, 0.45, 0.20)
		border = Color(0.98, 0.84, 0.45, 0.95)
		width = 2
	return UIStyle.flat_box(bg, 10, border, width, 0.0, 0.0)


func _refresh_info() -> void:
	if _info_name == null:
		return
	var inst = null
	if inventory != null and _selected >= 0:
		inst = inventory.get_slot(_selected)
	if inst == null:
		_info_name.text = "未选择物品"
		_info_desc.text = "拖动格子里的物品可以换位置；单击任意物品查看说明，下方可以丢弃到脚下。"
		_info_uses.text = ""
		_drop_btn.disabled = true
		return
	var packed_tag := "（打包）" if Items.is_packed(inst) else ""
	_info_name.text = Items.display_name(inst) + packed_tag
	_info_desc.text = Items.describe(inst)
	_info_uses.text = "剩余使用次数：%d" % int(inst.get("uses", 1))
	_drop_btn.disabled = false


func _on_drop_pressed() -> void:
	if inventory == null or _selected < 0:
		return
	if inventory.get_slot(_selected) == null:
		return
	drop_requested.emit(_selected)


func _slot_at(pos: Vector2) -> int:
	for i in _panels.size():
		var p: Panel = _panels[i]
		if p.is_visible_in_tree() and p.get_global_rect().has_point(pos):
			return i
	return -1


func _show_ghost(idx: int, pos: Vector2) -> void:
	if _ghost == null or inventory == null:
		return
	var inst = inventory.get_slot(idx)
	if inst == null:
		_ghost.visible = false
		return
	_ghost.text = " " + Items.short_name(inst) + " "
	_ghost.position = pos + Vector2(14.0, 10.0)
	_ghost.visible = true


func _input(event: InputEvent) -> void:
	if not visible or inventory == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			var idx := _slot_at(mb.position)
			if idx >= 0:
				_drag_from = idx
				_drag_start = mb.position
				_dragging = false
				if inventory.get_slot(idx) != null:
					_show_ghost(idx, mb.position)
				get_viewport().set_input_as_handled()
		elif _drag_from >= 0:
			var from := _drag_from
			var to := _slot_at(mb.position)
			_drag_from = -1
			_dragging = false
			if _ghost != null:
				_ghost.visible = false
			if to >= 0 and to != from:
				inventory.swap_slots(from, to)
				_selected = to
				refresh()
				inventory_changed.emit()
			elif to == from and mb.position.distance_to(_drag_start) < 7.0:
				_selected = from
				refresh()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drag_from >= 0:
		var mm := event as InputEventMouseMotion
		if mm.position.distance_to(_drag_start) > 7.0:
			_dragging = true
		if _ghost != null and _ghost.visible:
			_ghost.position = mm.position + Vector2(14.0, 10.0)
		get_viewport().set_input_as_handled()