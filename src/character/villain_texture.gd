class_name VillainTexture
extends RefCounted

## 反派专用运行时贴图.
## 店长艾慕杰: 浅红色全密闭蛛网皮衣图集, 躯干 / 头套 / 手臂 / 皮手套 / 腿 / 皮鞋分块绘制.
## 狗警卫狗形态: 藏青保安制服与德牧毛色合并在同一张图集, 躯干前半是制服, 后半是黑背黄腹毛色.

const SIZE := 512

## 艾慕杰图集分区
const MANAGER_TORSO := Rect2i(0, 0, 256, 240)
const MANAGER_HEAD := Rect2i(256, 0, 160, 176)
const MANAGER_ARM := Rect2i(416, 0, 96, 176)
const MANAGER_HAND := Rect2i(256, 176, 128, 80)
const MANAGER_LEG := Rect2i(0, 240, 256, 176)
const MANAGER_SHOE_RECT := Rect2i(256, 256, 128, 96)

## 狗警卫狗形态图集分区
const DOG_BODY := Rect2i(0, 0, 384, 200)
const DOG_HEAD := Rect2i(384, 0, 128, 128)
const DOG_MUZZLE := Rect2i(384, 128, 128, 64)
const DOG_FRONT_LEG := Rect2i(0, 200, 96, 200)
const DOG_HIND_LEG := Rect2i(96, 200, 96, 200)
const DOG_PAW := Rect2i(192, 200, 64, 48)
const DOG_TAIL := Rect2i(256, 200, 64, 128)
const DOG_NECK := Rect2i(320, 200, 64, 128)

const MANAGER_SUIT := Color("dd786d")
const MANAGER_LINE := Color("1c1413")
const MANAGER_SHOE_COLOR := Color("17181d")
const GUARD_NAVY := Color("263e63")
const GUARD_NAVY_DARK := Color("182a47")
const GUARD_GOLD := Color("e8c04a")
const FUR_TAN := Color("c6884b")
const FUR_TAN_LIGHT := Color("d29a5c")
const FUR_DARK := Color("2b2320")
const FUR_DEEP := Color("8f5f38")


static func build_manager() -> ImageTexture:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(MANAGER_SUIT)
	_paint_web_region(img, MANAGER_TORSO, 10, [0.14, 0.30, 0.46, 0.62, 0.78, 0.91], 16.0, true)
	_paint_web_region(img, MANAGER_HEAD, 8, [0.16, 0.38, 0.60, 0.80], 11.0, true)
	_paint_web_region(img, MANAGER_ARM, 6, [0.22, 0.46, 0.70], 9.0, true)
	_paint_web_region(img, MANAGER_HAND, 4, [0.30, 0.64], 10.0, false)
	_paint_web_region(img, MANAGER_LEG, 8, [0.20, 0.42, 0.64, 0.84], 15.0, true)
	_paint_manager_shoe(img)
	return ImageTexture.create_from_image(img)


static func build_guard_dog() -> ImageTexture:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(GUARD_NAVY)
	_paint_dog_body(img)
	_paint_dog_head(img)
	_paint_dog_muzzle(img)
	_paint_dog_front_leg(img)
	_paint_dog_hind_leg(img)
	_paint_dog_paw(img)
	_paint_dog_tail(img)
	_paint_dog_neck(img)
	return ImageTexture.create_from_image(img)


static func _fill(img: Image, r: Rect2i, u0: float, v0: float, u1: float, v1: float, color: Color) -> void:
	var x0 := r.position.x + int(round(u0 * float(r.size.x)))
	var y0 := r.position.y + int(round(v0 * float(r.size.y)))
	var x1 := r.position.x + int(round(u1 * float(r.size.x)))
	var y1 := r.position.y + int(round(v1 * float(r.size.y)))
	x0 = clampi(x0, r.position.x, r.position.x + r.size.x - 1)
	x1 = clampi(x1, x0 + 1, r.position.x + r.size.x)
	y0 = clampi(y0, r.position.y, r.position.y + r.size.y - 1)
	y1 = clampi(y1, y0 + 1, r.position.y + r.size.y)
	img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), color)


static func _plot(img: Image, x: int, y: int, color: Color, width: int, clip: Rect2i) -> void:
	for dx in width:
		for dy in width:
			var px := x + dx
			var py := y + dy
			if px >= clip.position.x and px < clip.position.x + clip.size.x and py >= clip.position.y and py < clip.position.y + clip.size.y:
				img.set_pixel(px, py, color)


static func _line(img: Image, clip: Rect2i, x0: float, y0: float, x1: float, y1: float, color: Color, width: int = 2) -> void:
	var steps := int(maxf(absf(x1 - x0), absf(y1 - y0))) + 1
	for i in steps + 1:
		var t := float(i) / float(maxi(steps, 1))
		_plot(img, int(round(lerpf(x0, x1, t))), int(round(lerpf(y0, y1, t))), color, width, clip)


static func _arc(img: Image, clip: Rect2i, xa: float, xb: float, ytop: float, sag: float, color: Color, width: int = 2) -> void:
	var prev_x := xa
	var prev_y := ytop
	for i in range(1, 13):
		var t := float(i) / 12.0
		var x := lerpf(xa, xb, t)
		var y := ytop + sag * 4.0 * t * (1.0 - t)
		_line(img, clip, prev_x, prev_y, x, y, color, width)
		prev_x = x
		prev_y = y


static func _paint_web_region(img: Image, r: Rect2i, cols: int, rows: Array, sag: float, shade: bool) -> void:
	img.fill_rect(r, MANAGER_SUIT)
	if shade:
		# u=0/1 是背面, 0.25/0.75 是两侧: 背面与两侧压暗, 正面中段提亮, 做出皮衣的体积感
		var dark := MANAGER_SUIT.darkened(0.14)
		_fill(img, r, 0.0, 0.0, 0.16, 1.0, dark)
		_fill(img, r, 0.84, 0.0, 1.0, 1.0, dark)
		_fill(img, r, 0.16, 0.0, 0.26, 1.0, MANAGER_SUIT.darkened(0.06))
		_fill(img, r, 0.74, 0.0, 0.84, 1.0, MANAGER_SUIT.darkened(0.06))
		_fill(img, r, 0.42, 0.0, 0.58, 1.0, MANAGER_SUIT.lightened(0.08))
		_fill(img, r, 0.46, 0.30, 0.54, 0.72, MANAGER_SUIT.lightened(0.13))
	var x_start := float(r.position.x)
	var x_end := float(r.position.x + r.size.x)
	var y_start := float(r.position.y)
	var y_end := float(r.position.y + r.size.y)
	var step := (x_end - x_start) / float(cols)
	var line_x: Array = []
	for c in cols:
		line_x.append(x_start + (float(c) + 0.5) * step)
	# 纵向蛛网线
	for x in line_x:
		_line(img, r, x, y_start, x, y_end, MANAGER_LINE, 2)
	# 横向下垂弧线, 连接相邻纵线
	for row in rows:
		var ytop := y_start + float(row) * float(r.size.y)
		for c in cols - 1:
			_arc(img, r, line_x[c], line_x[c + 1], ytop, sag, MANAGER_LINE, 2)
		# 背面接缝两侧各补半段弧, 避免网纹在背面断掉
		_arc(img, r, x_start, line_x[0], ytop, sag * 0.45, MANAGER_LINE, 2)
		_arc(img, r, line_x[cols - 1], x_end, ytop, sag * 0.45, MANAGER_LINE, 2)


static func _paint_manager_shoe(img: Image) -> void:
	var r := MANAGER_SHOE_RECT
	img.fill_rect(r, MANAGER_SHOE_COLOR.darkened(0.2))
	_fill(img, r, 0.36, 0.0, 0.64, 0.16, Color("2b2e36"))
	_fill(img, r, 0.0, 0.80, 1.0, 1.0, Color("0d0e12"))
	_fill(img, r, 0.40, 0.34, 0.60, 0.48, Color("23262d"))


static func _paint_dog_body(img: Image) -> void:
	var r := DOG_BODY
	# 制服部分: v 0 是前胸, v 0.54 收进腰带, 之后是德牧毛色
	img.fill_rect(r, GUARD_NAVY)
	_fill(img, r, 0.0, 0.0, 0.18, 1.0, GUARD_NAVY.darkened(0.15))
	_fill(img, r, 0.82, 0.0, 1.0, 1.0, GUARD_NAVY.darkened(0.15))
	_fill(img, r, 0.20, 0.0, 0.28, 0.60, GUARD_NAVY.darkened(0.06))
	_fill(img, r, 0.72, 0.0, 0.80, 0.60, GUARD_NAVY.darkened(0.06))
	_fill(img, r, 0.36, 0.0, 0.64, 0.60, GUARD_NAVY.lightened(0.05))
	# 领口
	_fill(img, r, 0.0, 0.0, 1.0, 0.045, GUARD_NAVY_DARK)
	# 两侧胸袋与金色盾徽, 盾徽落在狗的左胸 (+X 侧, u≈0.25 一侧)
	for cu in [0.185, 0.665]:
		_fill(img, r, cu, 0.17, cu + 0.11, 0.33, GUARD_NAVY.lightened(0.06))
		_fill(img, r, cu, 0.17, cu + 0.11, 0.205, GUARD_NAVY_DARK)
		_fill(img, r, cu + 0.042, 0.285, cu + 0.068, 0.31, GUARD_GOLD)
	_fill(img, r, 0.262, 0.085, 0.342, 0.185, GUARD_GOLD)
	_fill(img, r, 0.278, 0.102, 0.326, 0.168, Color("c3972f"))
	_fill(img, r, 0.290, 0.116, 0.314, 0.154, Color("f8e08a"))
	# 背部上方黄色肩章
	for cu in [0.405, 0.535]:
		_fill(img, r, cu, 0.045, cu + 0.06, 0.10, GUARD_GOLD)
		_fill(img, r, cu + 0.022, 0.06, cu + 0.038, 0.082, Color("1c2630"))
	# 门襟与纽扣
	_fill(img, r, 0.30, 0.08, 0.315, 0.52, GUARD_NAVY_DARK)
	for row in [0.15, 0.27, 0.39, 0.50]:
		_fill(img, r, 0.298, row, 0.317, row + 0.035, Color("0e1218"))
	# 黑色装备腰带
	_fill(img, r, 0.0, 0.53, 1.0, 0.60, Color("12161c"))
	_fill(img, r, 0.235, 0.528, 0.305, 0.602, GUARD_GOLD)
	_fill(img, r, 0.252, 0.546, 0.288, 0.584, Color("191d24"))
	_fill(img, r, 0.63, 0.525, 0.72, 0.605, Color("0d1116"))
	# 德牧毛色: 黄腹黄腿, 黑背贯穿到尾根
	_fill(img, r, 0.0, 0.60, 1.0, 1.0, FUR_TAN)
	_fill(img, r, 0.0, 0.60, 0.16, 1.0, FUR_TAN_LIGHT)
	_fill(img, r, 0.84, 0.60, 1.0, 1.0, FUR_TAN_LIGHT)
	_fill(img, r, 0.36, 0.60, 0.64, 1.0, FUR_DARK)
	_fill(img, r, 0.30, 0.62, 0.36, 1.0, FUR_DEEP)
	_fill(img, r, 0.64, 0.62, 0.70, 1.0, FUR_DEEP)
	_fill(img, r, 0.0, 0.94, 1.0, 1.0, Color("a86e3c"))


static func _paint_dog_head(img: Image) -> void:
	var r := DOG_HEAD
	img.fill_rect(r, FUR_TAN)
	# 德牧头套色: 头顶与后脑黑, 额头黑直到两眼之间, 脸颊与眉点黄
	_fill(img, r, 0.0, 0.0, 1.0, 0.24, FUR_DARK)
	_fill(img, r, 0.0, 0.24, 0.22, 0.86, FUR_DARK)
	_fill(img, r, 0.78, 0.24, 1.0, 0.86, FUR_DARK)
	_fill(img, r, 0.30, 0.24, 0.70, 0.39, FUR_DARK)
	_fill(img, r, 0.455, 0.39, 0.545, 0.62, FUR_DARK)
	_fill(img, r, 0.32, 0.35, 0.41, 0.43, FUR_TAN_LIGHT)
	_fill(img, r, 0.59, 0.35, 0.68, 0.43, FUR_TAN_LIGHT)
	_fill(img, r, 0.24, 0.50, 0.38, 0.80, FUR_TAN_LIGHT)
	_fill(img, r, 0.62, 0.50, 0.76, 0.80, FUR_TAN_LIGHT)
	_fill(img, r, 0.30, 0.86, 0.70, 1.0, Color("a06a3a"))


static func _paint_dog_muzzle(img: Image) -> void:
	var r := DOG_MUZZLE
	img.fill_rect(r, Color("2a2421"))
	# u=0/1 是吻部下侧, 画成黄褐色下颌
	_fill(img, r, 0.0, 0.0, 0.20, 1.0, FUR_TAN)
	_fill(img, r, 0.80, 0.0, 1.0, 1.0, FUR_TAN)
	_fill(img, r, 0.16, 0.0, 0.22, 1.0, Color("8f5f38"))
	_fill(img, r, 0.78, 0.0, 0.84, 1.0, Color("8f5f38"))


static func _paint_dog_front_leg(img: Image) -> void:
	var r := DOG_FRONT_LEG
	# 上半截是保安制服袖子, 下半截露出德牧黄毛
	img.fill_rect(r, FUR_TAN)
	_fill(img, r, 0.0, 0.0, 0.20, 0.34, GUARD_NAVY_DARK)
	_fill(img, r, 0.80, 0.0, 1.0, 0.34, GUARD_NAVY_DARK)
	_fill(img, r, 0.20, 0.0, 0.80, 0.34, GUARD_NAVY)
	_fill(img, r, 0.0, 0.295, 1.0, 0.345, GUARD_NAVY_DARK)
	_fill(img, r, 0.35, 0.36, 0.65, 1.0, FUR_TAN_LIGHT)
	_fill(img, r, 0.0, 0.86, 1.0, 1.0, Color("a86e3c"))


static func _paint_dog_hind_leg(img: Image) -> void:
	var r := DOG_HIND_LEG
	img.fill_rect(r, Color("b97b43"))
	_fill(img, r, 0.34, 0.0, 0.66, 1.0, Color("c98d4e"))
	_fill(img, r, 0.0, 0.0, 0.30, 0.62, FUR_DARK)
	_fill(img, r, 0.70, 0.0, 1.0, 0.62, FUR_DARK)
	_fill(img, r, 0.26, 0.54, 0.34, 0.66, FUR_DEEP)
	_fill(img, r, 0.66, 0.54, 0.74, 0.66, FUR_DEEP)
	_fill(img, r, 0.0, 0.88, 1.0, 1.0, Color("a86e3c"))


static func _paint_dog_paw(img: Image) -> void:
	var r := DOG_PAW
	img.fill_rect(r, Color("b57a42"))
	_fill(img, r, 0.0, 0.0, 1.0, 0.34, Color("c98d4e"))
	_fill(img, r, 0.0, 0.82, 1.0, 1.0, Color("8f5f38"))


static func _paint_dog_tail(img: Image) -> void:
	var r := DOG_TAIL
	img.fill_rect(r, FUR_DARK)
	_fill(img, r, 0.0, 0.30, 0.24, 1.0, Color("a86e3c"))
	_fill(img, r, 0.76, 0.30, 1.0, 1.0, Color("a86e3c"))
	_fill(img, r, 0.0, 0.0, 1.0, 0.10, FUR_DARK.lightened(0.06))


static func _paint_dog_neck(img: Image) -> void:
	var r := DOG_NECK
	img.fill_rect(r, FUR_TAN)
	_fill(img, r, 0.0, 0.0, 0.26, 1.0, FUR_DARK)
	_fill(img, r, 0.74, 0.0, 1.0, 1.0, FUR_DARK)
	_fill(img, r, 0.42, 0.0, 0.58, 0.18, FUR_TAN_LIGHT)
	_fill(img, r, 0.40, 0.86, 0.60, 1.0, Color("a86e3c"))