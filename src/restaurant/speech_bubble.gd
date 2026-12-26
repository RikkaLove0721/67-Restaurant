class_name SpeechBubble
extends Node3D

## v0.9.1: NPC 头顶对话框. 用 SubViewport 渲染暖米色圆角卡片 + 深棕文字,
## 再以 Sprite3D 公告板形式挂在角色头顶, 随说话自动显示并淡出.

const BG_COLOR := Color(0.957, 0.910, 0.788, 0.97)
const BORDER_COLOR := Color(0.541, 0.416, 0.247, 1.0)
const INK_COLOR := Color(0.290, 0.208, 0.141, 1.0)
const PIXEL_SIZE := 0.0024
const FONT_SIZE := 30
const HEIGHT := 78

var _viewport: SubViewport
var _root: Control
var _panel: PanelContainer
var _label: Label
var _sprite: Sprite3D
var _time := 0.0
var _total := 1.0


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.disable_3d = true
	_viewport.size = Vector2i(320, HEIGHT)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_root = Control.new()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.size = Vector2(320, HEIGHT)
	_viewport.add_child(_root)
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", UIStyle.flat_box(BG_COLOR, 16, BORDER_COLOR, 3, 20, 8))
	_root.add_child(_panel)
	_label = Label.new()
	UIStyle.style_label(_label, FONT_SIZE, INK_COLOR, 700, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)
	_sprite = Sprite3D.new()
	_sprite.name = "BubbleSprite"
	_sprite.texture = _viewport.get_texture()
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.pixel_size = PIXEL_SIZE
	_sprite.no_depth_test = true
	_sprite.shaded = false
	_sprite.double_sided = true
	_sprite.render_priority = 20
	add_child(_sprite)
	visible = false
	set_process(false)


func show_text(text: String, seconds: float = 2.4) -> void:
	if text == "":
		return
	if _panel == null:
		_ready()
	var w := clampi(128 + text.length() * 34, 240, 860)
	_viewport.size = Vector2i(w, HEIGHT)
	_root.size = Vector2(w, HEIGHT)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.text = text
	_time = seconds
	_total = maxf(seconds, 0.1)
	_sprite.modulate.a = 1.0
	visible = true
	set_process(true)


func _process(delta: float) -> void:
	if _time <= 0.0:
		visible = false
		set_process(false)
		return
	_time -= delta
	_sprite.modulate.a = clampf(_time / 0.28, 0.0, 1.0)
	if _time <= 0.0:
		visible = false
		set_process(false)