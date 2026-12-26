class_name HomeScreen
extends Control

## 主页 UI. 排版参照曲率启动:
## 标题在右上, 竖排菜单右对齐贴右边缘, 左下音乐开关, 右下版本与作者.
## 左侧留给 3D 预览. 本节点只负责界面, 不碰 3D.

signal play_requested
signal skin_requested
signal villains_requested
signal help_requested
signal quit_requested
signal music_toggled(on: bool)

const MARGIN_RIGHT := 58.0
## 标题位图 assets/branding/title_logo.png 的设计尺寸 (1600x605, 透明底), 界面按此宽度等比显示.
const TITLE_WIDTH := 520.0
const TITLE_HEIGHT := 197.0
const TITLE_TEXTURE_PATH := "res://assets/branding/title_logo.png"

var _music_button: Button
var _music_dot: Panel
var _music_label: Label
var _music_on := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_title()
	_build_menu()
	_build_music()
	_build_credit()
	set_music(false)


func set_music(on: bool) -> void:
	_music_on = on
	if _music_label == null:
		return
	_music_label.text = "音乐 开" if on else "音乐 关"
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIStyle.BLUE if on else Color("9aa6b0")
	sb.set_corner_radius_all(4)
	_music_dot.add_theme_stylebox_override("panel", sb)


func _build_title() -> void:
	# 标题是一枚透明底位图 logo: 白色大理石裂纹字 67餐厅 + 数字 7 右侧的蛛网小英雄头像 + 英文副标题,
	# 字形与英文都画在图里, 因此不再有文字标题与英文小标两层 Label.
	# 主页背景右上角已有一团白色柔光, 位图直接叠上去即可融入渐变.
	var box := VBoxContainer.new()
	box.name = "TitleBox"
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_top = 0.0
	box.anchor_bottom = 0.0
	box.offset_left = -620.0
	box.offset_right = -MARGIN_RIGHT
	box.offset_top = 18.0
	box.offset_bottom = 238.0
	box.add_theme_constant_override("separation", 2)
	add_child(box)

	var title := TextureRect.new()
	title.name = "TitleLogo"
	title.texture = load(TITLE_TEXTURE_PATH)
	title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title.custom_minimum_size = Vector2(TITLE_WIDTH, TITLE_HEIGHT)
	title.size_flags_horizontal = Control.SIZE_SHRINK_END
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title)

	var ver := Label.new()
	ver.name = "VersionLine"
	ver.text = "v%s · %s" % [GameVersion.VERSION, GameVersion.TAGLINE]
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ver.add_theme_font_override("font", UIStyle.font(400, 1))
	ver.add_theme_font_size_override("font_size", 11)
	ver.add_theme_color_override("font_color", Color(UIStyle.INK.r, UIStyle.INK.g, UIStyle.INK.b, 0.55))
	box.add_child(ver)


func _build_menu() -> void:
	var menu := VBoxContainer.new()
	menu.name = "Menu"
	menu.anchor_left = 1.0
	menu.anchor_right = 1.0
	menu.anchor_top = 0.0
	menu.anchor_bottom = 0.0
	menu.offset_left = -300.0
	menu.offset_right = -50.0
	menu.offset_top = 248.0
	menu.offset_bottom = 505.0
	menu.add_theme_constant_override("separation", 2)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(menu)

	_add_item(menu, "单人游戏", func() -> void: play_requested.emit())
	_add_item(menu, "人物皮肤", func() -> void: skin_requested.emit())
	_add_item(menu, "反派档案", func() -> void: villains_requested.emit())
	_add_item(menu, "游戏帮助", func() -> void: help_requested.emit())
	_add_item(menu, "退出游戏", func() -> void: quit_requested.emit())


func _add_item(menu: VBoxContainer, text: String, cb: Callable) -> void:
	var item := HomeMenuItem.new()
	item.setup(text)
	item.pressed.connect(cb)
	menu.add_child(item)


func _build_music() -> void:
	_music_button = Button.new()
	_music_button.name = "MusicButton"
	_music_button.anchor_left = 0.0
	_music_button.anchor_right = 0.0
	_music_button.anchor_top = 1.0
	_music_button.anchor_bottom = 1.0
	_music_button.offset_left = 34.0
	_music_button.offset_right = 142.0
	_music_button.offset_top = -62.0
	_music_button.offset_bottom = -30.0
	_music_button.focus_mode = Control.FOCUS_NONE
	_music_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var normal := UIStyle.flat_box(Color(0.969, 0.980, 0.988, 0.62), 20, Color(0.094, 0.133, 0.173, 0.12), 1, 12, 6)
	var hover := UIStyle.flat_box(Color(0.976, 0.986, 0.992, 0.85), 20, Color(0.094, 0.133, 0.173, 0.20), 1, 12, 6)
	_music_button.add_theme_stylebox_override("normal", normal)
	_music_button.add_theme_stylebox_override("hover", hover)
	_music_button.add_theme_stylebox_override("pressed", normal)
	_music_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_music_button.pressed.connect(func() -> void: music_toggled.emit(not _music_on))
	add_child(_music_button)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	_music_button.add_child(row)

	_music_dot = Panel.new()
	_music_dot.custom_minimum_size = Vector2(7, 7)
	_music_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_music_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_music_dot)

	_music_label = Label.new()
	_music_label.text = "音乐 关"
	_music_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(_music_label, 12, UIStyle.INK_SOFT, 400, 1)
	row.add_child(_music_label)


func _build_credit() -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.offset_left = -420.0
	box.offset_right = -MARGIN_RIGHT
	box.offset_top = -66.0
	box.offset_bottom = -26.0
	box.add_theme_constant_override("separation", 1)
	add_child(box)

	var credit_color := Color(UIStyle.INK_SOFT.r, UIStyle.INK_SOFT.g, UIStyle.INK_SOFT.b, 0.55)
	var ver := Label.new()
	ver.text = "Ver. %s" % GameVersion.VERSION
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(ver, 11, credit_color)
	box.add_child(ver)

	var author := Label.new()
	author.text = "%s · %s" % [GameVersion.AUTHOR, GameVersion.AUTHOR_URL]
	author.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	author.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIStyle.style_label(author, 11, credit_color)
	box.add_child(author)