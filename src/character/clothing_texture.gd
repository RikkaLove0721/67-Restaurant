class_name ClothingTexture
extends RefCounted

## 换装贴图图集. 低模人形共用一套网格, 换衣服 = 重画这张 512x512 图集 + 换图集纹理.
## 图集分区与低模 UV 一一对应: 头部(脸与头发) / 上装(躯干) / 袖子 / 皮肤 / 裤子 / 鞋.
## 上装细节 (领口, 门襟, 口袋, 双排扣, 领带, 抽绳, 围裙) 全部画在贴图里, 不单独建模.
## 只有帽子, 眼镜, 口罩这类立体装饰才用独立网格.

const SIZE := 512

const HEAD_RECT := Rect2i(0, 0, 224, 192)
const TORSO_RECT := Rect2i(224, 0, 288, 224)
const SLEEVE_RECT := Rect2i(0, 192, 128, 96)
const SKIN_RECT := Rect2i(128, 192, 96, 96)
const PANTS_RECT := Rect2i(224, 224, 288, 128)
const SHOE_RECT := Rect2i(0, 288, 128, 128)
const GLOVE_RECT := Rect2i(128, 352, 128, 96)

const HAIR := Color("3a3230")
const EYE := Color("232a31")
const CHEF_SCARF := Color("b23a3a")
const SUIT_SHIRT := Color("eef1f4")
const SUIT_TIE := Color("8a2f36")
const BUTTON := Color("39424b")
const APRON := Color("f4f1ea")


static func uv_of(px: Rect2i) -> Rect2:
	return Rect2(
		float(px.position.x) / float(SIZE),
		float(px.position.y) / float(SIZE),
		float(px.size.x) / float(SIZE),
		float(px.size.y) / float(SIZE)
	)


static func hand_rect(upper_item: Dictionary) -> Rect2i:
	## 保安制服配黑手套, 其余上装手部沿用肤色区.
	if str(upper_item.get("style", "")) == "guard":
		return GLOVE_RECT
	return SKIN_RECT


static func build(look: Dictionary) -> ImageTexture:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color("ffffff"))
	var head_item := Clothing.by_id("head", str(look.get("head", "")))
	var upper_item := Clothing.by_id("upper", str(look.get("upper", "")))
	var lower_item := Clothing.by_id("lower", str(look.get("lower", "")))
	var skin: Color = head_item.get("color", Color("f0d9bc"))
	var deco_id := str(look.get("deco", "none"))

	_paint_head(img, skin, head_item)
	_paint_torso(img, upper_item, deco_id)
	_paint_sleeve(img, upper_item)
	_paint_skin(img, skin)
	_paint_glove(img, upper_item)
	_paint_pants(img, lower_item)
	_paint_shoe(img, lower_item)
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


static func _paint_head(img: Image, skin: Color, head_item: Dictionary) -> void:
	var r := HEAD_RECT
	var guard := str(head_item.get("style", "")) == "guard"
	var hair: Color = head_item.get("hair", HAIR)
	var long_hair := bool(head_item.get("long_hair", false))
	img.fill_rect(r, skin)

	# 短发: 顶部, 后脑与两侧, 鬓角
	_fill(img, r, 0.0, 0.0, 1.0, 0.30, hair)
	_fill(img, r, 0.0, 0.30, 0.27, 0.66, hair)
	_fill(img, r, 0.73, 0.30, 1.0, 0.66, hair)
	_fill(img, r, 0.27, 0.30, 0.30, 0.50, hair)
	_fill(img, r, 0.70, 0.30, 0.73, 0.50, hair)
	if long_hair:
		# 长发: 后脑与两侧一直垂到耳下, 正面留出脸
		_fill(img, r, 0.0, 0.66, 0.27, 0.86, hair)
		_fill(img, r, 0.73, 0.66, 1.0, 0.86, hair)
		_fill(img, r, 0.27, 0.50, 0.305, 0.62, hair.darkened(0.10))
		_fill(img, r, 0.695, 0.50, 0.73, 0.62, hair.darkened(0.10))
	# 发际线阴影
	_fill(img, r, 0.30, 0.30, 0.70, 0.325, hair.darkened(0.12))

	if guard:
		# 警卫: 更浓的方眉, 压低的眼线, 抿直的嘴与下巴胡青
		var brow := Color("23201e")
		_fill(img, r, 0.404, 0.438, 0.478, 0.462, brow)
		_fill(img, r, 0.404, 0.452, 0.438, 0.474, brow)
		_fill(img, r, 0.522, 0.438, 0.596, 0.462, brow)
		_fill(img, r, 0.562, 0.452, 0.596, 0.474, brow)
		_fill(img, r, 0.422, 0.503, 0.466, 0.572, EYE)
		_fill(img, r, 0.534, 0.503, 0.578, 0.572, EYE)
		_fill(img, r, 0.428, 0.512, 0.444, 0.534, Color("ffffff"))
		_fill(img, r, 0.540, 0.512, 0.556, 0.534, Color("ffffff"))
		_fill(img, r, 0.458, 0.772, 0.542, 0.786, Color("8d5c50"))
		_fill(img, r, 0.41, 0.735, 0.59, 0.792, skin.darkened(0.06))
		return

	# 眼睛: 深色竖条加左上高光
	_fill(img, r, 0.415, 0.49, 0.475, 0.585, EYE)
	_fill(img, r, 0.525, 0.49, 0.585, 0.585, EYE)
	_fill(img, r, 0.425, 0.505, 0.445, 0.53, Color("ffffff"))
	_fill(img, r, 0.535, 0.505, 0.555, 0.53, Color("ffffff"))
	# 眉毛
	var brow := hair.darkened(0.08)
	_fill(img, r, 0.412, 0.435, 0.480, 0.455, brow)
	_fill(img, r, 0.520, 0.435, 0.588, 0.455, brow)
	# 腮红
	var blush := skin.lerp(Color("d98f8f"), 0.36)
	_fill(img, r, 0.355, 0.625, 0.405, 0.655, blush)
	_fill(img, r, 0.595, 0.625, 0.645, 0.655, blush)
	# 嘴
	_fill(img, r, 0.475, 0.765, 0.525, 0.790, skin.lerp(Color("a8584f"), 0.7))


static func _paint_torso(img: Image, upper: Dictionary, deco_id: String) -> void:
	var r := TORSO_RECT
	var base: Color = upper.get("color", Color("5a7f9c"))
	var style := str(upper.get("style", "work"))
	var dark := base.darkened(0.22)
	var deeper := base.darkened(0.36)
	var light := base.lightened(0.42)

	img.fill_rect(r, base)
	# 侧面与背面压暗, 给低模一点体积感
	_fill(img, r, 0.25, 0.0, 0.375, 1.0, base.darkened(0.07))
	_fill(img, r, 0.625, 0.0, 0.75, 1.0, base.darkened(0.10))
	_fill(img, r, 0.75, 0.0, 1.0, 1.0, base.darkened(0.15))
	_fill(img, r, 0.0, 0.0, 0.25, 1.0, base.darkened(0.15))

	match style:
		"work":
			_fill(img, r, 0.405, 0.0, 0.595, 0.085, dark)
			_fill(img, r, 0.492, 0.06, 0.508, 1.0, dark)
			_fill(img, r, 0.545, 0.30, 0.608, 0.31, dark)
			_fill(img, r, 0.545, 0.30, 0.552, 0.41, dark)
			_fill(img, r, 0.601, 0.30, 0.608, 0.41, dark)
			_fill(img, r, 0.545, 0.40, 0.608, 0.41, dark)
			_fill(img, r, 0.412, 0.27, 0.462, 0.335, light)
			_fill(img, r, 0.375, 0.955, 0.625, 1.0, dark)
		"hoodie":
			_fill(img, r, 0.39, 0.0, 0.61, 0.145, dark)
			_fill(img, r, 0.435, 0.0, 0.565, 0.10, deeper)
			_fill(img, r, 0.462, 0.145, 0.478, 0.365, light)
			_fill(img, r, 0.522, 0.145, 0.538, 0.365, light)
			_fill(img, r, 0.41, 0.70, 0.59, 0.90, dark)
			_fill(img, r, 0.425, 0.72, 0.575, 0.93, base.darkened(0.07))
			_fill(img, r, 0.375, 0.95, 0.625, 1.0, dark)
		"chef":
			_fill(img, r, 0.405, 0.02, 0.595, 0.075, base.darkened(0.12))
			for row in [0.26, 0.43, 0.60]:
				for cu in [0.455, 0.545]:
					_fill(img, r, cu - 0.014, row, cu + 0.014, row + 0.045, BUTTON)
			_fill(img, r, 0.405, 0.075, 0.595, 0.165, CHEF_SCARF)
			_fill(img, r, 0.478, 0.15, 0.522, 0.235, CHEF_SCARF.darkened(0.12))
			_fill(img, r, 0.375, 0.96, 0.625, 1.0, base.darkened(0.10))
		"suit":
			_fill(img, r, 0.452, 0.02, 0.548, 0.30, SUIT_SHIRT)
			_fill(img, r, 0.468, 0.30, 0.532, 0.48, SUIT_SHIRT)
			_fill(img, r, 0.395, 0.02, 0.452, 0.34, base.lightened(0.12))
			_fill(img, r, 0.548, 0.02, 0.605, 0.34, base.lightened(0.12))
			_fill(img, r, 0.484, 0.14, 0.516, 0.52, SUIT_TIE)
			_fill(img, r, 0.476, 0.09, 0.524, 0.15, SUIT_TIE.darkened(0.12))
			_fill(img, r, 0.492, 0.56, 0.508, 0.595, Color("111417"))
			_fill(img, r, 0.492, 0.70, 0.508, 0.735, Color("111417"))
		"guard":
			var gold := Color("e8c04a")
			var black := Color("12161c")
			# 肩部育克与领口
			_fill(img, r, 0.32, 0.0, 0.68, 0.055, dark)
			_fill(img, r, 0.425, 0.03, 0.475, 0.105, base.lightened(0.12))
			_fill(img, r, 0.525, 0.03, 0.575, 0.105, base.lightened(0.12))
			# 黑领带
			_fill(img, r, 0.478, 0.055, 0.522, 0.115, black)
			_fill(img, r, 0.486, 0.105, 0.514, 0.47, black)
			_fill(img, r, 0.492, 0.10, 0.508, 0.47, black.lightened(0.10))
			# 门襟与纽扣
			_fill(img, r, 0.492, 0.10, 0.508, 0.87, dark)
			for row in [0.21, 0.36, 0.51, 0.66, 0.80]:
				_fill(img, r, 0.489, row, 0.511, row + 0.026, Color("0e1218"))
			# 黄色肩章, 落在两肩顶部
			for cu in [0.168, 0.748]:
				_fill(img, r, cu, 0.012, cu + 0.084, 0.058, gold)
				_fill(img, r, cu + 0.034, 0.026, cu + 0.052, 0.048, Color("1c2630"))
			# 双胸袋
			for cu in [0.372, 0.548]:
				_fill(img, r, cu, 0.27, cu + 0.08, 0.40, base.lightened(0.05))
				_fill(img, r, cu, 0.27, cu + 0.08, 0.298, dark)
				_fill(img, r, cu + 0.032, 0.352, cu + 0.048, 0.372, gold)
			# 金色盾徽, 人物左胸
			_fill(img, r, 0.574, 0.145, 0.634, 0.218, gold)
			_fill(img, r, 0.587, 0.16, 0.621, 0.203, Color("c3972f"))
			_fill(img, r, 0.597, 0.172, 0.611, 0.192, Color("f8e08a"))
			# 黑色装备腰带与金扣
			_fill(img, r, 0.0, 0.86, 1.0, 0.94, black)
			_fill(img, r, 0.452, 0.852, 0.548, 0.948, gold)
			_fill(img, r, 0.474, 0.874, 0.526, 0.926, Color("191d24"))
			_fill(img, r, 0.30, 0.84, 0.36, 0.95, black.lightened(0.12))
			_fill(img, r, 0.64, 0.84, 0.70, 0.95, black.lightened(0.12))
			_fill(img, r, 0.0, 0.955, 1.0, 1.0, base.darkened(0.16))
		"waiter":
			# 服务员与接待员: 白衬衫外罩马甲, 领口打领结, 中间露出白衬衫前襟
			var vest: Color = upper.get("vest", Color("222831"))
			var vest_edge := vest.darkened(0.18)
			# 领口白衬衫
			_fill(img, r, 0.435, 0.02, 0.565, 0.115, base)
			# 马甲左右两片, 肩部与下摆连成整片
			_fill(img, r, 0.0, 0.035, 1.0, 0.075, vest)
			_fill(img, r, 0.0, 0.075, 0.375, 1.0, vest)
			_fill(img, r, 0.625, 0.075, 1.0, 1.0, vest)
			_fill(img, r, 0.375, 0.075, 0.432, 0.245, vest)
			_fill(img, r, 0.568, 0.075, 0.625, 0.245, vest)
			# V 领翻边
			_fill(img, r, 0.432, 0.075, 0.448, 0.245, vest_edge)
			_fill(img, r, 0.552, 0.075, 0.568, 0.245, vest_edge)
			_fill(img, r, 0.375, 0.245, 0.625, 0.262, vest_edge)
			# 白衬衫前襟与纽扣
			_fill(img, r, 0.448, 0.115, 0.552, 0.245, base.lightened(0.06))
			_fill(img, r, 0.466, 0.245, 0.534, 0.985, base.lightened(0.04))
			_fill(img, r, 0.494, 0.25, 0.506, 0.97, base.darkened(0.14))
			for row in [0.36, 0.52, 0.68, 0.84]:
				_fill(img, r, 0.482, row, 0.518, row + 0.026, Color("39424b"))
			# 马甲扣子
			for row in [0.34, 0.50, 0.66]:
				_fill(img, r, 0.440, row, 0.458, row + 0.022, vest_edge)
				_fill(img, r, 0.542, row, 0.560, row + 0.022, vest_edge)
			# 黑色领结
			_fill(img, r, 0.438, 0.108, 0.486, 0.178, Color("14171c"))
			_fill(img, r, 0.514, 0.108, 0.562, 0.178, Color("14171c"))
			_fill(img, r, 0.478, 0.122, 0.522, 0.164, Color("2b3038"))
			_fill(img, r, 0.0, 0.965, 1.0, 1.0, vest.darkened(0.20))

	if deco_id == "apron":
		# 围裙画在躯干贴图上: 胸片 + 腰带
		_fill(img, r, 0.43, 0.20, 0.57, 1.0, APRON)
		_fill(img, r, 0.43, 0.20, 0.57, 0.218, APRON.darkened(0.14))
		_fill(img, r, 0.25, 0.60, 0.75, 0.645, APRON.darkened(0.08))
		_fill(img, r, 0.0, 0.60, 0.25, 0.645, APRON.darkened(0.14))
		_fill(img, r, 0.75, 0.60, 1.0, 0.645, APRON.darkened(0.14))
		_fill(img, r, 0.47, 0.71, 0.53, 0.745, APRON.darkened(0.18))


static func _paint_sleeve(img: Image, upper: Dictionary) -> void:
	var r := SLEEVE_RECT
	var base: Color = upper.get("color", Color("5a7f9c"))
	var style := str(upper.get("style", "work"))
	img.fill_rect(r, base)
	_fill(img, r, 0.0, 0.0, 0.25, 1.0, base.darkened(0.12))
	_fill(img, r, 0.75, 0.0, 1.0, 1.0, base.darkened(0.08))
	# 袖口
	var cuff := base.darkened(0.18)
	if style == "chef":
		cuff = base.darkened(0.10)
	elif style == "suit":
		cuff = base.darkened(0.16)
	elif style == "guard":
		cuff = Color("1a2230")
	elif style == "waiter":
		cuff = base.darkened(0.12)
		# 马甲袖窿包边: 上臂根部一圈深色
		var vest_col: Color = upper.get("vest", Color("222831"))
		_fill(img, r, 0.0, 0.0, 1.0, 0.09, vest_col)
	_fill(img, r, 0.0, 0.84, 1.0, 0.94, cuff)
	if style == "guard":
		# 上臂外侧黄色臂章
		_fill(img, r, 0.44, 0.16, 0.56, 0.36, Color("e8c04a"))
		_fill(img, r, 0.475, 0.21, 0.525, 0.31, Color("263e63"))


static func _paint_skin(img: Image, skin: Color) -> void:
	img.fill_rect(SKIN_RECT, skin)


static func _paint_glove(img: Image, upper: Dictionary) -> void:
	var r := GLOVE_RECT
	if str(upper.get("style", "")) == "guard":
		img.fill_rect(r, Color("141920"))
		_fill(img, r, 0.0, 0.0, 1.0, 0.16, Color("0d1116"))
		_fill(img, r, 0.38, 0.30, 0.62, 0.60, Color("1c232c"))
		return
	img.fill_rect(r, Color("ffffff"))


static func _paint_pants(img: Image, lower: Dictionary) -> void:
	var r := PANTS_RECT
	var base: Color = lower.get("color", Color("3f4d5c"))
	img.fill_rect(r, base)
	_fill(img, r, 0.0, 0.0, 0.25, 1.0, base.darkened(0.14))
	_fill(img, r, 0.75, 0.0, 1.0, 1.0, base.darkened(0.14))
	_fill(img, r, 0.25, 0.0, 0.375, 1.0, base.darkened(0.06))
	_fill(img, r, 0.625, 0.0, 0.75, 1.0, base.darkened(0.09))
	# 中缝
	_fill(img, r, 0.494, 0.0, 0.506, 1.0, base.darkened(0.16))
	if str(lower.get("style", "")) == "guard":
		# 警卫长裤只有深色侧袋, 腰带与金扣由上衣下摆负责, 避免小腿重复出现腰带图案
		for cu in [0.18, 0.72]:
			_fill(img, r, cu, 0.24, cu + 0.10, 0.44, base.darkened(0.16))
			_fill(img, r, cu, 0.24, cu + 0.10, 0.265, base.darkened(0.30))


static func _paint_shoe(img: Image, lower: Dictionary) -> void:
	var r := SHOE_RECT
	var style := str(lower.get("style", "work"))
	if style == "guard":
		var boot := Color("15181e")
		img.fill_rect(r, boot)
		_fill(img, r, 0.0, 0.82, 1.0, 1.0, Color("0b0d11"))
		_fill(img, r, 0.38, 0.0, 0.62, 0.10, boot.lightened(0.22))
		for row in [0.24, 0.36, 0.48]:
			_fill(img, r, 0.42, row, 0.58, row + 0.035, Color("4a5462"))
		return
	var base := Color("22272d") if style != "suit" else Color("121418")
	img.fill_rect(r, base)
	# 鞋底
	_fill(img, r, 0.0, 0.76, 1.0, 1.0, Color("dfe3e7"))
	# 鞋带
	_fill(img, r, 0.43, 0.22, 0.57, 0.29, Color("eef1f4"))
	_fill(img, r, 0.43, 0.38, 0.57, 0.45, Color("eef1f4"))
	# 鞋头高光
	_fill(img, r, 0.40, 0.0, 0.60, 0.09, base.lightened(0.18))