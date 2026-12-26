class_name Items
extends RefCounted

## 道具定义表 (纯数据, 不含节点). 实例统一是字典 {"id": String, "uses": int}, 打包食物额外带 "packed": true.
## kind 取值: food 食物 / weapon 武器 / tool 工具 / misc 杂项.
## 守卫佩装约定: 普通警卫随机 警棍 或 拳套, 大门警卫固定 电棍 (威力与眩晕更强), 狗警卫 电棍 加 30 发手枪.

const KIND_FOOD := "food"
const KIND_WEAPON := "weapon"
const KIND_TOOL := "tool"
const KIND_MISC := "misc"
const KIND_KEY := "key"

const DEFS := {
	"food_roast": {
		"name": "打包的香烤整鸡", "short": "烤鸡", "kind": KIND_FOOD, "max_uses": 3,
		"damage": 0, "stun": 0.0, "color": Color(0.75, 0.48, 0.20),
		"desc": "从餐桌上打包的香烤整鸡，还冒着热气。拿在手上按左键吃一口。",
	},
	"food_soup": {
		"name": "打包的奶油蘑菇汤", "short": "浓汤", "kind": KIND_FOOD, "max_uses": 2,
		"damage": 0, "stun": 0.0, "color": Color(0.91, 0.81, 0.60),
		"desc": "装在打包盒里的奶油蘑菇汤。拿在手上按左键喝一口。",
	},
	"food_salad": {
		"name": "打包的田园沙拉", "short": "沙拉", "kind": KIND_FOOD, "max_uses": 2,
		"damage": 0, "stun": 0.0, "color": Color(0.31, 0.60, 0.27),
		"desc": "装在打包盒里的田园沙拉。拿在手上按左键吃一口。",
	},
	"food_cake": {
		"name": "打包的草莓蛋糕", "short": "蛋糕", "kind": KIND_FOOD, "max_uses": 3,
		"damage": 0, "stun": 0.0, "color": Color(0.84, 0.28, 0.36),
		"desc": "装在打包盒里的草莓蛋糕。拿在手上按左键吃一口。",
	},
	"food_drink": {
		"name": "鲜榨橙汁", "short": "橙汁", "kind": KIND_FOOD, "max_uses": 1,
		"damage": 0, "stun": 0.0, "color": Color(0.94, 0.60, 0.18),
		"desc": "一杯鲜榨橙汁，爽口解腻。拿在手上按左键喝掉。",
	},
	"food_steak": {
		"name": "打包的铁板牛排", "short": "牛排", "kind": KIND_FOOD, "max_uses": 3,
		"damage": 0, "stun": 0.0, "color": Color(0.42, 0.24, 0.16),
		"desc": "从餐桌上打包的铁板牛排。拿在手上按左键吃一口。",
	},
	"apple": {
		"name": "苹果", "short": "苹果", "kind": KIND_FOOD, "max_uses": 1,
		"damage": 0, "stun": 0.0, "color": Color(0.82, 0.20, 0.18),
		"desc": "一颗洗干净的苹果，随手垫垫肚子。拿在手上按左键吃掉。",
	},
	"baton": {
		"name": "警棍", "short": "警棍", "kind": KIND_WEAPON, "max_uses": 12,
		"damage": 15, "stun": 1.0, "color": Color(0.16, 0.18, 0.21),
		"desc": "普通警卫的标配，重击可造成眩晕。",
	},
	"glove": {
		"name": "战术拳套", "short": "拳套", "kind": KIND_WEAPON, "max_uses": 16,
		"damage": 11, "stun": 0.4, "color": Color(0.12, 0.16, 0.28),
		"desc": "普通警卫的近战装备，出拳快且附带击退。",
	},
	"stun_baton": {
		"name": "电棍", "short": "电棍", "kind": KIND_WEAPON, "max_uses": 10,
		"damage": 20, "stun": 2.2, "color": Color(0.13, 0.13, 0.15),
		"desc": "大门警卫佩带的电棍，威力与眩晕都明显更强。",
	},
	"pistol": {
		"name": "警卫手枪", "short": "手枪", "kind": KIND_WEAPON, "max_uses": 30,
		"damage": 14, "stun": 0.0, "color": Color(0.20, 0.20, 0.23),
		"desc": "狗警卫的配枪，弹匣 30 发。",
	},
	"plate": {
		"name": "瓷餐盘", "short": "餐盘", "kind": KIND_WEAPON, "max_uses": 4,
		"damage": 16, "stun": 0.3, "color": Color(0.93, 0.94, 0.95),
		"desc": "从桌上顺来的瓷餐盘，拍人挺疼。",
	},
	"bottle": {
		"name": "玻璃酒瓶", "short": "酒瓶", "kind": KIND_WEAPON, "max_uses": 1,
		"damage": 26, "stun": 0.6, "color": Color(0.16, 0.36, 0.22),
		"desc": "一次性武器，砸中就碎。",
	},
	"pan": {
		"name": "小平底锅", "short": "平底锅", "kind": KIND_WEAPON, "max_uses": 8,
		"damage": 24, "stun": 0.8, "color": Color(0.17, 0.17, 0.19),
		"desc": "后厨顺来的小平底锅，又沉又硬。",
	},
	"key_main": {
		"name": "大门钥匙", "short": "大门钥匙", "kind": KIND_KEY, "max_uses": 1,
		"damage": 0, "stun": 0.0, "color": Color(0.85, 0.68, 0.24),
		"desc": "大门警卫随身携带的黄铜钥匙，用来给大门上锁与解锁。",
	},
	"key_west": {
		"name": "西暗区钥匙", "short": "西区钥匙", "kind": KIND_KEY, "max_uses": 1,
		"damage": 0, "stun": 0.0, "color": Color(0.72, 0.55, 0.22),
		"desc": "餐区 A 通往西暗区的暗门钥匙，警卫身上偶尔能摸到。",
	},
	"key_east": {
		"name": "东暗区钥匙", "short": "东区钥匙", "kind": KIND_KEY, "max_uses": 1,
		"damage": 0, "stun": 0.0, "color": Color(0.72, 0.55, 0.22),
		"desc": "餐区 B 通往东暗区的暗门钥匙，警卫身上偶尔能摸到。",
	},
}

## 桌上菜品 kind 到打包食物 id 的映射, 打包后的使用次数等于剩余口数.
const DISH_TO_FOOD := {
	"roast": "food_roast",
	"soup": "food_soup",
	"salad": "food_salad",
	"cake": "food_cake",
	"drink": "food_drink",
	"steak": "food_steak",
}

const ROLE_GUARD := "guard"
const ROLE_GATE_GUARD := "gate_guard"
const ROLE_DOG_BOSS := "dog_boss"

const GUARD_WEAPON_POOL := ["baton", "glove"]
const GATE_GUARD_WEAPON := "stun_baton"
const DOG_BOSS_WEAPON := "stun_baton"
const DOG_BOSS_GUN := "pistol"
const DOG_BOSS_AMMO := 30
const DINER_ITEM_POOL := ["apple", "bottle", "plate", "pan", "food_cake", "food_drink"]


static func def(id: String) -> Dictionary:
	return DEFS.get(id, DEFS["apple"])


static func has(id: String) -> bool:
	return DEFS.has(id)


static func make_instance(id: String, overrides: Dictionary = {}) -> Dictionary:
	var d := def(id)
	var inst := {"id": id, "uses": int(d.get("max_uses", 1))}
	for key in overrides.keys():
		inst[key] = overrides[key]
	return inst


static func display_name(inst) -> String:
	if inst == null:
		return "空"
	return str(def(str(inst.get("id", ""))).get("name", "未知道具"))


static func short_name(inst) -> String:
	if inst == null:
		return "空"
	return str(def(str(inst.get("id", ""))).get("short", "?" ))


static func describe(inst) -> String:
	if inst == null:
		return "空栏位。"
	var d := def(str(inst.get("id", "")))
	var text := str(d.get("desc", ""))
	if int(d.get("max_uses", 1)) > 1 or int(inst.get("uses", 1)) > 1:
		text += "\n剩余次数：%d" % int(inst.get("uses", 1))
	return text


static func is_food(inst) -> bool:
	return inst != null and str(def(str(inst.get("id", ""))).get("kind", "")) == KIND_FOOD


static func is_weapon(inst) -> bool:
	return inst != null and str(def(str(inst.get("id", ""))).get("kind", "")) == KIND_WEAPON


static func is_packed(inst) -> bool:
	return inst != null and bool(inst.get("packed", false))


static func is_key(inst) -> bool:
	return inst != null and str(def(str(inst.get("id", ""))).get("kind", "")) == KIND_KEY


static func is_contraband(inst) -> bool:
	## 警卫会主动捡走掉在地上的违禁物: 武器与钥匙.
	if inst == null:
		return false
	var kind := str(def(str(inst.get("id", ""))).get("kind", ""))
	return kind == KIND_WEAPON or kind == KIND_KEY


static func guard_keys(role: String, rng: RandomNumberGenerator) -> Array:
	## 大门警卫必带大门钥匙; 普通警卫概率携带一把暗门钥匙 (西或东).
	var list: Array = []
	if role == ROLE_GATE_GUARD:
		list.append(make_instance("key_main"))
	elif role == ROLE_GUARD and rng.randf() < ActorTuning.GUARD_KEY_CHANCE:
		list.append(make_instance("key_west" if rng.randf() < 0.5 else "key_east"))
	return list


static func packed_food_from_dish(dish_kind: String, bites: int) -> Dictionary:
	var food_id := str(DISH_TO_FOOD.get(dish_kind, "food_roast"))
	return make_instance(food_id, {"uses": maxi(bites, 1), "packed": true})


static func guard_loadout(role: String, rng: RandomNumberGenerator) -> Array:
	## 普通警卫随机 警棍/拳套; 大门警卫 电棍; 狗警卫 电棍加 30 发手枪.
	var list: Array = []
	match role:
		ROLE_GUARD:
			var pick: String = GUARD_WEAPON_POOL[rng.randi_range(0, GUARD_WEAPON_POOL.size() - 1)]
			list.append(make_instance(pick))
		ROLE_GATE_GUARD:
			list.append(make_instance(GATE_GUARD_WEAPON))
		ROLE_DOG_BOSS:
			list.append(make_instance(DOG_BOSS_WEAPON))
			list.append(make_instance(DOG_BOSS_GUN, {"uses": DOG_BOSS_AMMO}))
		_:
			pass
	return list


static func random_diner_items(rng: RandomNumberGenerator, count: int) -> Array:
	var list: Array = []
	for i in maxi(count, 0):
		var pick: String = DINER_ITEM_POOL[rng.randi_range(0, DINER_ITEM_POOL.size() - 1)]
		list.append(make_instance(pick))
	return list