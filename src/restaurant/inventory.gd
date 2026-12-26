class_name Inventory
extends RefCounted

## 角色道具栏: 3 格快捷栏 (下标 0-2) 加 9 格背包 (下标 3-11), 共 12 格.
## 每个格子存 null 或道具实例字典 {"id": String, "uses": int}; 玩家与 NPC 共用同一套结构.

const HOTBAR_SIZE := 3
const BACKPACK_SIZE := 9
const TOTAL_SIZE := 12

var slots: Array = []


func _init() -> void:
	slots.resize(TOTAL_SIZE)


func get_slot(index: int):
	if index < 0 or index >= TOTAL_SIZE:
		return null
	return slots[index]


func set_slot(index: int, inst) -> void:
	if index < 0 or index >= TOTAL_SIZE:
		return
	slots[index] = inst


func is_hotbar(index: int) -> bool:
	return index >= 0 and index < HOTBAR_SIZE


func first_empty_hotbar() -> int:
	for i in HOTBAR_SIZE:
		if slots[i] == null:
			return i
	return -1


func first_empty() -> int:
	for i in TOTAL_SIZE:
		if slots[i] == null:
			return i
	return -1


func add_instance(inst: Dictionary, prefer_hotbar: bool = true) -> int:
	## 放入第一个空格: 默认先快捷栏再背包; 背包满返回 -1.
	var idx := -1
	if prefer_hotbar:
		idx = first_empty_hotbar()
	if idx < 0:
		idx = first_empty()
	if idx < 0:
		return -1
	slots[idx] = inst
	return idx


func remove_at(index: int):
	if index < 0 or index >= TOTAL_SIZE:
		return null
	var inst = slots[index]
	slots[index] = null
	return inst


func swap_slots(a: int, b: int) -> void:
	if a < 0 or a >= TOTAL_SIZE or b < 0 or b >= TOTAL_SIZE or a == b:
		return
	var tmp = slots[a]
	slots[a] = slots[b]
	slots[b] = tmp


func item_count() -> int:
	var n := 0
	for s in slots:
		if s != null:
			n += 1
	return n


func count_packed_food() -> int:
	## 统计背包与快捷栏里从餐桌打包的食物数量 (未吃完带走会触发前台检测与店长警戒).
	var n := 0
	for s in slots:
		if s != null and Items.is_packed(s):
			n += 1
	return n


func take_random(rng: RandomNumberGenerator) -> Dictionary:
	## 随机取走一件道具 (偷窃 / 击落 / 没收共用), 返回 {"slot": int, "inst": Dictionary}, 空背包返回 {}.
	var filled: Array = []
	for i in TOTAL_SIZE:
		if slots[i] != null:
			filled.append(i)
	if filled.is_empty():
		return {}
	var idx: int = int(filled[rng.randi_range(0, filled.size() - 1)])
	var inst = slots[idx]
	slots[idx] = null
	return {"slot": idx, "inst": inst}


func clear() -> void:
	for i in TOTAL_SIZE:
		slots[i] = null