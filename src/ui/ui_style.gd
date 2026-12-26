class_name UIStyle
extends RefCounted

## 主界面配色与字体工厂. 视觉基准参照曲率启动主页: 墨色文字, 蓝色强调, 浅蓝灰底.

const INK := Color("16212b")
const INK_SOFT := Color("223038")
const BLUE := Color("2f74bd")
const BLUE_DEEP := Color("1b4f80")
const BLUE_HOVER := Color("2a68a9")
const MUTED := Color("5b6b78")
const LINE := Color(0.094, 0.133, 0.173, 0.10)
const PANEL := Color(0.933, 0.957, 0.973, 1.0)
# v0.9.1: 游戏内对话框与提示框的暖米色羊皮纸风格 (深棕字 + 细棕边 + 柔和投影)
const PARCHMENT_BG := Color(0.961, 0.914, 0.792, 0.97)
const PARCHMENT_BG_SOFT := Color(0.941, 0.882, 0.741, 0.95)
const PARCHMENT_BORDER := Color(0.541, 0.416, 0.247, 1.0)
const PARCHMENT_BORDER_SOFT := Color(0.678, 0.553, 0.376, 0.9)
const PARCHMENT_INK := Color(0.290, 0.208, 0.141, 1.0)
const PARCHMENT_INK_SOFT := Color(0.431, 0.325, 0.220, 1.0)

const FONT_NAMES := ["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC", "sans-serif"]

static var _font_cache: Dictionary = {}


static func font(weight: int = 400, spacing: int = 0) -> Font:
	var key := "%d_%d" % [weight, spacing]
	if _font_cache.has(key):
		return _font_cache[key]
	var base := SystemFont.new()
	base.font_names = PackedStringArray(FONT_NAMES)
	base.font_weight = weight
	base.allow_system_fallback = true
	var result: Font = base
	if spacing != 0:
		var fv := FontVariation.new()
		fv.base_font = base
		fv.spacing_glyph = spacing
		result = fv
	_font_cache[key] = result
	return result


static func flat_box(bg: Color, radius: int = 8, border: Color = Color(0, 0, 0, 0), border_width: int = 0, margin_h: float = 12.0, margin_v: float = 8.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(border_width)
	sb.border_color = border
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	return sb


static func parchment_box(radius: int = 12, margin_h: float = 24.0, margin_v: float = 10.0, border_width: int = 2) -> StyleBoxFlat:
	## 暖米色圆角卡片 + 棕色描边 + 柔和投影, 用于系统对话框, 吐司与交互提示.
	var sb := flat_box(PARCHMENT_BG, radius, PARCHMENT_BORDER, border_width, margin_h, margin_v)
	sb.shadow_color = Color(0.10, 0.07, 0.04, 0.32)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func style_parchment_label(l: Label, size: int, weight: int = 600, spacing: int = 0) -> void:
	style_label(l, size, PARCHMENT_INK, weight, spacing)


static func style_label(l: Label, size: int, color: Color, weight: int = 400, spacing: int = 0) -> void:
	l.add_theme_font_override("font", font(weight, spacing))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)


static func style_pill_button(b: Button, font_size: int = 13) -> void:
	b.add_theme_font_override("font", font(700, 1))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_focus_color", INK)
	var normal := flat_box(Color(0.094, 0.133, 0.173, 0.07), 6, LINE, 1, 14, 7)
	var hover := flat_box(Color(0.094, 0.133, 0.173, 0.12), 6, LINE, 1, 14, 7)
	var pressed := flat_box(Color(0.094, 0.133, 0.173, 0.16), 6, LINE, 1, 14, 7)
	var focus := flat_box(Color(0, 0, 0, 0), 6, Color(0, 0, 0, 0), 0, 14, 7)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", focus)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func hline(color: Color = LINE, height: int = 1) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func spacer(expand: bool = true, min_width: float = 0.0, min_height: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(min_width, min_height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if expand:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL if min_height == 0.0 else Control.SIZE_SHRINK_CENTER
	return c