class_name Clothing
extends RefCounted

## 服装与装饰单品表. 纯数据, 不依赖渲染.
## 槽位: 头部(肤色) / 上装 / 下装 / 装饰(帽子, 眼镜, 口罩, 围裙).
## 存档只存单品 id, 读档时由 resolve_look 回退到默认单品, 老存档不会把人物变空.

const SLOTS := ["head", "upper", "lower", "deco"]
const SLOT_NAMES := {"head": "头部", "upper": "上装", "lower": "下装", "deco": "装饰"}

const DEFAULT_LOOK := {
	"head": "skin_1",
	"upper": "u_work_0",
	"lower": "l_work_0",
	"deco": "none",
}

## 狗警卫人形态专用搭配: 与玩家同一通模, 只换这套隐藏单品.
const GUARD_LOOK := {
	"head": "skin_guard",
	"upper": "u_guard_0",
	"lower": "l_guard_0",
	"deco": "guardCap",
}

## 餐厅服务员与前台接待员的统一制服搭配, 同样是隐藏单品, 不出现在玩家抽屉里.
const WAITER_LOOK := {
	"head": "skin_1",
	"upper": "u_waiter_0",
	"lower": "l_suit_0",
	"deco": "none",
}

const HOST_LOOK := {
	"head": "d_head_4",
	"upper": "u_host_0",
	"lower": "l_suit_0",
	"deco": "none",
}

const HEAD := [
	{"id": "skin_0", "name": "肤色·浅", "color": Color("d9c3a5")},
	{"id": "skin_1", "name": "肤色·白", "color": Color("f0d9bc")},
	{"id": "skin_2", "name": "肤色·小麦", "color": Color("b98f6b")},
	{"id": "skin_3", "name": "肤色·深", "color": Color("8a6a4f")},
	{"id": "skin_guard", "name": "警卫面容", "color": Color("e3b894"), "style": "guard", "hidden": true},
]

const UPPER := [
	{"id": "u_work_0", "name": "工装·蓝", "style": "work", "color": Color("5a7f9c")},
	{"id": "u_work_1", "name": "工装·墨绿", "style": "work", "color": Color("4a5f52")},
	{"id": "u_work_2", "name": "工装·砖红", "style": "work", "color": Color("8a5a52")},
	{"id": "u_hoodie_0", "name": "卫衣·暖橙", "style": "hoodie", "color": Color("d9853f")},
	{"id": "u_chef_0", "name": "厨师服", "style": "chef", "color": Color("f1f4f7")},
	{"id": "u_suit_0", "name": "西装·黑", "style": "suit", "color": Color("2b2f36")},
	{"id": "u_guard_0", "name": "保安制服", "style": "guard", "color": Color("263e63"), "hidden": true},
]

const LOWER := [
	{"id": "l_work_0", "name": "工装裤·蓝灰", "style": "work", "color": Color("3f4d5c")},
	{"id": "l_work_1", "name": "工装裤·深蓝", "style": "work", "color": Color("2c3844")},
	{"id": "l_work_2", "name": "工装裤·浅灰", "style": "work", "color": Color("5d6b78")},
	{"id": "l_work_3", "name": "工装裤·卡其", "style": "work", "color": Color("8a7a5c")},
	{"id": "l_suit_0", "name": "西裤·黑", "style": "suit", "color": Color("24272c")},
	{"id": "l_guard_0", "name": "保安长裤", "style": "guard", "color": Color("1d2f4f"), "hidden": true},
]

const DECO := [
	{"id": "none", "name": "无"},
	{"id": "chefHat", "name": "厨师帽", "color": Color("f7f9fb")},
	{"id": "cap", "name": "鸭舌帽", "color": Color("2f4a68")},
	{"id": "glasses", "name": "黑框眼镜", "color": Color("1c242c")},
	{"id": "mask", "name": "口罩", "color": Color("e9eef2")},
	{"id": "apron", "name": "围裙", "color": Color("f4f1ea")},
	{"id": "guardCap", "name": "狗耳保安帽", "color": Color("263e63"), "hidden": true},
]

## 以下为食客与店员专用的隐藏单品: 数量多, 颜色与样式各不相同, 只用于 NPC 随机搭配与统一制服.
const DINER_HEAD := [
	{"id": "d_head_0", "name": "食客·棕发", "color": Color("f0d9bc"), "hair": Color("4a3223"), "hidden": true},
	{"id": "d_head_1", "name": "食客·黑发", "color": Color("e3bf9d"), "hair": Color("221d1c"), "hidden": true},
	{"id": "d_head_2", "name": "食客·长发", "color": Color("d9c3a5"), "hair": Color("5e3d28"), "long_hair": true, "hidden": true},
	{"id": "d_head_3", "name": "食客·深肤色", "color": Color("9a7458"), "hair": Color("1b1817"), "hidden": true},
	{"id": "d_head_4", "name": "食客·橘发", "color": Color("f4dcc4"), "hair": Color("b56a35"), "hidden": true},
	{"id": "d_head_5", "name": "食客·银发", "color": Color("e6c8aa"), "hair": Color("8f9399"), "long_hair": true, "hidden": true},
	{"id": "d_head_6", "name": "食客·栗发", "color": Color("c79d78"), "hair": Color("3a2a22"), "hidden": true},
	{"id": "d_head_7", "name": "食客·金发", "color": Color("f2ddc6"), "hair": Color("d8b25c"), "hidden": true},
]

const DINER_UPPER := [
	{"id": "d_up_0", "name": "工装·湖蓝", "style": "work", "color": Color("4f8394"), "hidden": true},
	{"id": "d_up_1", "name": "工装·橄榄", "style": "work", "color": Color("7c8a4e"), "hidden": true},
	{"id": "d_up_2", "name": "卫衣·正红", "style": "hoodie", "color": Color("c8473f"), "hidden": true},
	{"id": "d_up_3", "name": "卫衣·牛仔蓝", "style": "hoodie", "color": Color("5d7fc4"), "hidden": true},
	{"id": "d_up_4", "name": "卫衣·薄荷", "style": "hoodie", "color": Color("58a37a"), "hidden": true},
	{"id": "d_up_5", "name": "卫衣·葡萄紫", "style": "hoodie", "color": Color("8b6bc4"), "hidden": true},
	{"id": "d_up_6", "name": "西装·炭灰", "style": "suit", "color": Color("3a4250"), "hidden": true},
	{"id": "d_up_7", "name": "西装·咖棕", "style": "suit", "color": Color("6a5240"), "hidden": true},
	{"id": "d_up_8", "name": "衬衫·鹅黄", "style": "work", "color": Color("e3b54c"), "hidden": true},
	{"id": "d_up_9", "name": "工装·莓红", "style": "work", "color": Color("a85772"), "hidden": true},
	{"id": "d_up_10", "name": "卫衣·墨黑", "style": "hoodie", "color": Color("30343c"), "hidden": true},
	{"id": "d_up_11", "name": "厨师服·米杏", "style": "chef", "color": Color("ecdfc8"), "hidden": true},
	{"id": "u_waiter_0", "name": "服务员制服", "style": "waiter", "color": Color("f4f6f8"), "vest": Color("222831"), "hidden": true},
	{"id": "u_host_0", "name": "接待员制服", "style": "waiter", "color": Color("f4f6f8"), "vest": Color("7d2f3a"), "hidden": true},
]

const DINER_LOWER := [
	{"id": "d_lo_0", "name": "长裤·藏青", "style": "work", "color": Color("2e3d52"), "hidden": true},
	{"id": "d_lo_1", "name": "长裤·咖啡", "style": "work", "color": Color("5c4a3a"), "hidden": true},
	{"id": "d_lo_2", "name": "长裤·浅灰", "style": "work", "color": Color("7c8794"), "hidden": true},
	{"id": "d_lo_3", "name": "长裤·卡其", "style": "work", "color": Color("9a8763"), "hidden": true},
	{"id": "d_lo_4", "name": "西裤·墨黑", "style": "suit", "color": Color("1f2228"), "hidden": true},
	{"id": "d_lo_5", "name": "西裤·深紫", "style": "suit", "color": Color("3d3a4a"), "hidden": true},
	{"id": "d_lo_6", "name": "长裤·墨绿", "style": "work", "color": Color("44594e"), "hidden": true},
	{"id": "d_lo_7", "name": "长裤·酒红", "style": "work", "color": Color("6e3d42"), "hidden": true},
]

const DINER_DECO := [
	{"id": "d_cap_0", "name": "鸭舌帽·酒红", "style": "cap", "color": Color("9c3b3b"), "hidden": true},
	{"id": "d_cap_1", "name": "鸭舌帽·墨绿", "style": "cap", "color": Color("3f7a55"), "hidden": true},
	{"id": "d_cap_2", "name": "鸭舌帽·姜黄", "style": "cap", "color": Color("d49a3a"), "hidden": true},
	{"id": "d_beanie_0", "name": "毛线帽·藏蓝", "style": "beanie", "color": Color("2f4a68"), "hidden": true},
	{"id": "d_beanie_1", "name": "毛线帽·砖红", "style": "beanie", "color": Color("b0453c"), "hidden": true},
	{"id": "d_beanie_2", "name": "毛线帽·麦黄", "style": "beanie", "color": Color("d9c36a"), "hidden": true},
	{"id": "d_beret_0", "name": "贝雷帽·酒红", "style": "beret", "color": Color("8a3b45"), "hidden": true},
	{"id": "d_beret_1", "name": "贝雷帽·墨蓝", "style": "beret", "color": Color("38465c"), "hidden": true},
	{"id": "d_glasses_0", "name": "金丝眼镜", "style": "glasses", "color": Color("c9a23e"), "hidden": true},
	{"id": "d_mask_0", "name": "浅蓝口罩", "style": "mask", "color": Color("c7d8e4"), "hidden": true},
]


static func items(slot: String) -> Array:
	match slot:
		"head":
			return HEAD + DINER_HEAD
		"upper":
			return UPPER + DINER_UPPER
		"lower":
			return LOWER + DINER_LOWER
		"deco":
			return DECO + DINER_DECO
	return []


static func visible_items(slot: String) -> Array:
	## 皮肤抽屉只展示玩家可用单品, 带 hidden 标记的警卫专属单品不露出.
	var result: Array = []
	for item in items(slot):
		if not bool(item.get("hidden", false)):
			result.append(item)
	return result


static func by_id(slot: String, id: String) -> Dictionary:
	var list := items(slot)
	for item in list:
		if item["id"] == id:
			return item
	if list.is_empty():
		return {}
	return list[0]


static func resolve_look(raw: Dictionary) -> Dictionary:
	var look := {}
	for slot in SLOTS:
		var want := str(raw.get(slot, ""))
		var found := ""
		for item in items(slot):
			if item["id"] == want:
				found = want
				break
		if found == "":
			found = DEFAULT_LOOK[slot]
		look[slot] = found
	return look


static func describe(look: Dictionary) -> String:
	var names: PackedStringArray = []
	for slot in SLOTS:
		var item := by_id(slot, str(look.get(slot, "")))
		names.append(str(item.get("name", "无")))
	return " / ".join(names)