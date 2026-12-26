class_name DinerLooks
extends RefCounted

## 食客外观池: 从隐藏的肤色/发型, 上装, 下装与头饰里自由组合出大量随机搭配, 供餐厅 NPC 食客抽取.
## 所有食客单品在 clothing.gd 里都带 hidden 标记, 不会出现在玩家的皮肤抽屉里.
## 组合空间: 8 头 x 12 上装 x 8 下装 x 16 装饰, 随机池只预生成 POOL_SIZE 套, 避免重复且足够多样.

const POOL_SIZE := 48

const WAITER_LOOK := {"head": "skin_1", "upper": "u_waiter_0", "lower": "l_suit_0", "deco": "none"}
const HOST_LOOK := {"head": "d_head_4", "upper": "u_host_0", "lower": "l_suit_0", "deco": "none"}


static func _hidden_ids(slot: String, prefix: String) -> Array:
	var out: Array = []
	for item in Clothing.items(slot):
		if not bool(item.get("hidden", false)):
			continue
		if str(item["id"]).begins_with(prefix):
			out.append(str(item["id"]))
	return out


static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var heads := _hidden_ids("head", "d_head_")
	var uppers := _hidden_ids("upper", "d_up_")
	var lowers := _hidden_ids("lower", "d_lo_")
	var decos := _hidden_ids("deco", "d_")
	# 没戴帽子的概率略高, 再混入不需要隐藏的厨师帽, 围裙, 普通鸭舌帽与黑框眼镜
	for extra in ["none", "none", "none", "chefHat", "apron"]:
		decos.append(extra)
	return {
		"head": heads[rng.randi_range(0, heads.size() - 1)],
		"upper": uppers[rng.randi_range(0, uppers.size() - 1)],
		"lower": lowers[rng.randi_range(0, lowers.size() - 1)],
		"deco": decos[rng.randi_range(0, decos.size() - 1)],
	}


static func look_key(look: Dictionary) -> String:
	return "%s|%s|%s|%s" % [str(look.get("head", "")), str(look.get("upper", "")), str(look.get("lower", "")), str(look.get("deco", ""))]


static func build_pool(seed_value: int = 67) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pool: Array = []
	var seen := {}
	var guard := 0
	while pool.size() < POOL_SIZE and guard < POOL_SIZE * 40:
		guard += 1
		var look := random_look(rng)
		var key := look_key(look)
		if seen.has(key):
			continue
		seen[key] = true
		pool.append(look)
	return pool


static func random_diners(seed_value: int, count: int) -> Array:
	## 从预生成外观池里抽 count 个互不相同, 且优先保证上装不撞衫的食客搭配.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pool := build_pool(seed_value + 7)
	var picked: Array = []
	var used_idx := {}
	var used_uppers := {}
	var guard := 0
	while picked.size() < count and picked.size() < pool.size() and guard < POOL_SIZE * 30:
		guard += 1
		var idx := rng.randi_range(0, pool.size() - 1)
		if used_idx.has(idx):
			continue
		var look: Dictionary = pool[idx]
		var upper := str(look["upper"])
		if used_uppers.has(upper) and guard < POOL_SIZE * 12:
			continue
		used_idx[idx] = true
		used_uppers[upper] = true
		picked.append(look.duplicate())
	return picked