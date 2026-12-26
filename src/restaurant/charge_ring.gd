class_name ChargeRing
extends Control

## 蓄力圆形进度环: 画在准星正下方, 用于偷窃, 服务员喂饭, 警卫挥击与扣押.
## 由 RestaurantGame 每帧调用 set_charge 设置进度与文案; 不接收鼠标事件.

const RING_RADIUS := 22.0
const RING_WIDTH := 6.0
const CENTER_DROP := 30.0

var progress := 0.0
var title := ""
var ring_color := Color("ffd870")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func set_charge(p: float, text: String = "", color: Color = Color("ffd870")) -> void:
	progress = clampf(p, 0.0, 1.0)
	title = text
	ring_color = color
	queue_redraw()


func _draw() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.5 + CENTER_DROP)
	draw_circle(c, RING_RADIUS + RING_WIDTH, Color(0.03, 0.06, 0.10, 0.58))
	draw_arc(c, RING_RADIUS, 0.0, TAU, 56, Color(1.0, 1.0, 1.0, 0.20), RING_WIDTH, true)
	if progress > 0.0:
		draw_arc(c, RING_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * progress, 56, ring_color, RING_WIDTH, true)
	if title != "":
		var font := UIStyle.font(700, 1)
		var y := c.y + RING_RADIUS + 26.0
		draw_string_outline(font, Vector2(0.0, y), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, 6, Color(0.03, 0.05, 0.08, 0.85))
		draw_string(font, Vector2(0.0, y), title, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color("fff6dc"))