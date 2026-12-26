class_name VillainPage
extends Control

## 反派档案页: 展示店长艾慕杰与助手狗警卫的 3D 模型, 底部左右各一张信息卡.
## 右下角按钮可在狗警卫的人形态与四足狗形态之间切换, 两张卡片的文案随形态更新.
## 页面铺满全屏并拦截鼠标, 返回时发出 closed 信号交给 app.gd 收起页面.

signal closed

const CARD_MARGIN := 32.0
const CARD_BOTTOM := -24.0

var _stage: VillainStage
var _guard_tag: Label
var _guard_desc: Label
var _toggle: Button
var _form := Villains.GUARD_FORM_HUMAN


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()


func set_guard_form(form: String) -> void:
	_form = Villains.GUARD_FORM_DOG if form == Villains.GUARD_FORM_DOG else Villains.GUARD_FORM_HUMAN
	if _stage != null:
		_stage.set_guard_form(_form)
	_update_guard_text()


func get_guard_form() -> String:
	return _form


func handle_escape() -> bool:
	if visible:
		closed.emit()
		return true
	return false


func _build() -> void:
	var bg := ColorRect.new()
	bg.name = "PageBackground"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/ui/bg_gradient.gdshader")
	bg.material = mat
	add_child(bg)

	_stage = VillainStage.new()
	_stage.name = "VillainStage"
	add_child(_stage)
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_top_bar()
	_build_manager_card()
	_build_guard_card()
	_build_alert_card()
	_update_guard_text()


func _build_top_bar() -> void:
	var title := Label.new()
	title.text = "反派档案"
	title.anchor_left = 0.0
	title.anchor_right = 0.0
	title.anchor_top = 0.0
	title.anchor_bottom = 0.0
	title.offset_left = 40.0
	title.offset_right = 180.0
	title.offset_top = 20.0
	title.offset_bottom = 54.0
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(title, 20, UIStyle.INK, 700, 1)
	add_child(title)

	var subtitle := Label.new()
	subtitle.text = "67餐厅 · 反派角色建模预览"
	subtitle.anchor_left = 0.0
	subtitle.anchor_right = 0.0
	subtitle.anchor_top = 0.0
	subtitle.anchor_bottom = 0.0
	subtitle.offset_left = 168.0
	subtitle.offset_right = 420.0
	subtitle.offset_top = 26.0
	subtitle.offset_bottom = 50.0
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(subtitle, 12, Color(UIStyle.INK_SOFT.r, UIStyle.INK_SOFT.g, UIStyle.INK_SOFT.b, 0.62))
	add_child(subtitle)

	var back := Button.new()
	back.text = "返回"
	back.focus_mode = Control.FOCUS_NONE
	back.anchor_left = 1.0
	back.anchor_right = 1.0
	back.anchor_top = 0.0
	back.anchor_bottom = 0.0
	back.offset_left = -108.0
	back.offset_right = -40.0
	back.offset_top = 21.0
	back.offset_bottom = 53.0
	UIStyle.style_pill_button(back, 13)
	back.pressed.connect(func() -> void: closed.emit())
	add_child(back)

	var line := UIStyle.hline()
	line.anchor_left = 0.0
	line.anchor_right = 1.0
	line.offset_top = 68.0
	line.offset_bottom = 69.0
	add_child(line)


func _build_manager_card() -> void:
	var card := _make_card()
	card.anchor_left = 0.0
	card.anchor_right = 0.0
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = CARD_MARGIN
	card.offset_right = CARD_MARGIN + 372.0
	card.offset_top = -128.0
	card.offset_bottom = CARD_BOTTOM
	add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(col)
	col.add_child(_make_name("%s · %s" % [Villains.MANAGER_ROLE, Villains.MANAGER_NAME]))
	col.add_child(_make_tag(Villains.MANAGER_TAG))
	col.add_child(_make_desc(Villains.MANAGER_DESC))


func _build_guard_card() -> void:
	var card := _make_card()
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = -CARD_MARGIN - 430.0
	card.offset_right = -CARD_MARGIN
	card.offset_top = -128.0
	card.offset_bottom = CARD_BOTTOM
	add_child(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(_make_name("%s · %s" % [Villains.GUARD_ROLE, Villains.GUARD_NAME]))
	_guard_tag = _make_tag("")
	col.add_child(_guard_tag)
	_guard_desc = _make_desc("")
	col.add_child(_guard_desc)

	_toggle = Button.new()
	_toggle.name = "GuardFormToggle"
	_toggle.focus_mode = Control.FOCUS_NONE
	_toggle.custom_minimum_size = Vector2(118, 38)
	_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_toggle.add_theme_font_override("font", UIStyle.font(700, 1))
	_toggle.add_theme_font_size_override("font_size", 13)
	_toggle.add_theme_color_override("font_color", Color("ffffff"))
	_toggle.add_theme_color_override("font_hover_color", Color("ffffff"))
	_toggle.add_theme_color_override("font_pressed_color", Color("ffffff"))
	_toggle.add_theme_color_override("font_focus_color", Color("ffffff"))
	_toggle.add_theme_stylebox_override("normal", UIStyle.flat_box(UIStyle.BLUE, 6, Color(0, 0, 0, 0), 0, 12, 7))
	_toggle.add_theme_stylebox_override("hover", UIStyle.flat_box(UIStyle.BLUE_HOVER, 6, Color(0, 0, 0, 0), 0, 12, 7))
	_toggle.add_theme_stylebox_override("pressed", UIStyle.flat_box(UIStyle.BLUE_DEEP, 6, Color(0, 0, 0, 0), 0, 12, 7))
	_toggle.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_toggle.pressed.connect(_on_toggle_pressed)
	row.add_child(_toggle)


func _build_alert_card() -> void:
	## v0.14.0: 底部中间单独列出服务员, 警卫, 狗警卫与店长的警戒值判定规则.
	var card := _make_card()
	card.name = "AlertRuleCard"
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.offset_left = -200.0
	card.offset_right = 200.0
	card.offset_top = -144.0
	card.offset_bottom = CARD_BOTTOM
	add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	card.add_child(col)
	var title := Label.new()
	title.text = Villains.ALERT_TITLE
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(title, 12, UIStyle.BLUE, 700)
	col.add_child(title)
	for line in [Villains.WAITER_ALERT_RULE, Villains.GUARD_ALERT_RULE, Villains.DOG_ALERT_RULE, Villains.MANAGER_ALERT_RULE]:
		var lbl := Label.new()
		lbl.text = line
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIStyle.style_label(lbl, 10, UIStyle.INK_SOFT)
		col.add_child(lbl)


func _make_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.add_theme_stylebox_override("panel", UIStyle.flat_box(Color(1.0, 1.0, 1.0, 0.64), 12, UIStyle.LINE, 1, 18, 11))
	return card


func _make_name(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(label, 17, UIStyle.INK, 700, 1)
	return label


func _make_tag(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(label, 11, UIStyle.BLUE, 700)
	return label


func _make_desc(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(276.0, 0.0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(label, 12, UIStyle.INK_SOFT)
	return label


func _update_guard_text() -> void:
	if _guard_tag == null:
		return
	_guard_tag.text = Villains.guard_tag(_form)
	_guard_desc.text = Villains.guard_desc(_form)
	_toggle.text = Villains.guard_toggle_text(_form)


func _on_toggle_pressed() -> void:
	set_guard_form(Villains.next_guard_form(_form))