class_name HomeMenuItem
extends Control

## 主页竖排菜单项. 右对齐文字, 悬停时文字右滑 3px 并在右侧长出一道蓝色短竖线.

signal pressed

var _label: Label
var _bar: ColorRect
var _hover := false


func setup(text: String) -> void:
	custom_minimum_size = Vector2(250, 46)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	_label = Label.new()
	_label.text = text
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_override("font", UIStyle.font(700, 3))
	_label.add_theme_font_size_override("font_size", 21)
	_label.add_theme_color_override("font_color", UIStyle.INK)
	add_child(_label)

	_bar = ColorRect.new()
	_bar.color = UIStyle.BLUE
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.size = Vector2(2, 16)
	_bar.pivot_offset = Vector2(1, 8)
	_bar.scale = Vector2(1, 0)
	add_child(_bar)

	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))
	resized.connect(_layout)


func _ready() -> void:
	_layout()


func _layout() -> void:
	if _label == null:
		return
	# 文字右侧留 14px, 竖向短线再靠右 14px 以上, 落在窗口边距里
	_label.position = Vector2(-14.0, 0.0)
	_label.size = size
	_bar.position = Vector2(size.x - 2.0, (size.y - 16.0) * 0.5)


func _set_hover(on: bool) -> void:
	if _hover == on:
		return
	_hover = on
	_label.add_theme_color_override("font_color", UIStyle.BLUE_DEEP if on else UIStyle.INK)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(_label, "position:x", -11.0 if on else -14.0, 0.14)
	tw.tween_property(_bar, "scale:y", 1.0 if on else 0.0, 0.16)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pressed.emit()
		accept_event()