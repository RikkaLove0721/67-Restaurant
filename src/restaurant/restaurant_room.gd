class_name RestaurantRoom
extends Node3D

## 67 餐厅新版区域地图 (v0.7.0): 按 tools/map_editor/projects/67餐厅 新版区域示意图.json 落地的多区域室内场景.
## 中轴由南向北: 室外广场 -> 自动门 -> 殿堂安保区 -> 前台服务区 -> 服务员后勤处 (违禁区); 厕所只连通餐区 A 与餐区 B.
## 西翼: 餐区 A + 领导办公室, 外侧隐藏暗区 (餐区 A 上锁暗门 <-> 暗区 <-> 领导办公室暗门).
## 东翼: 餐区 B + 警卫后勤处, 外侧隐藏暗区 (餐区 B 上锁暗门 <-> 暗区 <-> 警卫后勤处暗门).
## 餐区与后勤处之间各开一个出餐口 (1 号通餐区 A, 2 号通餐区 B). 这里只管场景与数据, 玩法状态机在 RestaurantGame.

signal door_opened
signal door_lock_changed(locked: bool)
signal door_smashed
signal secret_door_changed(id: String, locked: bool)

const CEIL_H := 3.6
const TABLE_TOP := 0.80
const CHAIR_OFFSET := 1.42
const TITLE_TEXTURE_PATH := "res://assets/branding/title_logo.png"

## 分区矩形: x 向东为正, y 分量存的是 z (向南为正), 与地图编辑器坐标系一致.
const ZONE_HALL := Rect2(-2.5, -0.95, 15.6, 6.8)
const ZONE_RECEPTION := Rect2(-2.78, -4.72, 16.23, 3.39)
const ZONE_STAFF := Rect2(-2.73, -9.73, 15.57, 4.28)
const ZONE_TOILET := Rect2(-3.07, -12.76, 16.53, 2.36)
const ZONE_DINING_A := Rect2(-14.32, -12.94, 11.23, 11.43)
const ZONE_DINING_B := Rect2(13.6, -12.62, 12.35, 11.35)
const ZONE_OFFICE := Rect2(-8.78, -0.86, 5.88, 6.55)
const ZONE_GUARD_ROOM := Rect2(13.42, -0.78, 6.64, 6.52)
const ZONE_DARK_W := Rect2(-17.76, -1.51, 8.8, 7.14)
const ZONE_DARK_E := Rect2(20.14, -1.12, 8.67, 6.88)

## 厕所门洞 (只连通餐区 A 与餐区 B, 均为 z -11.95..-10.45)
const TOILET_DOOR_A := Vector3(-2.95, 1.0, -11.20)
const TOILET_DOOR_B := Vector3(13.28, 1.0, -11.20)
## 餐区通往东西暗区的上锁暗门: 中心点, 门宽, 对应钥匙 id
const SECRET_DOORS := {
	"west": {"center": Vector3(-12.05, 0.0, -1.51), "width": 1.30, "key": "key_west", "label": "西暗区暗门"},
	"east": {"center": Vector3(23.90, 0.0, -1.27), "width": 1.40, "key": "key_east", "label": "东暗区暗门"},
}

## 关键点位
const DOOR_CENTER := Vector3(5.49, 0.0, 5.82)
const SPAWN_POS := Vector3(5.49, 0.0, 9.40)
const EXIT_Z := 10.90
const INSIDE_MAX_Z := 5.45
const DOOR_ALERT_Z := 6.20
const RECEPTION_STAND := Vector3(4.25, 0.0, -4.70)
const RECEPTION_FRONT := Vector3(5.115, 1.08, -3.96)
## 出餐口服务员取餐位 (站在餐区一侧的窗口前)
const PICKUP_A := Vector3(-3.68, 0.0, -7.45)
const PICKUP_B := Vector3(13.98, 0.0, -7.45)
const PICKUP := Vector3(-3.68, 0.0, -7.45)
const AISLE_A := -3.95
const AISLE_B := 14.35

## 12 张餐桌: 餐区 A 六张 (01..06), 餐区 B 六张 (07..12), 两列三排, 东侧留出上菜过道.
const TABLES := [
	{"num": "01", "pos": Vector3(-11.6, 0.0, -4.4), "zone": "A"},
	{"num": "02", "pos": Vector3(-6.6, 0.0, -4.4), "zone": "A"},
	{"num": "03", "pos": Vector3(-11.6, 0.0, -7.5), "zone": "A"},
	{"num": "04", "pos": Vector3(-6.6, 0.0, -7.5), "zone": "A"},
	{"num": "05", "pos": Vector3(-11.6, 0.0, -10.6), "zone": "A"},
	{"num": "06", "pos": Vector3(-6.6, 0.0, -10.6), "zone": "A"},
	{"num": "07", "pos": Vector3(16.9, 0.0, -4.4), "zone": "B"},
	{"num": "08", "pos": Vector3(22.1, 0.0, -4.4), "zone": "B"},
	{"num": "09", "pos": Vector3(16.9, 0.0, -7.5), "zone": "B"},
	{"num": "10", "pos": Vector3(22.1, 0.0, -7.5), "zone": "B"},
	{"num": "11", "pos": Vector3(16.9, 0.0, -10.6), "zone": "B"},
	{"num": "12", "pos": Vector3(22.1, 0.0, -10.6), "zone": "B"},
]

## 桌面摆盘位: 绕桌心一圈, 中心留给花瓶
const SLOT_OFFSETS := [
	Vector3(-0.44, 0.0, 0.24),
	Vector3(-0.10, 0.0, 0.46),
	Vector3(-0.46, 0.0, -0.24),
	Vector3(-0.06, 0.0, -0.46),
	Vector3(0.44, 0.0, 0.24),
	Vector3(0.42, 0.0, -0.26),
]

var focus_pos := Vector3(5.49, 0.0, 9.4)
var dishes_root: Node3D
var door_locked := false
var door_broken := false
var door_hp := ActorTuning.DOOR_LOCK_HP
var secret_locked := {"west": true, "east": true}
var secret_broken := {"west": false, "east": false}
var secret_hp := {"west": ActorTuning.SECRET_DOOR_HP, "east": ActorTuning.SECRET_DOOR_HP}

var _secret_roots := {}
var _secret_pivots := {}
var _secret_locks := {}
var _secret_blockers := {}
var _secret_open := {"west": 0.0, "east": 0.0}
var _wall_seq := 0
var _h_walls: Array = []
var _v_walls: Array = []
var _npc_blockers: Array = []
var _post_points: Dictionary = {}

var _static: StaticBody3D
var _door_l: Node3D
var _door_r: Node3D
var _door_blocker: StaticBody3D
var _door_open := 0.0
var _lock_root: Node3D
var _lock_chain_l: MeshInstance3D
var _lock_light: OmniLight3D
var _door_shake_t := 0.0
var _lock_built := false
var _beacon: Node3D
var _beacon_arrow: Node3D
var _sign_main: Label3D
var _sign_sub: Label3D
var _sign_header: Label3D
var _tent_labels: Array = []
var _mats := {}
var _label_font: SystemFont
var _time := 0.0


func _ready() -> void:
	_build()


func _process(delta: float) -> void:
	_time += delta
	var target := 0.0
	if door_broken:
		target = 1.0
	elif door_locked:
		target = 0.0
	else:
		var d := Vector2(focus_pos.x, focus_pos.z).distance_to(Vector2(DOOR_CENTER.x, DOOR_CENTER.z))
		target = 1.0 if d < 2.35 else 0.0
	_door_open = move_toward(_door_open, target, delta * (3.4 if door_locked else 2.6))
	if _door_shake_t > 0.0:
		_door_shake_t = maxf(0.0, _door_shake_t - delta)
	_apply_door()
	if _beacon != null and _beacon.visible and _beacon_arrow != null:
		_beacon_arrow.position.y = 1.98 + 0.06 * sin(_time * 2.2)
		_beacon_arrow.rotation.y = _time * 0.6
	_update_secret_doors(delta)


func _update_secret_doors(delta: float) -> void:
	for id in SECRET_DOORS.keys():
		var target := 1.0 if (not bool(secret_locked[id]) or bool(secret_broken[id])) else 0.0
		var cur: float = float(_secret_open[id])
		if not is_equal_approx(cur, target):
			cur = move_toward(cur, target, delta * 3.2)
			_secret_open[id] = cur
		var pivot: Node3D = _secret_pivots.get(id)
		if pivot != null:
			# 以门轴为圆心向北侧暗区旋开 96 度
			pivot.rotation_degrees.y = 96.0 * cur


# ---------------------------------------------------------------- 大门门锁 (v0.8.0)

func set_door_locked(locked: bool) -> void:
	## 登记后用餐期间锁门, 结账后由大门警卫解锁; 门已被撞破时锁具失效.
	if door_broken:
		door_locked = false
		return
	if door_locked == locked:
		return
	door_locked = locked
	if door_locked:
		door_hp = ActorTuning.DOOR_LOCK_HP
		_door_open = 0.0
	if _lock_root != null:
		_lock_root.visible = door_locked
	_apply_door()
	door_lock_changed.emit(door_locked)


func damage_door(amount: float) -> Dictionary:
	## 急迫撞门: 扣减门锁耐久, 归零时撞破大门. 返回 {hit, broken, hp}.
	if not door_locked or door_broken or amount <= 0.0:
		return {"hit": false, "broken": false, "hp": door_hp}
	door_hp = maxf(0.0, door_hp - amount)
	_door_shake_t = 0.24
	if door_hp <= 0.0:
		_break_door()
		return {"hit": true, "broken": true, "hp": 0.0}
	_apply_door()
	return {"hit": true, "broken": false, "hp": door_hp}


func door_hp_ratio() -> float:
	if door_broken:
		return 0.0
	return clampf(door_hp / ActorTuning.DOOR_LOCK_HP, 0.0, 1.0)


func _break_door() -> void:
	door_broken = true
	door_locked = false
	door_hp = 0.0
	_door_open = 1.0
	if _lock_root != null:
		_lock_root.visible = false
	_apply_door()
	door_smashed.emit()


# ---------------------------------------------------------------- 暗门 (v0.9.0)

func secret_door_center(id: String) -> Vector3:
	return SECRET_DOORS[id]["center"]


func secret_door_key(id: String) -> String:
	return str(SECRET_DOORS[id]["key"])


func secret_door_width(id: String) -> float:
	return float(SECRET_DOORS[id]["width"])


func secret_door_locked(id: String) -> bool:
	return bool(secret_locked.get(id, false))


func secret_door_broken(id: String) -> bool:
	return bool(secret_broken.get(id, false))


func secret_door_hp_ratio(id: String) -> float:
	if bool(secret_broken.get(id, false)):
		return 0.0
	return clampf(float(secret_hp.get(id, 0.0)) / ActorTuning.SECRET_DOOR_HP, 0.0, 1.0)


func unlock_secret_door(id: String) -> bool:
	## 用钥匙打开暗门: 解除锁定, 门轴旋开, 阻挡失效. 已经打开或撞破时返回 false.
	if not SECRET_DOORS.has(id):
		return false
	if bool(secret_broken.get(id, false)) or not bool(secret_locked.get(id, true)):
		return false
	secret_locked[id] = false
	_set_secret_visual_locked(id, false)
	_set_secret_blocker(id, false)
	secret_door_changed.emit(id, false)
	return true


func damage_secret_door(id: String, amount: float) -> Dictionary:
	## 急迫撞暗门: 扣减耐久, 归零时撞开; 返回 {hit, broken, hp}.
	if not SECRET_DOORS.has(id) or amount <= 0.0:
		return {"hit": false, "broken": false, "hp": 0.0}
	if bool(secret_broken.get(id, false)) or not bool(secret_locked.get(id, true)):
		return {"hit": false, "broken": bool(secret_broken.get(id, false)), "hp": float(secret_hp.get(id, 0.0))}
	secret_hp[id] = maxf(0.0, float(secret_hp[id]) - amount)
	if float(secret_hp[id]) <= 0.0:
		secret_broken[id] = true
		secret_locked[id] = false
		_set_secret_visual_locked(id, false)
		_set_secret_blocker(id, false)
		secret_door_changed.emit(id, false)
		return {"hit": true, "broken": true, "hp": 0.0}
	return {"hit": true, "broken": false, "hp": float(secret_hp[id])}


func _set_secret_visual_locked(id: String, locked: bool) -> void:
	var lock_node: Node3D = _secret_locks.get(id)
	if lock_node != null:
		lock_node.visible = locked


func _set_secret_blocker(id: String, enabled: bool) -> void:
	var body: StaticBody3D = _secret_blockers.get(id)
	if body == null:
		return
	body.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	for c in body.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = not enabled


# ---------------------------------------------------------------- 对外数据接口

func table_pos(idx: int) -> Vector3:
	return TABLES[idx]["pos"]


func table_number(idx: int) -> String:
	return str(TABLES[idx]["num"])


func table_count() -> int:
	return TABLES.size()


func table_zone(idx: int) -> String:
	return str(TABLES[idx]["zone"])


func chair_pos(idx: int, side: String) -> Vector3:
	var p: Vector3 = TABLES[idx]["pos"]
	return p + Vector3(-CHAIR_OFFSET if side == "west" else CHAIR_OFFSET, 0.0, 0.0)


func chair_yaw(side: String) -> float:
	# CharacterModel 默认面向 +Z; 西侧椅子朝 +X (yaw +90°), 东侧椅子朝 -X (yaw -90°)
	return PI * 0.5 if side == "west" else -PI * 0.5


func waiter_stop(idx: int) -> Vector3:
	var p: Vector3 = TABLES[idx]["pos"]
	return p + Vector3(0.0, 0.0, -1.35)


func slot_position(idx: int, slot: int) -> Vector3:
	var p: Vector3 = TABLES[idx]["pos"]
	return p + SLOT_OFFSETS[slot % SLOT_OFFSETS.size()] + Vector3(0.0, TABLE_TOP, 0.0)


func stand_point(idx: int, side: String = "west") -> Vector3:
	return chair_pos(idx, side) + Vector3(0.0, 0.0, 0.72)


func obstacle_circles() -> Array:
	## NPC 绕桌避让用的圆形障碍: 每张餐桌一个圆, 半径取桌面半径.
	var out: Array = []
	for t in TABLES:
		out.append({"pos": t["pos"], "r": 1.04})
	return out


func resolve_npc_circle(pos: Vector3, radius: float) -> Vector3:
	## v0.11.0: 把 NPC 的圆形脚底从墙体, 关着的大门与上锁暗门中推出来, 用于位移与击退碰撞.
	var p := Vector2(pos.x, pos.z)
	for _iter in 2:
		for rect in _npc_blockers:
			p = _push_out_rect(p, rect, radius)
		if door_locked and not door_broken:
			p = _push_out_rect(p, Rect2(3.65, RestaurantRoom.DOOR_CENTER.z - 0.20, 3.68, 0.40), radius)
		for id in SECRET_DOORS:
			if not bool(secret_locked.get(id, false)) or bool(secret_broken.get(id, false)):
				continue
			var info: Dictionary = SECRET_DOORS[id]
			var c: Vector3 = info["center"]
			var w := float(info["width"])
			p = _push_out_rect(p, Rect2(c.x - w * 0.5, c.z - 0.18, w, 0.36), radius)
	return Vector3(p.x, pos.y, p.y)


# v0.13.0: NPC 寻路导航网格 (0.65m 栅格 A*), 基于 _npc_blockers, 餐桌圆, 上锁大门与暗门实时判定障碍.
const NAV_CELL := 0.65
const NAV_MARGIN := 0.30
const NAV_TABLE_PAD := 0.30
const NAV_MIN_X := -18.6
const NAV_MAX_X := 29.6
const NAV_MIN_Z := -13.6
const NAV_MAX_Z := 6.4
const NAV_MAX_SNAP := 6


func _nav_blocked(x: float, z: float, margin: float = NAV_MARGIN) -> bool:
	if x < -18.2 or x > 29.3 or z < -13.3 or z > 6.2:
		return true
	var p := Vector2(x, z)
	for rect in _npc_blockers:
		if rect.grow(margin).has_point(p):
			return true
	if door_locked and not door_broken:
		if Rect2(3.65, RestaurantRoom.DOOR_CENTER.z - 0.20, 3.68, 0.40).grow(margin).has_point(p):
			return true
	for id in SECRET_DOORS:
		if not bool(secret_locked.get(id, false)) or bool(secret_broken.get(id, false)):
			continue
		var info: Dictionary = SECRET_DOORS[id]
		var c: Vector3 = info["center"]
		var w := float(info["width"])
		if Rect2(c.x - w * 0.5, c.z - 0.18, w, 0.36).grow(margin).has_point(p):
			return true
	for t in TABLES:
		var tp: Vector3 = t["pos"]
		var dx := x - tp.x
		var dz := z - tp.z
		var rr := 1.04 + NAV_TABLE_PAD
		if dx * dx + dz * dz < rr * rr:
			return true
	return false


func _nav_cell_center(ix: int, iz: int) -> Vector3:
	return Vector3(NAV_MIN_X + (float(ix) + 0.5) * NAV_CELL, 0.0, NAV_MIN_Z + (float(iz) + 0.5) * NAV_CELL)


func _nav_free_cell(from_pos: Vector3) -> Vector2i:
	var gx := int(floor((from_pos.x - NAV_MIN_X) / NAV_CELL))
	var gz := int(floor((from_pos.z - NAV_MIN_Z) / NAV_CELL))
	if not _nav_blocked(_nav_cell_center(gx, gz).x, _nav_cell_center(gx, gz).z):
		return Vector2i(gx, gz)
	var best := Vector2i(gx, gz)
	var best_d := 1e9
	for r in range(1, NAV_MAX_SNAP + 1):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var c := _nav_cell_center(gx + dx, gz + dz)
				if _nav_blocked(c.x, c.z):
					continue
				var d := Vector2(c.x - from_pos.x, c.z - from_pos.z).length()
				if d < best_d:
					best_d = d
					best = Vector2i(gx + dx, gz + dz)
		if best_d < 1e8:
			return best
	return best


func npc_segment_clear(from_pos: Vector3, to_pos: Vector3, margin: float = NAV_MARGIN) -> bool:
	## 两点之间是否没有墙 / 餐桌阻挡, 可直接直线移动.
	var flat := Vector3(to_pos.x - from_pos.x, 0.0, to_pos.z - from_pos.z)
	var dist := flat.length()
	if dist < 0.05:
		return true
	var steps := int(ceil(dist / 0.22))
	for i in range(1, steps):
		var t := float(i) / float(steps)
		var p := from_pos + flat * t
		if _nav_blocked(p.x, p.z, margin):
			return false
	if _nav_blocked(to_pos.x, to_pos.z, margin):
		return false
	return true


func find_npc_path(from_pos: Vector3, to_pos: Vector3) -> Array:
	## 返回从 from_pos 到 to_pos 的一组平滑路点; 直线可达时只返回终点.
	var out: Array = []
	if npc_segment_clear(from_pos, to_pos):
		out.append(Vector3(to_pos.x, 0.0, to_pos.z))
		return out
	var w := int(ceil((NAV_MAX_X - NAV_MIN_X) / NAV_CELL))
	var h := int(ceil((NAV_MAX_Z - NAV_MIN_Z) / NAV_CELL))
	var sc := _nav_free_cell(from_pos)
	var gc := _nav_free_cell(to_pos)
	if sc == gc:
		out.append(Vector3(to_pos.x, 0.0, to_pos.z))
		return out
	var open: Array = [sc]
	var g_score: Dictionary = {sc.y * w + sc.x: 0.0}
	var came: Dictionary = {}
	var closed: Dictionary = {}
	var found := false
	var guard := 0
	while not open.is_empty() and guard < 6000:
		guard += 1
		var best_i := 0
		var best_f := 1e12
		for i in open.size():
			var c: Vector2i = open[i]
			var ck: int = c.y * w + c.x
			var hh := Vector2(c.x - gc.x, c.y - gc.y).length()
			var f: float = float(g_score.get(ck, 1e9)) + hh
			if f < best_f:
				best_f = f
				best_i = i
		var cur: Vector2i = open[best_i]
		open.remove_at(best_i)
		var ck: int = cur.y * w + cur.x
		if closed.has(ck):
			continue
		closed[ck] = true
		if cur == gc:
			found = true
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var nb: Vector2i = cur + d
			if nb.x < 0 or nb.y < 0 or nb.x >= w or nb.y >= h:
				continue
			var nk: int = nb.y * w + nb.x
			if closed.has(nk):
				continue
			var nc := _nav_cell_center(nb.x, nb.y)
			if _nav_blocked(nc.x, nc.z):
				continue
			if d.x != 0 and d.y != 0:
				var a1 := _nav_cell_center(cur.x + d.x, cur.y)
				var a2 := _nav_cell_center(cur.x, cur.y + d.y)
				if _nav_blocked(a1.x, a1.z) or _nav_blocked(a2.x, a2.z):
					continue
				if _nav_blocked(a1.x, a1.z, NAV_MARGIN * 0.6) or _nav_blocked(a2.x, a2.z, NAV_MARGIN * 0.6):
					continue
			var step_cost := 1.4142 if (d.x != 0 and d.y != 0) else 1.0
			var ng: float = float(g_score.get(ck, 0.0)) + step_cost
			if ng < float(g_score.get(nk, 1e9)):
				g_score[nk] = ng
				came[nk] = ck
				open.append(nb)
	if not found:
		out.append(Vector3(to_pos.x, 0.0, to_pos.z))
		return out
	var cells: Array = []
	var trace: int = gc.y * w + gc.x
	var trace_guard := 0
	while trace != sc.y * w + sc.x and came.has(trace) and trace_guard < 3000:
		trace_guard += 1
		var tx := trace % w
		var tz := int(trace / w)
		cells.append(_nav_cell_center(tx, tz))
		trace = int(came[trace])
	cells.append(Vector3(from_pos.x, 0.0, from_pos.z))
	cells.reverse()
	cells.append(Vector3(to_pos.x, 0.0, to_pos.z))
	# 贪心拉直: 从当前锚点尽量连到最远的可直达路点.
	var anchor: Vector3 = cells[0]
	var idx := 1
	while idx < cells.size():
		var far := idx
		for j in range(cells.size() - 1, idx, -1):
			if npc_segment_clear(anchor, cells[j]):
				far = j
				break
		out.append(cells[far])
		anchor = cells[far]
		idx = far + 1
	return out


func _push_out_rect(p: Vector2, rect: Rect2, radius: float) -> Vector2:
	## 圆与轴对齐矩形的最小分离: 先算最近点, 圆心落在矩形内时沿最短边推出.
	var closest := Vector2(
		clampf(p.x, rect.position.x, rect.end.x),
		clampf(p.y, rect.position.y, rect.end.y)
	)
	var delta := p - closest
	var dist := delta.length()
	if dist >= radius:
		return p
	if dist > 0.0001:
		return closest + delta / dist * radius
	var left := p.x - rect.position.x
	var right := rect.end.x - p.x
	var top := p.y - rect.position.y
	var bottom := rect.end.y - p.y
	var m := minf(minf(left, right), minf(top, bottom))
	if m == left:
		return Vector2(rect.position.x - radius, p.y)
	if m == right:
		return Vector2(rect.end.x + radius, p.y)
	if m == top:
		return Vector2(p.x, rect.position.y - radius)
	return Vector2(p.x, rect.end.y + radius)


func in_rect(zone: Rect2, p: Vector3) -> bool:
	return zone.has_point(Vector2(p.x, p.z))


func in_staff_area(p: Vector3) -> bool:
	return ZONE_STAFF.has_point(Vector2(p.x, p.z))


func in_restricted_zone(p: Vector3) -> bool:
	## 违禁区: 服务员后勤处, 领导办公室, 警卫后勤处与东西两处隐藏暗区.
	var v := Vector2(p.x, p.z)
	return ZONE_STAFF.has_point(v) or ZONE_OFFICE.has_point(v) or ZONE_GUARD_ROOM.has_point(v) or ZONE_DARK_W.has_point(v) or ZONE_DARK_E.has_point(v)


func pickup_for_table(idx: int) -> Vector3:
	if table_zone(idx) == "A":
		return PICKUP_A
	return PICKUP_B


func route_to_table(idx: int) -> Array:
	## 服务员从对应出餐口出发: 沿餐区东侧过道走到桌北侧的横向通道, 再向西靠近餐桌北侧上菜.
	var p: Vector3 = TABLES[idx]["pos"]
	var lane_z := p.z - 1.55
	var pickup_pos := PICKUP_A if table_zone(idx) == "A" else PICKUP_B
	var aisle_x := AISLE_A if table_zone(idx) == "A" else AISLE_B
	return [
		pickup_pos,
		Vector3(aisle_x, 0.0, pickup_pos.z),
		Vector3(aisle_x, 0.0, lane_z),
		Vector3(p.x, 0.0, lane_z),
		waiter_stop(idx),
	]


func route_from_table(idx: int) -> Array:
	var pts: Array = route_to_table(idx)
	pts.reverse()
	return pts


func in_security_hall(p: Vector3) -> bool:
	return p.x >= ZONE_HALL.position.x and p.x <= ZONE_HALL.end.x and p.z >= ZONE_HALL.position.y and p.z <= ZONE_HALL.end.y


func is_inside(p: Vector3) -> bool:
	## 玩家是否已经进入建筑内部 (登记 / 结账要求已进店)
	return p.z < INSIDE_MAX_Z and p.x > -17.8 and p.x < 28.9


func is_beyond_door_alert(p: Vector3) -> bool:
	## 登记后未结账跑出南立面 (z 大于门面) 视为往大门外逃跑
	return p.z > DOOR_ALERT_Z


func set_sign(main_text: String, sub_text: String) -> void:
	if _sign_main != null:
		_sign_main.text = main_text
	if _sign_sub != null:
		_sign_sub.text = sub_text


func assign_table(idx: int) -> void:
	_beacon.visible = true
	var p: Vector3 = TABLES[idx]["pos"]
	_beacon.position = p
	for i in _tent_labels.size():
		var lbl: Label3D = _tent_labels[i]
		lbl.modulate = Color("ffd86b") if i == idx else Color("2f74bd")


func reset_beacon() -> void:
	_beacon.visible = false


# ---------------------------------------------------------------- 场景搭建

func _build() -> void:
	_mats.clear()
	_label_font = SystemFont.new()
	_label_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "sans-serif"])
	_static = StaticBody3D.new()
	_static.name = "Static"
	add_child(_static)
	dishes_root = Node3D.new()
	dishes_root.name = "Dishes"
	add_child(dishes_root)

	_build_env()
	_wall_seq = 0
	_h_walls.clear()
	_v_walls.clear()
	_post_points.clear()
	_build_floors()
	_build_ceiling()
	_build_walls()
	_build_wall_posts()
	_build_entrance()
	_build_secret_doors()
	_build_outdoor()
	_build_reception()
	_build_signboard()
	_build_pass()
	_build_tables()
	_build_decor()
	_build_beacon()
	_build_collision()


func _build_env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.07, 0.10, 0.17)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.93, 0.84)
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.08
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	we.environment = env
	add_child(we)


func _floor_plane(size: Vector2, center: Vector3, material: Material, plane_name: String) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size
	var mi := MeshInstance3D.new()
	mi.name = plane_name
	mi.mesh = plane
	mi.material_override = material
	mi.position = center
	add_child(mi)
	return mi


func _build_floors() -> void:
	# 建筑外圈暗色地面, 避免走到室外时看到虚空
	_floor_plane(Vector2(96.0, 72.0), Vector3(5.5, -0.03, -2.0), _mat(Color("232a35"), 0.95), "OuterGround")
	# 室内通铺地砖 (涵盖整个建筑外接矩形, 被隔墙分成各房间)
	var tile := _tex_mat(_tile_texture(Color("efe3cd"), Color("b97c52"), Color("c8b49c")), Vector2(23.5, 9.4), 0.55)
	_floor_plane(Vector2(47.1, 18.9), Vector3(5.5, 0.0, -3.55), tile, "Floor")
	# 各分区地面材质 (v0.9: 抬高各分区地砖与通铺地面间距, 避免深度冲突闪烁)
	var staff_tile := _tex_mat(_tile_texture(Color("bcc4c8"), Color("8e9aa1"), Color("5e6a70")), Vector2(7.8, 2.15), 0.45)
	_floor_plane(Vector2(15.8, 4.3), Vector3(5.08, 0.020, -7.6), staff_tile, "StaffFloor")
	var toilet_tile := _tex_mat(_tile_texture(Color("d6e2e8"), Color("a8bcc8"), Color("7e94a0")), Vector2(8.3, 1.2), 0.4)
	_floor_plane(Vector2(16.2, 2.34), Vector3(5.2, 0.024, -11.58), toilet_tile, "ToiletFloor")
	var marble := _tex_mat(_tile_texture(Color("f2efe8"), Color("d9d2c4"), Color("b9ae9a")), Vector2(8.0, 1.7), 0.3)
	_floor_plane(Vector2(16.1, 3.4), Vector3(5.25, 0.018, -3.05), marble, "ReceptionFloor")
	var plank := _tex_mat(_plank_texture(Color("8a5f3f"), Color("7a5236"), Color("5d3d28")), Vector2(5.5, 5.6), 0.72)
	_floor_plane(Vector2(11.0, 11.25), Vector3(-8.65, 0.030, -7.13), plank, "DiningAFloor")
	_floor_plane(Vector2(12.32, 11.34), Vector3(19.64, 0.030, -7.09), plank, "DiningBFloor")
	var dark_tile := _tex_mat(_tile_texture(Color("434c58"), Color("343b46"), Color("232830")), Vector2(4.4, 3.6), 0.9)
	_floor_plane(Vector2(8.8, 7.14), Vector3(-13.36, 0.026, 2.06), dark_tile, "DarkWestFloor")
	_floor_plane(Vector2(8.67, 6.88), Vector3(24.48, 0.026, 2.32), dark_tile, "DarkEastFloor")
	var office_rug := _mat(Color("6d2f2f"), 0.96)
	_floor_plane(Vector2(3.6, 2.6), Vector3(-5.8, 0.044, 2.6), office_rug, "OfficeRug")
	# 殿堂红毯: 从大门一直铺到前台服务区入口
	var carpet := _floor_plane(Vector2(2.2, 6.7), Vector3(DOOR_CENTER.x, 0.040, 2.12), _tex_mat(_carpet_texture(), Vector2(1.0, 2.4), 0.95), "Carpet")
	carpet.name = "Carpet"
	# 前台服务区入口到柜台前的第二段红毯
	_floor_plane(Vector2(2.2, 2.35), Vector3(DOOR_CENTER.x, 0.048, -2.72), _tex_mat(_carpet_texture(), Vector2(1.0, 0.9), 0.95), "ReceptionCarpet")
	# 门外广场地砖与门口脚垫
	var plaza := _tex_mat(_tile_texture(Color("8f8b84"), Color("7c7872"), Color("5f5b56")), Vector2(14.5, 3.0), 0.85)
	_floor_plane(Vector2(29.2, 6.1), Vector3(5.5, 0.004, 9.0), plaza, "PlazaFloor")
	_box(self, Vector3(2.9, 0.025, 0.86), Vector3(DOOR_CENTER.x, 0.055, 6.42), _mat(Color("6e2b2b"), 0.96))
	_box(self, Vector3(2.62, 0.012, 0.64), Vector3(DOOR_CENTER.x, 0.072, 6.42), _mat(Color("8a3a34"), 0.96))


func _build_ceiling() -> void:
	# 室内吊顶 + 屋面
	_box(self, Vector3(47.1, 0.12, 19.0), Vector3(5.5, CEIL_H + 0.06, -3.55), _mat(Color("e8dfd0"), 0.9))
	_box(self, Vector3(47.9, 0.28, 19.9), Vector3(5.5, 4.74, -3.6), _mat(Color("3b4656"), 0.85))
	var beam := _mat(Color("6a4a35"), 0.82)
	# 殿堂, 前台, 后勤, 餐区吊顶木梁
	for z in [5.2, 3.3, 1.4, -0.4]:
		_box(self, Vector3(15.4, 0.22, 0.24), Vector3(5.3, CEIL_H - 0.13, z), beam)
	for z in [-2.4, -3.8]:
		_box(self, Vector3(15.8, 0.22, 0.22), Vector3(5.3, CEIL_H - 0.13, z), beam)
	for z in [-6.4, -8.4]:
		_box(self, Vector3(15.4, 0.22, 0.22), Vector3(5.08, CEIL_H - 0.13, z), beam)
	for z in [-4.4, -7.5, -10.6]:
		_box(self, Vector3(11.0, 0.22, 0.22), Vector3(-8.65, CEIL_H - 0.13, z), beam)
		_box(self, Vector3(12.3, 0.22, 0.22), Vector3(19.64, CEIL_H - 0.13, z), beam)


# ---------------------------------------------------------------- 墙体 (带门洞与碰撞)

func _paper_mat(width: float) -> StandardMaterial3D:
	return _tex_mat(_stripe_texture(), Vector2(width * 0.42, 1.0), 0.92)


func _wall_h(z: float, x1: float, x2: float, openings: Array = [], thickness: float = 0.36) -> void:
	## 沿 X 方向延伸的墙 (中心线在 z), openings 为 [[x_start, x_end], ...] 门洞列表
	# v0.9: 每面墙厚度加一个微小但互不相同的增量, 让转角处重叠的面不再共面, 消除 z-fighting 闪烁
	# v0.9.1: 去掉取模回绕, 保证任意两面墙的厚度增量都不同
	_wall_seq += 1
	thickness += 0.004 + 0.0016 * float(_wall_seq)
	_h_walls.append({"z": z, "x1": x1, "x2": x2, "th": thickness})
	var wood := _mat(Color("8a5f3f"), 0.82)
	var dark := _mat(Color("5f3f2b"), 0.82)
	var trim := _mat(Color("f6efe2"), 0.8)
	var cur := x1
	for op in openings:
		var g0: float = float(op[0])
		var g1: float = float(op[1])
		if g0 > cur + 0.02:
			_wall_piece_h((cur + g0) * 0.5, g0 - cur, z, thickness, wood, dark, trim)
		if g1 - g0 > 0.05:
			_wall_header_h((g0 + g1) * 0.5, g1 - g0, z, thickness, dark, trim)
		cur = maxf(cur, g1)
	if x2 > cur + 0.02:
		_wall_piece_h((cur + x2) * 0.5, x2 - cur, z, thickness, wood, dark, trim)


func _wall_piece_h(cx: float, w: float, z: float, th: float, wood: Material, dark: Material, trim: Material) -> void:
	_npc_blockers.append(Rect2(cx - w * 0.5, z - th * 0.5, w, th))
	_box(self, Vector3(w, 1.1, th), Vector3(cx, 0.55, z), wood)
	_box(self, Vector3(w, 2.5, th), Vector3(cx, 2.35, z), _paper_mat(w))
	_box(self, Vector3(w, 0.08, th + 0.08), Vector3(cx, 1.12, z), dark)
	_box(self, Vector3(w, 0.10, th + 0.08), Vector3(cx, 0.05, z), dark)
	_box(self, Vector3(w, 0.10, th + 0.06), Vector3(cx, CEIL_H - 0.08, z), trim)
	_collide_box(Vector3(w, CEIL_H + 1.2, th), Vector3(cx, (CEIL_H + 1.2) * 0.5, z))


func _wall_header_h(cx: float, w: float, z: float, th: float, dark: Material, trim: Material) -> void:
	_box(self, Vector3(w, 0.10, th + 0.06), Vector3(cx, 2.52, z), dark)
	_box(self, Vector3(w, CEIL_H - 2.52, th), Vector3(cx, (CEIL_H + 2.52) * 0.5, z), _paper_mat(w))
	_box(self, Vector3(w, 0.10, th + 0.06), Vector3(cx, CEIL_H - 0.08, z), trim)


func _wall_v(x: float, z1: float, z2: float, openings: Array = [], thickness: float = 0.36) -> void:
	## 沿 Z 方向延伸的墙 (中心线在 x), openings 为 [[z_start, z_end], ...] 门洞列表
	_wall_seq += 1
	thickness += 0.004 + 0.0016 * float(_wall_seq)
	_v_walls.append({"x": x, "z1": z1, "z2": z2, "th": thickness})
	var wood := _mat(Color("8a5f3f"), 0.82)
	var dark := _mat(Color("5f3f2b"), 0.82)
	var trim := _mat(Color("f6efe2"), 0.8)
	var cur := z1
	for op in openings:
		var g0: float = float(op[0])
		var g1: float = float(op[1])
		if g0 > cur + 0.02:
			_wall_piece_v((cur + g0) * 0.5, g0 - cur, x, thickness, wood, dark, trim)
		if g1 - g0 > 0.05:
			_wall_header_v((g0 + g1) * 0.5, g1 - g0, x, thickness, dark, trim)
		cur = maxf(cur, g1)
	if z2 > cur + 0.02:
		_wall_piece_v((cur + z2) * 0.5, z2 - cur, x, thickness, wood, dark, trim)


func _wall_piece_v(cz: float, depth: float, x: float, th: float, wood: Material, dark: Material, trim: Material) -> void:
	_npc_blockers.append(Rect2(x - th * 0.5, cz - depth * 0.5, th, depth))
	_box(self, Vector3(th, 1.1, depth), Vector3(x, 0.55, cz), wood)
	_box(self, Vector3(th, 2.5, depth), Vector3(x, 2.35, cz), _paper_mat(depth))
	_box(self, Vector3(th + 0.08, 0.08, depth), Vector3(x, 1.12, cz), dark)
	_box(self, Vector3(th + 0.08, 0.10, depth), Vector3(x, 0.05, cz), dark)
	_box(self, Vector3(th + 0.06, 0.10, depth), Vector3(x, CEIL_H - 0.08, cz), trim)
	_collide_box(Vector3(th, CEIL_H + 1.2, depth), Vector3(x, (CEIL_H + 1.2) * 0.5, cz))


func _wall_header_v(cz: float, depth: float, x: float, th: float, dark: Material, trim: Material) -> void:
	_box(self, Vector3(th + 0.06, 0.10, depth), Vector3(x, 2.52, cz), dark)
	_box(self, Vector3(th, CEIL_H - 2.52, depth), Vector3(x, (CEIL_H + 2.52) * 0.5, cz), _paper_mat(depth))
	_box(self, Vector3(th + 0.06, 0.10, depth), Vector3(x, CEIL_H - 0.08, cz), trim)


func _build_walls() -> void:
	# --- 外轮廓 ---
	_wall_h(5.82, -17.91, 28.96, [[3.65, 7.33]])            # 南立面 (大门门洞 x 3.65..7.33)
	_wall_v(-17.76, -1.51, 5.82)                            # 西暗区西外墙
	_wall_h(-1.51, -17.91, -14.32)                          # 西暗区北外墙
	_wall_v(-14.32, -12.94, -1.51)                          # 餐区 A 西外墙
	_wall_h(-12.94, -14.47, 26.10)                          # 北外墙
	_wall_v(25.95, -12.94, -1.27)                           # 餐区 B 东外墙
	_wall_v(28.81, -1.27, 5.82)                             # 东暗区东外墙
	# --- 内部隔墙 ---
	# 西翼: 暗区与餐区 A (秘密暗门 x -12.7..-11.4), 暗区与领导办公室 (秘密暗门 z 4.2..5.4)
	_wall_h(-1.51, -14.32, -9.14, [[-12.7, -11.4]], 0.30)
	_wall_v(-8.96, -1.51, 5.82, [[4.2, 5.4]])
	# 领导办公室北墙 (与餐区 A 之间实墙) 与东墙 (店长代理处门洞 z 1.9..3.6)
	_wall_h(-1.18, -8.96, -2.70, [], 0.66)
	_wall_v(-2.70, -0.85, 5.82, [[1.9, 3.6]], 0.40)
	# 中轴西线: 餐区 A 与 厕所 / 后勤处 / 前台 之间, 门洞 厕所门 (z -11.95..-10.45), 出餐口1 (z -8.3..-6.6), 餐区 A 门 (z -3.6..-2.1)
	_wall_v(-2.95, -12.94, -1.14, [[-11.95, -10.45], [-8.30, -6.60], [-3.60, -2.10]])
	# 中轴东线: 餐区 B 与 厕所 / 后勤处 / 前台 / 警卫后勤处 之间, 厕所门 (z -11.95..-10.45), 出餐口2, 餐区 B 门, 警卫后勤处门 (z 1.2..2.9)
	_wall_v(13.28, -12.94, 5.82, [[-11.95, -10.45], [-8.30, -6.60], [-3.60, -2.10], [1.20, 2.90]])
	# 殿堂与前台服务区之间的墙 (宽拱门洞 x 1.6..10.4)
	_wall_h(-1.14, -2.95, 13.28, [[1.6, 10.4]], 0.38)
	# 前台背景墙 (接待台后): 员工通道门洞 x 10.9..12.7
	_wall_h(-5.20, -2.95, 13.28, [[10.9, 12.7]], 0.56)
	# 后勤处与厕所之间实墙 (v0.9: 厕所不再连通后勤处, 只从餐区 A 与餐区 B 两侧进出)
	_wall_h(-10.065, -2.95, 13.28, [], 0.67)
	# 警卫后勤处与餐区 B 之间实墙; 东暗区与餐区 B 之间 (秘密暗门 x 23.2..24.6)
	_wall_h(-1.025, 13.28, 20.14, [], 0.52)
	_wall_h(-1.27, 20.14, 28.96, [[23.2, 24.6]], 0.30)
	# 警卫后勤处与东暗区之间 (秘密暗门 z 4.35..5.55)
	_wall_v(20.14, -1.27, 5.82, [[4.35, 5.55]], 0.36)


func _build_wall_posts() -> void:
	## v0.9.1: 在所有横墙与竖墙的转角 / T 字交接处补一根深木色立柱,
	## 把互相穿插的墙面与腰线端头包住, 防止从任意角度看墙角穿模或露出接缝.
	var wood := _mat(Color("6a4633"), 0.86)
	var trim := _mat(Color("c9a45a"), 0.42, 0.5)
	for h in _h_walls:
		var hz: float = float(h["z"])
		var hx1: float = minf(float(h["x1"]), float(h["x2"]))
		var hx2: float = maxf(float(h["x1"]), float(h["x2"]))
		var hth: float = float(h["th"])
		for v in _v_walls:
			var vx: float = float(v["x"])
			var vz1: float = minf(float(v["z1"]), float(v["z2"]))
			var vz2: float = maxf(float(v["z1"]), float(v["z2"]))
			var vth: float = float(v["th"])
			if vx < hx1 - 0.02 or vx > hx2 + 0.02:
				continue
			if hz < vz1 - 0.02 or hz > vz2 + 0.02:
				continue
			var key := "%d_%d" % [int(round(vx * 100.0)), int(round(hz * 100.0))]
			if _post_points.has(key):
				continue
			_post_points[key] = true
			var s := maxf(hth, vth) + 0.14
			_box(self, Vector3(s, CEIL_H, s), Vector3(vx, CEIL_H * 0.5, hz), wood)
			_box(self, Vector3(s + 0.05, 0.10, s + 0.05), Vector3(vx, 0.05, hz), trim)
			_box(self, Vector3(s + 0.05, 0.08, s + 0.05), Vector3(vx, 1.12, hz), wood)


func _build_entrance() -> void:
	var dx := DOOR_CENTER.x
	var dz := DOOR_CENTER.z
	var navy := _mat(Color("1f324a"), 0.8)
	var brick := _mat(Color("7a4d3a"), 0.9)
	var cream := _mat(Color("efe3cd"), 0.85)
	var brass := _mat(Color("c9a45a"), 0.38, 0.55)
	var dark := _mat(Color("5f3f2b"), 0.82)

	# 外立面砖墙 (门洞两侧与门楣), 遮住室内墙纸朝外的一面
	_box(self, Vector3(21.56, 4.6, 0.34), Vector3(-7.13, 2.3, 5.99), brick)
	_box(self, Vector3(21.63, 4.6, 0.34), Vector3(18.145, 2.3, 5.99), brick)
	_box(self, Vector3(3.68, 1.85, 0.34), Vector3(dx, 3.675, 5.99), brick)
	_box(self, Vector3(47.7, 0.16, 0.5), Vector3(5.5, 4.62, 6.14), cream)
	# 门两侧腰线与橱窗
	for sx in [-1.0, 1.0]:
		var wx: float = dx + sx * 4.1
		_box(self, Vector3(2.0, 1.5, 0.06), Vector3(wx, 1.9, 6.18), _mat(Color("ffd9a0"), 0.3, 0.0, Color("ffc987"), 0.55))
		var wf := _mat(Color("f6efe2"), 0.8)
		_box(self, Vector3(2.12, 0.08, 0.12), Vector3(wx, 2.70, 6.16), wf)
		_box(self, Vector3(2.12, 0.08, 0.12), Vector3(wx, 1.10, 6.16), wf)
		# v0.9: 竖框比横框略薄 0.02, 避免交叠面共面闪烁
		_box(self, Vector3(0.08, 1.68, 0.10), Vector3(wx - 1.02, 1.9, 6.16), wf)
		_box(self, Vector3(0.08, 1.68, 0.10), Vector3(wx + 1.02, 1.9, 6.16), wf)
		_box(self, Vector3(0.05, 1.5, 0.14), Vector3(wx, 1.9, 6.16), wf)
	# 雨棚与立柱
	_box(self, Vector3(5.4, 0.12, 1.2), Vector3(dx, 3.04, 6.54), navy)
	_box(self, Vector3(5.4, 0.04, 1.14), Vector3(dx, 2.97, 6.54), cream)
	_box(self, Vector3(5.4, 0.26, 0.10), Vector3(dx, 2.88, 7.13), navy)
	_label(self, "欢 迎 光 临", Vector3(dx, 2.88, 7.19), 42, 0.0030, Color("f6e6b8"))
	for bx in [-1.95, -0.65, 0.65, 1.95]:
		_ball(self, 0.05, Vector3(dx + bx, 2.86, 6.86), _mat(Color("ffe2a8"), 0.3, 0.0, Color("ffd58a"), 2.2))
	for px in [-2.45, 2.45]:
		_cyl(self, 0.06, 0.075, 3.0, Vector3(dx + px, 1.5, 6.98), navy, 12)
		_cyl(self, 0.14, 0.16, 0.12, Vector3(dx + px, 0.06, 6.98), navy, 12)
		_collide_cyl(0.12, 3.0, Vector3(dx + px, 1.5, 6.98))
	# 门框
	_box(self, Vector3(0.18, 2.72, 0.42), Vector3(dx - 1.86, 1.36, 5.82), dark)
	_box(self, Vector3(0.18, 2.72, 0.42), Vector3(dx + 1.86, 1.36, 5.82), dark)
	_box(self, Vector3(3.90, 0.18, 0.44), Vector3(dx, 2.74, 5.82), dark)
	# 门头招牌板与标题 LOGO
	_box(self, Vector3(3.06, 1.08, 0.10), Vector3(dx, 3.86, 6.21), navy)
	_box(self, Vector3(3.18, 0.07, 0.14), Vector3(dx, 4.41, 6.21), brass)
	_box(self, Vector3(3.18, 0.07, 0.14), Vector3(dx, 3.31, 6.21), brass)
	_add_title_sprite(self, Vector3(dx, 3.86, 6.27), 2.62)

	# 自动玻璃门 (两扇, 向两侧滑开)
	var door_glass := _mat(Color(0.66, 0.83, 0.93, 0.22), 0.05, 0.0)
	door_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	door_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_door_l = Node3D.new()
	_door_l.name = "DoorLeft"
	add_child(_door_l)
	_door_r = Node3D.new()
	_door_r.name = "DoorRight"
	add_child(_door_r)
	for side in [-1.0, 1.0]:
		var panel: Node3D = _door_l if side < 0.0 else _door_r
		panel.position = Vector3(dx + side * 0.90, 0.0, dz)
		_box(panel, Vector3(1.76, 2.5, 0.05), Vector3(0.0, 1.30, 0.0), door_glass)
		_box(panel, Vector3(1.80, 0.09, 0.08), Vector3(0.0, 2.56, 0.0), brass)
		_box(panel, Vector3(1.80, 0.10, 0.08), Vector3(0.0, 0.07, 0.0), brass)
		_box(panel, Vector3(0.07, 2.58, 0.065), Vector3(-0.855, 1.30, 0.0), brass)
		_box(panel, Vector3(0.07, 2.58, 0.065), Vector3(0.855, 1.30, 0.0), brass)
		_box(panel, Vector3(1.76, 0.05, 0.065), Vector3(0.0, 1.05, 0.0), brass)
		# 把手朝向门内侧
		_cyl(panel, 0.024, 0.024, 0.44, Vector3(-side * 0.72, 1.18, 0.07), brass, 10)
		_cyl(panel, 0.024, 0.024, 0.44, Vector3(-side * 0.72, 1.18, -0.07), brass, 10)
	# 右侧门扇挂"营业中"牌
	var plate := Node3D.new()
	plate.position = Vector3(0.35, 1.62, 0.05)
	_door_r.add_child(plate)
	_box(plate, Vector3(0.44, 0.20, 0.02), Vector3.ZERO, _mat(Color("1f324a"), 0.7))
	_label(plate, "营业中", Vector3(0.0, 0.0, 0.016), 36, 0.0028, Color("ffe6a8"))
	_build_door_lock(dx, dz)

	# 门洞碰撞阻挡 (门打开时禁用)
	_door_blocker = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.70, 2.7, 0.18)
	cs.shape = bs
	_door_blocker.position = Vector3(dx, 1.35, dz)
	_door_blocker.add_child(cs)
	add_child(_door_blocker)

	# 雨棚顶灯
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(dx, 2.6, 7.1)
	lamp.light_color = Color(1.0, 0.86, 0.68)
	lamp.light_energy = 1.05
	lamp.omni_range = 7.2
	lamp.omni_attenuation = 1.25
	add_child(lamp)


func _build_secret_doors() -> void:
	## 餐区 A / B 通往东西暗区的上锁暗门: 木门 + 钢带 + 金色挂锁与提示牌, 解锁后用门轴旋开.
	var wood := _mat(Color("6a4327"), 0.82)
	var wood_dark := _mat(Color("4a2d1a"), 0.85)
	var steel := _mat(Color("8c98a6"), 0.38, 0.8)
	var lock_gold := _mat(Color("e2b24c"), 0.3, 0.75)
	var plate := _mat(Color("7a1f1a"), 0.6, 0.1, Color("ff5a4a"), 1.0)
	for id in SECRET_DOORS.keys():
		var cfg: Dictionary = SECRET_DOORS[id]
		var center: Vector3 = cfg["center"]
		var w: float = float(cfg["width"])
		var panel_w := w - 0.04
		var hinge_x := center.x - w * 0.5 + 0.03
		var pivot := Node3D.new()
		pivot.name = "SecretDoor_" + id
		pivot.position = Vector3(hinge_x, 0.0, center.z)
		add_child(pivot)
		_secret_pivots[id] = pivot
		_box(pivot, Vector3(panel_w, 2.44, 0.12), Vector3(panel_w * 0.5, 1.23, 0.0), wood)
		for by in [0.55, 1.25, 1.95]:
			_box(pivot, Vector3(panel_w, 0.09, 0.16), Vector3(panel_w * 0.5, by, 0.0), steel)
		_box(pivot, Vector3(0.06, 1.0, 0.18), Vector3(panel_w - 0.22, 1.12, 0.0), wood_dark)
		_cyl(pivot, 0.05, 0.05, 0.06, Vector3(panel_w - 0.24, 1.12, 0.11), lock_gold, 12, Vector3(90.0, 0.0, 0.0))
		# 挂锁与提示牌 (朝餐区一侧, 即北面), 未解锁时显示
		var lock_node := Node3D.new()
		lock_node.position = Vector3(panel_w * 0.5, 0.0, 0.0)
		lock_node.rotation_degrees.y = 180.0
		pivot.add_child(lock_node)
		_secret_locks[id] = lock_node
		_box(lock_node, Vector3(0.30, 0.26, 0.12), Vector3(0.0, 1.16, 0.11), lock_gold)
		var shackle := TorusMesh.new()
		shackle.inner_radius = 0.07
		shackle.outer_radius = 0.11
		shackle.rings = 12
		shackle.ring_segments = 8
		var smi := MeshInstance3D.new()
		smi.mesh = shackle
		smi.material_override = steel
		smi.position = Vector3(0.0, 1.33, 0.11)
		smi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		lock_node.add_child(smi)
		_box(lock_node, Vector3(1.14, 0.30, 0.05), Vector3(0.0, 1.86, 0.08), plate)
		_label(lock_node, "密 道 暗 门 · 已 上 锁", Vector3(0.0, 1.86, 0.115), 40, 0.0024, Color("fff4e2"))
		_label(lock_node, "需要 " + str(Items.display_name({"id": cfg["key"]})), Vector3(0.0, 1.62, 0.115), 30, 0.0022, Color("ffe2a0"))
		# 通行阻挡
		var body := StaticBody3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(w, 2.6, 0.34)
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.position = Vector3(center.x, 1.3, center.z)
		body.add_child(cs)
		add_child(body)
		_secret_blockers[id] = body
		_secret_open[id] = 0.0
		# 已解锁 / 已撞破时保持开启
		var locked: bool = bool(secret_locked.get(id, true)) and not bool(secret_broken.get(id, false))
		_set_secret_visual_locked(id, locked)
		_set_secret_blocker(id, locked)
		if not locked:
			_secret_open[id] = 1.0
			pivot.rotation_degrees.y = -96.0


func _build_door_lock(dx: float, dz: float) -> void:
	## 门锁视觉: 横跨两扇门的钢链, 金色挂锁, 红色"已上锁"灯牌与警示灯; 锁上时才显示.
	_lock_root = Node3D.new()
	_lock_root.name = "DoorLock"
	_lock_root.position = Vector3(dx, 0.0, dz)
	_lock_root.visible = false
	add_child(_lock_root)
	var steel := _mat(Color("8c98a6"), 0.35, 0.85)
	var steel_dark := _mat(Color("4b5560"), 0.42, 0.8)
	var lock_gold := _mat(Color("e2b24c"), 0.3, 0.75)
	var plate_red := _mat(Color("b3261e"), 0.55, 0.1, Color("ff5a4a"), 1.4)
	# 锁链横杆 (跨在门缝两侧的门扇上)
	_lock_chain_l = _box(_lock_root, Vector3(3.16, 0.10, 0.10), Vector3(0.0, 1.28, 0.15), steel)
	for i in 11:
		var x := -1.45 + float(i) * 0.29
		_box(_lock_root, Vector3(0.08, 0.20, 0.13), Vector3(x, 1.28, 0.15), steel_dark if i % 2 == 0 else steel)
	# 中央挂锁
	_box(_lock_root, Vector3(0.34, 0.30, 0.16), Vector3(0.0, 1.24, 0.24), lock_gold)
	var shackle := TorusMesh.new()
	shackle.inner_radius = 0.08
	shackle.outer_radius = 0.125
	shackle.rings = 14
	shackle.ring_segments = 8
	var smi := MeshInstance3D.new()
	smi.mesh = shackle
	smi.material_override = steel
	smi.position = Vector3(0.0, 1.43, 0.24)
	smi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_lock_root.add_child(smi)
	# 红色"已上锁"灯牌 (门外一侧可见, 门内一侧也翻面显示)
	_box(_lock_root, Vector3(1.16, 0.32, 0.06), Vector3(0.0, 1.78, 0.20), plate_red)
	_label(_lock_root, "大 门 已 上 锁", Vector3(0.0, 1.78, 0.24), 52, 0.0026, Color("fff4e2"))
	var back := Node3D.new()
	back.position = Vector3(0.0, 0.0, 0.0)
	back.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_lock_root.add_child(back)
	_box(back, Vector3(1.16, 0.32, 0.05), Vector3(0.0, 1.78, 0.17), plate_red)
	_label(back, "大 门 已 上 锁", Vector3(0.0, 1.78, 0.21), 52, 0.0026, Color("fff4e2"))
	_lock_light = OmniLight3D.new()
	_lock_light.position = Vector3(0.0, 1.9, 0.5)
	_lock_light.light_color = Color(1.0, 0.32, 0.26)
	_lock_light.light_energy = 1.4
	_lock_light.omni_range = 4.2
	_lock_root.add_child(_lock_light)
	_lock_built = true


func _apply_door() -> void:
	if _door_l == null or _door_r == null:
		return
	if door_broken:
		# 被撞破: 两扇门倒在门口两侧, 门洞彻底打开
		_door_l.position = Vector3(DOOR_CENTER.x - 1.62, 0.16, DOOR_CENTER.z - 0.42)
		_door_l.rotation_degrees = Vector3(0.0, 24.0, -70.0)
		_door_r.position = Vector3(DOOR_CENTER.x + 1.66, 0.14, DOOR_CENTER.z + 0.36)
		_door_r.rotation_degrees = Vector3(0.0, -20.0, 74.0)
		_set_blocker(false)
		return
	_door_l.rotation_degrees = Vector3.ZERO
	_door_r.rotation_degrees = Vector3.ZERO
	_door_l.position = Vector3(DOOR_CENTER.x - (0.90 + 0.86 * _door_open), 0.0, DOOR_CENTER.z)
	_door_r.position = Vector3(DOOR_CENTER.x + (0.90 + 0.86 * _door_open), 0.0, DOOR_CENTER.z)
	_set_blocker(_door_open <= 0.42)
	if _lock_root != null:
		var shake := 0.0
		if _door_shake_t > 0.0:
			shake = sin(_door_shake_t * 62.0) * _door_shake_t * 0.5
		_lock_root.position.x = DOOR_CENTER.x + shake
		if _lock_light != null and _lock_root.visible:
			_lock_light.light_energy = 1.25 + 0.35 * sin(_time * 5.2)


func _set_blocker(enabled: bool) -> void:
	if _door_blocker == null:
		return
	_door_blocker.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	for c in _door_blocker.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = not enabled


func _build_outdoor() -> void:
	# 广场围栏 (限制玩家活动范围, 走到 z > EXIT_Z 即通关)
	var fence := _mat(Color("7d6e5f"), 0.92)
	var cap := _mat(Color("efe3cd"), 0.85)
	_box(self, Vector3(0.36, 1.05, 6.0), Vector3(-8.78, 0.52, 9.0), fence)
	_box(self, Vector3(0.46, 0.08, 6.0), Vector3(-8.78, 1.08, 9.0), cap)
	_box(self, Vector3(0.36, 1.05, 6.0), Vector3(19.78, 0.52, 9.0), fence)
	_box(self, Vector3(0.46, 0.08, 6.0), Vector3(19.78, 1.08, 9.0), cap)
	_box(self, Vector3(28.9, 1.05, 0.36), Vector3(5.5, 0.52, 11.95), fence)
	_box(self, Vector3(28.9, 0.08, 0.46), Vector3(5.5, 1.08, 11.95), cap)
	_collide_box(Vector3(0.5, 3.0, 6.2), Vector3(-8.85, 1.5, 9.0))
	_collide_box(Vector3(0.5, 3.0, 6.2), Vector3(19.85, 1.5, 9.0))
	_collide_box(Vector3(29.2, 3.0, 0.5), Vector3(5.5, 1.5, 12.0))
	# 门口两侧盆栽
	for sx in [-1.0, 1.0]:
		_add_plant(Vector3(DOOR_CENTER.x + sx * 2.62, 0.0, 6.42), true)
	# 广场路灯
	for lx in [-6.2, 17.2]:
		_cyl(self, 0.06, 0.08, 3.4, Vector3(lx, 1.7, 7.6), _mat(Color("2b2f36"), 0.5, 0.5), 10)
		_ball(self, 0.18, Vector3(lx, 3.45, 7.6), _mat(Color("ffe6b8"), 0.3, 0.0, Color("ffd18a"), 2.4))
		_collide_cyl(0.12, 3.0, Vector3(lx, 1.5, 7.6))
	# 长椅两张
	_add_bench(Vector3(-4.6, 0.0, 10.6), 0.0, true)
	_add_bench(Vector3(15.6, 0.0, 10.6), 180.0, true)
	# 广场补光
	var pl := OmniLight3D.new()
	pl.position = Vector3(5.49, 3.2, 9.3)
	pl.light_color = Color(0.86, 0.90, 1.0)
	pl.light_energy = 0.75
	pl.omni_range = 10.0
	pl.omni_attenuation = 1.3
	add_child(pl)


func _build_reception() -> void:
	var cx := 5.115
	var wood := _mat(Color("8a5f3f"), 0.82)
	var wood_hi := _mat(Color("a57650"), 0.8)
	var wood_dark := _mat(Color("5f3f2b"), 0.82)
	var marble := _mat(Color("f2efe8"), 0.28, 0.05)
	var brass := _mat(Color("c9a45a"), 0.36, 0.55)
	var navy := _mat(Color("1d2f44"), 0.82)
	# 前台柜体 (正面朝南 +Z)
	var cz := -4.03
	_box(self, Vector3(5.6, 0.98, 0.60), Vector3(cx, 0.49, cz), wood)
	_box(self, Vector3(5.72, 0.12, 0.66), Vector3(cx, 0.06, cz), wood_dark)
	for i in 15:
		var sx := cx - 2.52 + float(i) * 0.36
		_box(self, Vector3(0.07, 0.84, 0.05), Vector3(sx, 0.52, cz + 0.315), wood_hi)
	_box(self, Vector3(5.78, 0.09, 0.76), Vector3(cx, 1.025, cz), marble)
	# 台面物件
	_cyl(self, 0.075, 0.075, 0.028, Vector3(cx - 1.5, 1.085, cz - 0.05), brass, 16)
	_ball(self, 0.058, Vector3(cx - 1.5, 1.13, cz - 0.05), brass, Vector3(1.0, 0.82, 1.0))
	_cyl(self, 0.012, 0.012, 0.04, Vector3(cx - 1.5, 1.175, cz - 0.05), brass, 8)
	var menu_stand := Node3D.new()
	menu_stand.position = Vector3(cx + 0.55, 1.07, cz - 0.06)
	menu_stand.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
	add_child(menu_stand)
	_box(menu_stand, Vector3(0.36, 0.44, 0.025), Vector3(0.0, 0.21, 0.0), _mat(Color("f7f2e8"), 0.85))
	_box(menu_stand, Vector3(0.40, 0.05, 0.05), Vector3(0.0, 0.03, -0.03), wood_dark)
	_label(menu_stand, "今日菜单", Vector3(0.0, 0.345, 0.02), 34, 0.0026, Color("2f74bd"))
	_label(menu_stand, "香烤整鸡 · 蘑菇汤", Vector3(0.0, 0.26, 0.02), 20, 0.0022, Color("42556a"))
	_label(menu_stand, "田园沙拉 · 草莓蛋糕", Vector3(0.0, 0.185, 0.02), 20, 0.0022, Color("42556a"))
	_label(menu_stand, "全部吃完即可离店", Vector3(0.0, 0.10, 0.02), 18, 0.0022, Color("b06a3a"))
	var book := Node3D.new()
	book.position = Vector3(cx - 0.15, 1.07, cz + 0.02)
	book.rotation_degrees.y = 14.0
	add_child(book)
	_box(book, Vector3(0.32, 0.04, 0.24), Vector3(0.0, 0.02, 0.0), _mat(Color("274a6e"), 0.8))
	_box(book, Vector3(0.29, 0.012, 0.21), Vector3(0.0, 0.044, 0.0), _mat(Color("f4efe2"), 0.9))
	_cyl(self, 0.05, 0.07, 0.03, Vector3(cx + 1.72, 1.085, cz - 0.14), brass, 12)
	_cyl(self, 0.014, 0.014, 0.30, Vector3(cx + 1.72, 1.24, cz - 0.14), brass, 8)
	_cyl(self, 0.07, 0.13, 0.16, Vector3(cx + 1.72, 1.43, cz - 0.14), _mat(Color("f7e2b0"), 0.6, 0.0, Color("ffcf7e"), 1.5), 14)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(cx + 1.70, 1.52, cz - 0.18)
	lamp.light_color = Color(1.0, 0.80, 0.55)
	lamp.light_energy = 0.7
	lamp.omni_range = 3.0
	add_child(lamp)
	# 前台背景墙 (挂在前台背景墙南面 z=-4.92 上)
	_box(self, Vector3(4.7, 3.2, 0.10), Vector3(cx, 1.65, -4.87), navy)
	_box(self, Vector3(4.82, 0.10, 0.16), Vector3(cx, 3.28, -4.87), brass)
	_box(self, Vector3(4.82, 0.10, 0.16), Vector3(cx, 0.08, -4.87), brass)
	for sx in [-1.72, 1.72]:
		_box(self, Vector3(0.08, 3.1, 0.14), Vector3(cx + sx, 1.65, -4.87), brass)
	_add_title_sprite(self, Vector3(cx, 2.42, -4.79), 2.7)
	_label(self, "前 台  ·  RECEPTION", Vector3(cx, 1.56, -4.78), 44, 0.0030, Color("f0d99a"))
	_label(self, "请 先 登 记 桌 位", Vector3(cx, 1.24, -4.78), 30, 0.0026, Color("c7d5e4"))
	for sx in [-1.95, 1.95]:
		_cyl(self, 0.05, 0.06, 0.05, Vector3(cx + sx, 1.95, -4.82), brass, 10)
		_cyl(self, 0.05, 0.09, 0.16, Vector3(cx + sx, 2.06, -4.82), _mat(Color("ffe3ad"), 0.5, 0.0, Color("ffcf7e"), 1.6), 10)
	# 大厅到前台的主灯
	var main := OmniLight3D.new()
	main.position = Vector3(cx, 2.75, -2.95)
	main.light_color = Color(1.0, 0.88, 0.72)
	main.light_energy = 0.95
	main.omni_range = 8.0
	main.omni_attenuation = 1.25
	add_child(main)
	# 前台排队隔离柱
	for sx in [-1.9, 1.9]:
		_cyl(self, 0.035, 0.14, 0.95, Vector3(cx + sx, 0.475, -2.7), brass, 12)
		_cyl(self, 0.12, 0.15, 0.04, Vector3(cx + sx, 0.02, -2.7), brass, 12)
		_collide_cyl(0.14, 1.0, Vector3(cx + sx, 0.5, -2.7))


func _build_signboard() -> void:
	var root := Node3D.new()
	root.name = "Signboard"
	root.position = Vector3(2.42, 0.0, 4.35)
	root.rotation_degrees.y = -14.0
	add_child(root)
	var brass := _mat(Color("c9a45a"), 0.38, 0.55)
	var navy := _mat(Color("1b2c42"), 0.78)
	var gold_trim := _mat(Color("e6c36f"), 0.4, 0.5)
	_cyl(root, 0.30, 0.34, 0.06, Vector3(0.0, 0.03, 0.0), brass, 20)
	_cyl(root, 0.045, 0.055, 1.04, Vector3(0.0, 0.58, 0.0), brass, 12)
	_box(root, Vector3(0.90, 1.22, 0.08), Vector3(0.0, 1.66, 0.0), navy)
	_box(root, Vector3(0.96, 0.06, 0.11), Vector3(0.0, 2.29, 0.0), gold_trim)
	_box(root, Vector3(0.96, 0.06, 0.11), Vector3(0.0, 1.03, 0.0), gold_trim)
	_box(root, Vector3(0.06, 1.32, 0.11), Vector3(-0.45, 1.66, 0.0), gold_trim)
	_box(root, Vector3(0.06, 1.32, 0.11), Vector3(0.45, 1.66, 0.0), gold_trim)
	_sign_header = _label(root, "指  示  牌", Vector3(0.0, 2.11, 0.048), 32, 0.0025, Color("e6c36f"))
	_sign_main = _label(root, "前台登记", Vector3(0.0, 1.69, 0.048), 60, 0.0028, Color("ffffff"))
	_sign_sub = _label(root, "请先到前台", Vector3(0.0, 1.23, 0.048), 34, 0.0026, Color("a9c4de"))


func _build_pass_window(name_text: String, x: float, z_center: float, opening_z0: float, opening_z1: float, side_west: bool) -> void:
	## 出餐口: 墙洞下半截砌矮柜台 (不可通行), 上方挂保温灯与招牌
	var steel := _mat(Color("c9d2d8"), 0.32, 0.55)
	var steel_dark := _mat(Color("7f8b94"), 0.45, 0.5)
	var wood_dark := _mat(Color("5f3f2b"), 0.82)
	var brass := _mat(Color("c9a45a"), 0.38, 0.55)
	var width := opening_z1 - opening_z0
	_box(self, Vector3(0.62, 0.92, width), Vector3(x, 0.46, z_center), wood_dark)
	_box(self, Vector3(0.82, 0.08, width + 0.10), Vector3(x, 0.96, z_center), steel)
	_box(self, Vector3(0.86, 0.05, width + 0.06), Vector3(x, 0.90, z_center), steel_dark)
	_collide_box(Vector3(0.82, 1.1, width), Vector3(x, 0.55, z_center))
	# 保温灯
	for lz in [z_center - width * 0.24, z_center + width * 0.24]:
		_cyl(self, 0.028, 0.028, 0.60, Vector3(x, 2.72, lz), brass, 8)
		_cyl(self, 0.05, 0.24, 0.18, Vector3(x, 2.40, lz), _mat(Color("b5563f"), 0.5, 0.3), 16)
		_ball(self, 0.07, Vector3(x, 2.31, lz), _mat(Color("ffe3ad"), 0.4, 0.0, Color("ffbf66"), 2.6))
	var pass_lamp := OmniLight3D.new()
	pass_lamp.position = Vector3(x, 2.2, z_center)
	pass_lamp.light_color = Color(1.0, 0.74, 0.46)
	pass_lamp.light_energy = 1.15
	pass_lamp.omni_range = 4.6
	pass_lamp.omni_attenuation = 1.15
	add_child(pass_lamp)
	# 招牌 (两面)
	var label_z := z_center
	var west_face := -90.0
	var east_face := 90.0
	if side_west:
		_label(self, name_text, Vector3(x - 0.22, 3.02, label_z), 46, 0.0032, Color("f0d99a"), Vector3(0.0, west_face, 0.0))
	else:
		_label(self, name_text, Vector3(x + 0.22, 3.02, label_z), 46, 0.0032, Color("f0d99a"), Vector3(0.0, east_face, 0.0))


func _build_pass() -> void:
	# 1 号出餐口在 x=-2.95 墙, 朝餐区 A; 2 号出餐口在 x=13.28 墙, 朝餐区 B
	_build_pass_window("出 餐 口 1", -2.95, -7.45, -8.30, -6.60, true)
	_build_pass_window("出 餐 口 2", 13.28, -7.45, -8.30, -6.60, false)


func _build_tables() -> void:
	var cloth := _mat(Color("f7f4ee"), 0.92)
	var cloth_soft := _mat(Color("e8e2d7"), 0.94)
	var metal := _mat(Color("3a3f46"), 0.45, 0.55)
	var wood := _mat(Color("8a5f3f"), 0.8)
	var wood_dark := _mat(Color("5f3f2b"), 0.82)
	var cushion := _mat(Color("a8574f"), 0.92)
	var vase := _mat(Color("dfeef2"), 0.3, 0.05)
	var flower_cols := [Color("d94b52"), Color("e8b84a"), Color("e17fa0")]
	for idx in TABLES.size():
		var p: Vector3 = TABLES[idx]["pos"]
		var t := Node3D.new()
		t.name = "Table_" + str(TABLES[idx]["num"])
		t.position = p
		add_child(t)
		_cyl(t, 1.02, 1.05, 0.035, Vector3(0.0, 0.775, 0.0), cloth, 28)
		_cyl(t, 1.00, 1.00, 0.05, Vector3(0.0, 0.775, 0.0), cloth, 28)
		_cyl(t, 1.02, 0.94, 0.40, Vector3(0.0, 0.555, 0.0), cloth_soft, 28)
		_cyl(t, 0.085, 0.085, 0.62, Vector3(0.0, 0.31, 0.0), metal, 12)
		_cyl(t, 0.46, 0.52, 0.06, Vector3(0.0, 0.03, 0.0), metal, 22)
		_cyl(t, 0.045, 0.062, 0.15, Vector3(0.0, 0.875, 0.0), vase, 12)
		_cyl(t, 0.012, 0.014, 0.12, Vector3(0.0, 1.0, 0.0), _mat(Color("4f8a3f"), 0.86), 6)
		_ball(t, 0.062, Vector3(0.0, 1.075, 0.0), _mat(flower_cols[idx % 3], 0.7))
		_ball(t, 0.035, Vector3(0.055, 1.045, 0.03), _mat(flower_cols[(idx + 1) % 3], 0.7))
		var card := Node3D.new()
		card.position = Vector3(0.62, 0.80, 0.50)
		card.rotation_degrees.y = 26.0
		t.add_child(card)
		_box(card, Vector3(0.19, 0.16, 0.03), Vector3(0.0, 0.08, 0.0), _mat(Color("fbf7ee"), 0.85))
		_box(card, Vector3(0.20, 0.022, 0.038), Vector3(0.0, 0.165, 0.0), _mat(Color("2f74bd"), 0.8))
		var num_lbl := _label(card, str(TABLES[idx]["num"]), Vector3(0.0, 0.078, 0.018), 60, 0.0026, Color("2f74bd"))
		_tent_labels.append(num_lbl)
		_build_chair(t, Vector3(-CHAIR_OFFSET, 0.0, 0.0), 90.0, wood, wood_dark, cushion)
		_build_chair(t, Vector3(CHAIR_OFFSET, 0.0, 0.0), -90.0, wood, wood_dark, cushion)
		# 吊灯
		var lamp_root := Node3D.new()
		lamp_root.position = Vector3(p.x, 0.0, p.z)
		add_child(lamp_root)
		_cyl(lamp_root, 0.014, 0.014, 0.55, Vector3(0.0, 3.30, 0.0), _mat(Color("2b2f36"), 0.5, 0.5), 8)
		_cyl(lamp_root, 0.055, 0.30, 0.24, Vector3(0.0, 2.92, 0.0), _mat(Color("2f4a68"), 0.65, 0.2), 18)
		_cyl(lamp_root, 0.075, 0.075, 0.03, Vector3(0.0, 2.80, 0.0), _mat(Color("d7b46a"), 0.4, 0.5), 14)
		_ball(lamp_root, 0.085, Vector3(0.0, 2.74, 0.0), _mat(Color("ffe6b8"), 0.3, 0.0, Color("ffd18a"), 2.8))
		var omni := OmniLight3D.new()
		omni.position = Vector3(0.0, 2.56, 0.0)
		omni.light_color = Color(1.0, 0.84, 0.64)
		omni.light_energy = 1.1
		omni.omni_range = 5.2
		omni.omni_attenuation = 1.35
		if idx == 1 or idx == 8:
			omni.shadow_enabled = true
			omni.shadow_bias = 0.06
		lamp_root.add_child(omni)


func _build_chair(parent: Node3D, pos: Vector3, yaw_deg: float, wood: Material, wood_dark: Material, cushion: Material) -> void:
	var c := Node3D.new()
	c.position = pos
	c.rotation_degrees.y = yaw_deg
	parent.add_child(c)
	_box(c, Vector3(0.46, 0.055, 0.46), Vector3(0.0, 0.49, 0.0), wood)
	_box(c, Vector3(0.40, 0.028, 0.40), Vector3(0.0, 0.531, 0.0), cushion)
	for sx in [-0.195, 0.195]:
		for sz in [-0.195, 0.195]:
			_box(c, Vector3(0.05, 0.49, 0.05), Vector3(sx, 0.245, sz), wood_dark)
		_box(c, Vector3(0.05, 0.56, 0.05), Vector3(sx, 0.80, -0.205), wood_dark)
	_box(c, Vector3(0.45, 0.10, 0.055), Vector3(0.0, 1.05, -0.205), wood)
	_box(c, Vector3(0.41, 0.04, 0.035), Vector3(0.0, 0.90, -0.205), wood_dark)
	_box(c, Vector3(0.41, 0.04, 0.035), Vector3(0.0, 0.77, -0.205), wood_dark)


# ---------------------------------------------------------------- 各区域装饰

func _build_decor() -> void:
	_build_decor_hall()
	_build_decor_reception()
	_build_decor_staff()
	_build_decor_toilet()
	_build_decor_dining("A")
	_build_decor_dining("B")
	_build_decor_office()
	_build_decor_guard_room()
	_build_decor_dark_zones()


func _add_plant(pos: Vector3, with_collide: bool = true) -> void:
	var pot := _mat(Color("a65f45"), 0.9)
	var green := _mat(Color("3f7a46"), 0.86)
	var green_hi := _mat(Color("5f9a54"), 0.86)
	var trunk := _mat(Color("6a4a35"), 0.9)
	_cyl(self, 0.30, 0.23, 0.46, pos + Vector3(0.0, 0.23, 0.0), pot, 16)
	_cyl(self, 0.26, 0.26, 0.03, pos + Vector3(0.0, 0.46, 0.0), _mat(Color("4a3a2c"), 0.95), 14)
	_cyl(self, 0.04, 0.055, 0.66, pos + Vector3(0.0, 0.80, 0.0), trunk, 8)
	_ball(self, 0.36, pos + Vector3(0.0, 1.36, 0.0), green, Vector3(1.0, 1.1, 1.0))
	_ball(self, 0.25, pos + Vector3(-0.22, 1.22, 0.10), green_hi)
	_ball(self, 0.23, pos + Vector3(0.20, 1.58, -0.06), green_hi)
	_ball(self, 0.20, pos + Vector3(0.10, 1.18, -0.20), green)
	if with_collide:
		_collide_cyl(0.32, 1.4, pos + Vector3(0.0, 0.7, 0.0))


func _add_bench(pos: Vector3, yaw_deg: float, with_collide: bool = false) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var wood := _mat(Color("8a5f3f"), 0.82)
	var dark := _mat(Color("5f3f2b"), 0.82)
	_box(root, Vector3(1.8, 0.08, 0.48), Vector3(0.0, 0.46, 0.0), wood)
	_box(root, Vector3(1.8, 0.46, 0.08), Vector3(0.0, 0.82, -0.24), wood)
	for sx in [-0.72, 0.72]:
		_box(root, Vector3(0.10, 0.46, 0.44), Vector3(sx, 0.23, 0.0), dark)
	if with_collide:
		_collide_box(Vector3(1.86, 0.7, 0.56), pos + Vector3(0.0, 0.35, 0.0), yaw_deg)


func _add_crate(pos: Vector3, size: Vector3, yaw_deg: float = 0.0, with_collide: bool = false) -> void:
	var wood := _mat(Color("7d5a3c"), 0.9)
	var dark := _mat(Color("4f3623"), 0.9)
	_box(self, size, pos + Vector3(0.0, size.y * 0.5, 0.0), wood, Vector3(0.0, yaw_deg, 0.0))
	_box(self, Vector3(size.x + 0.04, 0.08, size.z + 0.04), pos + Vector3(0.0, size.y - 0.04, 0.0), dark, Vector3(0.0, yaw_deg, 0.0))
	_box(self, Vector3(size.x + 0.04, 0.08, size.z + 0.04), pos + Vector3(0.0, 0.06, 0.0), dark, Vector3(0.0, yaw_deg, 0.0))
	if with_collide:
		_collide_box(size, pos + Vector3(0.0, size.y * 0.5, 0.0), yaw_deg)


func _add_lamp(pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.25
	add_child(l)


func _build_decor_hall() -> void:
	# 盆栽与长椅
	_add_plant(Vector3(-1.65, 0.0, 5.05))
	_add_plant(Vector3(12.2, 0.0, 5.05))
	_add_plant(Vector3(-1.65, 0.0, -0.1))
	_add_plant(Vector3(12.2, 0.0, -0.1))
	_add_bench(Vector3(-1.6, 0.0, 2.6), 90.0, true)
	_add_bench(Vector3(12.2, 0.0, 1.4), -90.0, true)
	# 两侧墙面挂画
	var frame_gold := _mat(Color("c9a45a"), 0.4, 0.5)
	var arts := [
		{"pos": Vector3(-2.72, 2.3, 4.55), "yaw": 90.0, "base": Color("3b6ea5"), "a": Color("e8b84a"), "b": Color("d94b52")},
		{"pos": Vector3(13.03, 2.3, 4.6), "yaw": -90.0, "base": Color("5c8a5e"), "a": Color("f2e2c4"), "b": Color("d97b3a")},
	]
	for art in arts:
		var a := Node3D.new()
		a.position = art["pos"]
		a.rotation_degrees.y = float(art["yaw"])
		add_child(a)
		_box(a, Vector3(1.30, 0.92, 0.06), Vector3.ZERO, frame_gold)
		_box(a, Vector3(1.16, 0.78, 0.07), Vector3.ZERO, _mat(art["base"], 0.88))
		_ball(a, 0.20, Vector3(-0.25, 0.10, 0.02), _mat(art["a"], 0.8), Vector3(1.0, 0.9, 0.12))
		_ball(a, 0.15, Vector3(0.26, -0.12, 0.02), _mat(art["b"], 0.8), Vector3(1.0, 1.0, 0.12))
		_ball(a, 0.10, Vector3(0.18, 0.20, 0.02), _mat(art["a"], 0.8), Vector3(1.0, 1.0, 0.12))
	# 大门内侧迎宾牌
	var wel := Node3D.new()
	wel.position = Vector3(DOOR_CENTER.x - 2.55, 1.75, 5.64)
	wel.rotation_degrees.y = 180.0
	add_child(wel)
	_box(wel, Vector3(1.15, 0.46, 0.05), Vector3.ZERO, _mat(Color("1f324a"), 0.8))
	_label(wel, "欢迎光临 67 餐厅", Vector3(0.0, 0.02, 0.03), 40, 0.0026, Color("f6e6b8"))
	# 殿堂区域招牌与大吊灯 (v0.9: 墙标与黑板离墙 6cm 以上, 避免与墙面贴图闪烁)
	_zone_label("殿 堂 · 安 保 区", Vector3(5.5, 2.98, -0.84), 0.0, 46, Color("f0d99a"))
	_zone_label("安 保 区", Vector3(13.02, 2.5, 4.3), -90.0, 40, Color("f0d99a"))
	# 安保检查点: 隔离柱 + 警示牌
	var brass := _mat(Color("c9a45a"), 0.38, 0.55)
	for sx in [9.7, 11.8]:
		_cyl(self, 0.035, 0.14, 0.95, Vector3(sx, 0.475, 4.75), brass, 12)
		_cyl(self, 0.12, 0.15, 0.04, Vector3(sx, 0.02, 4.75), brass, 12)
		_collide_cyl(0.14, 1.0, Vector3(sx, 0.5, 4.75))
	_box(self, Vector3(2.1, 0.06, 0.06), Vector3(10.75, 0.86, 4.75), _mat(Color("8a2f2f"), 0.9))
	var warn := Node3D.new()
	warn.position = Vector3(10.75, 1.55, 4.75)
	warn.rotation_degrees.y = 180.0
	add_child(warn)
	_box(warn, Vector3(1.15, 0.42, 0.05), Vector3.ZERO, _mat(Color("1f324a"), 0.8))
	_label(warn, "未结账请勿进入安保区", Vector3(0.0, 0.02, 0.032), 30, 0.0024, Color("f6d78a"))
	# 店长代理处小桌 (殿堂西墙边)
	_add_desk(Vector3(-2.12, 0.0, 0.6), 0.55, 1.15, true)
	_zone_label("店长代理处", Vector3(-2.42, 2.55, 0.6), 90.0, 34, Color("f0d99a"))
	# 殿堂灯光
	_add_lamp(Vector3(2.6, 3.0, 2.9), Color(1.0, 0.88, 0.72), 1.05, 8.5)
	_add_lamp(Vector3(9.6, 3.0, 2.3), Color(1.0, 0.88, 0.72), 1.0, 8.5)


func _add_desk(pos: Vector3, width: float, depth: float, with_collide: bool) -> void:
	var wood := _mat(Color("7a5236"), 0.82)
	var top := _mat(Color("9a6b45"), 0.72)
	var dark := _mat(Color("4f3623"), 0.85)
	_box(self, Vector3(width, 0.08, depth), pos + Vector3(0.0, 0.76, 0.0), top)
	_box(self, Vector3(width - 0.12, 0.70, depth - 0.12), pos + Vector3(0.0, 0.37, 0.0), wood)
	_box(self, Vector3(width + 0.04, 0.06, depth + 0.04), pos + Vector3(0.0, 0.04, 0.0), dark)
	if with_collide:
		_collide_box(Vector3(width, 0.85, depth), pos + Vector3(0.0, 0.425, 0.0))


func _build_decor_reception() -> void:
	# 前台服务区两侧墙面菜单黑板
	_add_chalkboard(Vector3(-2.69, 2.2, -3.1), 90.0, "今日推荐", ["香烤整鸡   ★★★", "奶油蘑菇汤  ★★", "田园沙拉   ★★", "草莓蛋糕   ★★★"])
	_add_chalkboard(Vector3(13.01, 2.2, -3.9), -90.0, "店规", ["请先到前台登记", "按 E 可以吃东西", "吃完后到前台结账", "结账后找大门警卫开门"])
	_zone_label("前 台 服 务 区", Vector3(10.0, 2.75, -1.40), 0.0, 34, Color("f0d99a"))


func _add_chalkboard(pos: Vector3, yaw_deg: float, title: String, lines: Array, text_size: int = 30) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation_degrees.y = yaw_deg
	add_child(b)
	_box(b, Vector3(1.42, 0.95, 0.05), Vector3.ZERO, _mat(Color("26343c"), 0.92))
	var frame := _mat(Color("8a5f3f"), 0.82)
	_box(b, Vector3(1.56, 0.07, 0.09), Vector3(0.0, 0.50, 0.0), frame)
	_box(b, Vector3(1.56, 0.07, 0.09), Vector3(0.0, -0.50, 0.0), frame)
	_box(b, Vector3(0.07, 1.07, 0.09), Vector3(-0.75, 0.0, 0.0), frame)
	_box(b, Vector3(0.07, 1.07, 0.09), Vector3(0.75, 0.0, 0.0), frame)
	_label(b, title, Vector3(0.0, 0.34, 0.035), 46, 0.0030, Color("f6e6b8"))
	for i in lines.size():
		_label(b, str(lines[i]), Vector3(0.0, 0.17 - float(i) * 0.155, 0.035), text_size, 0.0026, Color("e8eef2"))


func _build_decor_staff() -> void:
	var steel := _mat(Color("c9d2d8"), 0.32, 0.55)
	var steel_dark := _mat(Color("7f8b94"), 0.45, 0.5)
	var wood_dark := _mat(Color("5f3f2b"), 0.82)
	# 北墙置物架 (靠厕所墙, 避开 x 5.6..7.4 的厕所门)
	for seg in [[-2.2, 4.6, -9.35], [8.4, 10.6, -9.35]]:
		var sx0: float = float(seg[0])
		var sx1: float = float(seg[1])
		var sz: float = float(seg[2])
		var cx := (sx0 + sx1) * 0.5
		var w := sx1 - sx0
		_box(self, Vector3(w, 1.9, 0.42), Vector3(cx, 0.95, sz - 0.12), steel_dark)
		for shelf_y in [0.35, 0.85, 1.35, 1.82]:
			_box(self, Vector3(w, 0.05, 0.52), Vector3(cx, shelf_y, sz + 0.02), steel)
		_collide_box(Vector3(w, 1.9, 0.56), Vector3(cx, 0.95, sz))
		# 架上锅, 盘与箱子
		_cyl(self, 0.15, 0.13, 0.20, Vector3(cx - w * 0.28, 0.55, sz + 0.02), steel, 14)
		_cyl(self, 0.17, 0.17, 0.03, Vector3(cx - w * 0.28, 0.67, sz + 0.02), steel_dark, 14)
		for i in 4:
			_cyl(self, 0.14, 0.14, 0.012, Vector3(cx + w * 0.18, 1.42 + float(i) * 0.014, sz + 0.02), _mat(Color("f3f5f6"), 0.4), 14)
		_box(self, Vector3(0.52, 0.34, 0.38), Vector3(cx + w * 0.32, 1.07, sz + 0.02), _mat(Color("b5563f"), 0.7))
	# 操作台两张 (靠出餐口两侧)
	for tx in [-1.55, 11.65]:
		_box(self, Vector3(1.5, 0.9, 0.62), Vector3(tx, 0.45, -8.95), wood_dark)
		_box(self, Vector3(1.62, 0.08, 0.72), Vector3(tx, 0.94, -8.95), steel)
		_collide_box(Vector3(1.62, 1.0, 0.72), Vector3(tx, 0.5, -8.95))
		_cyl(self, 0.20, 0.18, 0.24, Vector3(tx - 0.35, 1.10, -8.95), steel, 16)
		_cyl(self, 0.22, 0.22, 0.035, Vector3(tx - 0.35, 1.24, -8.95), steel_dark, 16)
		for i in 3:
			_cyl(self, 0.14, 0.14, 0.012, Vector3(tx + 0.28, 0.99 + float(i) * 0.014, -8.95), _mat(Color("f3f5f6"), 0.4), 14)
	# 员工储物柜 (靠前台背景墙北面, 避开门洞 x 10.9..12.7)
	for i in 5:
		var lx := 1.0 + float(i) * 0.62
		_box(self, Vector3(0.56, 1.9, 0.42), Vector3(lx, 0.95, -5.72), _mat(Color("41586d"), 0.72))
		_box(self, Vector3(0.04, 0.12, 0.03), Vector3(lx + 0.16, 1.1, -5.50), steel)
		_box(self, Vector3(0.22, 0.03, 0.02), Vector3(lx, 1.55, -5.50), steel_dark)
	_collide_box(Vector3(3.3, 1.9, 0.5), Vector3(2.24, 0.95, -5.72))
	# 中部备餐台
	_box(self, Vector3(2.0, 0.9, 0.8), Vector3(5.05, 0.45, -7.75), wood_dark)
	_box(self, Vector3(2.12, 0.08, 0.92), Vector3(5.05, 0.94, -7.75), steel)
	_collide_box(Vector3(2.12, 1.0, 0.92), Vector3(5.05, 0.5, -7.75))
	_cyl(self, 0.16, 0.15, 0.18, Vector3(4.55, 1.06, -7.75), _mat(Color("b5563f"), 0.5, 0.3), 14)
	_cyl(self, 0.15, 0.15, 0.02, Vector3(5.45, 1.0, -7.75), steel, 14)
	_zone_label("服 务 员 后 勤 处", Vector3(5.05, 2.95, -9.60), 0.0, 42, Color("f0d99a"))
	_add_lamp(Vector3(5.05, 3.0, -6.8), Color(1.0, 0.9, 0.76), 0.95, 8.0)


func _build_decor_toilet() -> void:
	var white := _mat(Color("f4f6f8"), 0.5)
	var blue := _mat(Color("5f8fb5"), 0.6)
	var steel := _mat(Color("c9d2d8"), 0.32, 0.55)
	# 两间隔间 (靠北墙)
	for sx in [2.2, 4.4]:
		_box(self, Vector3(1.9, 2.1, 0.08), Vector3(sx, 1.05, -12.30), blue)
		_box(self, Vector3(0.08, 2.1, 1.3), Vector3(sx - 0.95, 1.05, -12.76 + 0.65), blue)
		_box(self, Vector3(0.08, 2.1, 1.3), Vector3(sx + 0.95, 1.05, -12.76 + 0.65), blue)
		_cyl(self, 0.22, 0.20, 0.42, Vector3(sx, 0.21, -12.15), white, 14)
		_box(self, Vector3(0.46, 0.72, 0.20), Vector3(sx, 0.70, -12.56), white)
		_collide_box(Vector3(1.9, 1.4, 0.5), Vector3(sx, 0.7, -12.35))
	# 洗手台 (靠南墙)
	for sx in [9.0, 10.6]:
		_box(self, Vector3(1.1, 0.82, 0.46), Vector3(sx, 0.41, -10.72), white)
		_cyl(self, 0.20, 0.16, 0.10, Vector3(sx, 0.86, -10.72), white, 16)
		_cyl(self, 0.02, 0.02, 0.22, Vector3(sx, 1.02, -10.92), steel, 8)
		_collide_box(Vector3(1.1, 0.9, 0.5), Vector3(sx, 0.45, -10.72))
	# 镜面
	_box(self, Vector3(3.0, 1.0, 0.04), Vector3(9.8, 1.75, -10.42), _mat(Color("cfe6ff"), 0.1, 0.6, Color("9fc4e0"), 0.25))
	_zone_label("厕  所", Vector3(6.5, 2.72, -9.60), 0.0, 44, Color("c7d5e4"))
	_add_lamp(Vector3(5.2, 2.9, -11.55), Color(0.82, 0.92, 1.0), 0.9, 6.4)


func _build_decor_dining(zone: String) -> void:
	var west_x := -14.08
	var east_x := 25.72
	var glass := _mat(Color("cfe6ff"), 0.2, 0.0, Color("bfe0ff"), 0.85)
	var white := _mat(Color("f7f2e8"), 0.75)
	var wood := _mat(Color("6a4a35"), 0.82)
	if zone == "A":
		for wz in [-5.95, -9.05]:
			_box(self, Vector3(0.05, 1.5, 2.2), Vector3(west_x, 2.05, wz), glass)
			_box(self, Vector3(0.14, 0.09, 2.42), Vector3(west_x + 0.04, 2.86, wz), white)
			_box(self, Vector3(0.14, 0.09, 2.42), Vector3(west_x + 0.04, 1.24, wz), white)
			_box(self, Vector3(0.14, 1.66, 0.09), Vector3(west_x + 0.04, 2.05, wz - 1.14), white)
			_box(self, Vector3(0.14, 1.66, 0.09), Vector3(west_x + 0.04, 2.05, wz + 1.14), white)
			_box(self, Vector3(0.10, 1.5, 0.05), Vector3(west_x + 0.04, 2.05, wz), white)
			_box(self, Vector3(0.10, 0.05, 2.2), Vector3(west_x + 0.04, 2.22, wz), white)
			_box(self, Vector3(0.26, 0.07, 2.52), Vector3(west_x + 0.06, 1.18, wz), wood)
			_box(self, Vector3(0.18, 0.24, 2.52), Vector3(west_x + 0.08, 2.96, wz), _mat(Color("93393b"), 0.92))
		_zone_label("餐 区 A", Vector3(-3.20, 2.95, -2.85), -90.0, 44, Color("f0d99a"))
		_add_chalkboard(Vector3(-3.21, 2.15, -5.2), -90.0, "餐区 A 推荐", ["香烤整鸡   ★★★", "奶油蘑菇汤  ★★", "田园沙拉   ★★", "草莓蛋糕   ★★★"])
		_add_plant(Vector3(-13.72, 0.0, -2.25))
		_add_plant(Vector3(-13.72, 0.0, -12.25))
		_add_plant(Vector3(-6.8, 0.0, -12.3), false)
	else:
		for wz in [-5.95, -9.05]:
			_box(self, Vector3(0.05, 1.5, 2.2), Vector3(east_x, 2.05, wz), glass)
			_box(self, Vector3(0.14, 0.09, 2.42), Vector3(east_x - 0.04, 2.86, wz), white)
			_box(self, Vector3(0.14, 0.09, 2.42), Vector3(east_x - 0.04, 1.24, wz), white)
			_box(self, Vector3(0.14, 1.66, 0.09), Vector3(east_x - 0.04, 2.05, wz - 1.14), white)
			_box(self, Vector3(0.14, 1.66, 0.09), Vector3(east_x - 0.04, 2.05, wz + 1.14), white)
			_box(self, Vector3(0.10, 1.5, 0.05), Vector3(east_x - 0.04, 2.05, wz), white)
			_box(self, Vector3(0.10, 0.05, 2.2), Vector3(east_x - 0.04, 2.22, wz), white)
			_box(self, Vector3(0.26, 0.07, 2.52), Vector3(east_x - 0.06, 1.18, wz), wood)
			_box(self, Vector3(0.18, 0.24, 2.52), Vector3(east_x - 0.08, 2.96, wz), _mat(Color("93393b"), 0.92))
		_zone_label("餐 区 B", Vector3(13.56, 2.95, -2.85), 90.0, 44, Color("f0d99a"))
		_add_chalkboard(Vector3(13.56, 2.15, -5.2), 90.0, "餐区 B 推荐", ["香烤整鸡   ★★★", "奶油蘑菇汤  ★★", "田园沙拉   ★★", "草莓蛋糕   ★★★"])
		_add_plant(Vector3(25.25, 0.0, -2.3))
		_add_plant(Vector3(25.25, 0.0, -12.15))
		_add_plant(Vector3(18.6, 0.0, -12.3), false)


func _build_decor_office() -> void:
	var wood := _mat(Color("6d4326"), 0.78)
	var wood_dark := _mat(Color("452a18"), 0.85)
	var marble := _mat(Color("efe9dc"), 0.3, 0.05)
	var brass := _mat(Color("c9a45a"), 0.38, 0.55)
	# 办公桌与老板椅
	_add_desk(Vector3(-5.7, 0.0, 3.7), 2.0, 0.9, true)
	_box(self, Vector3(0.44, 0.85, 0.42), Vector3(-5.7, 0.45, 4.46), _mat(Color("3a2a22"), 0.9))
	_box(self, Vector3(0.50, 0.10, 0.46), Vector3(-5.7, 0.94, 4.46), _mat(Color("7a2f2f"), 0.9))
	# 桌面台灯与名牌
	_cyl(self, 0.05, 0.07, 0.03, Vector3(-4.95, 0.82, 3.9), brass, 12)
	_cyl(self, 0.014, 0.014, 0.30, Vector3(-4.95, 0.97, 3.9), brass, 8)
	_cyl(self, 0.07, 0.13, 0.16, Vector3(-4.95, 1.16, 3.9), _mat(Color("f7d9a0"), 0.6, 0.0, Color("ffbf6e"), 1.6), 14)
	_box(self, Vector3(0.5, 0.10, 0.16), Vector3(-5.7, 0.85, 3.35), marble)
	_label(self, "艾 慕 杰", Vector3(-5.7, 0.855, 3.26), 26, 0.0018, Color("2b2f36"))
	# 文件柜 (靠北墙)
	for i in 3:
		var fx := -7.4 + float(i) * 0.72
		_box(self, Vector3(0.66, 2.0, 0.5), Vector3(fx, 1.0, -0.5), wood_dark)
		_box(self, Vector3(0.5, 0.04, 0.03), Vector3(fx, 0.82 + float(i % 3) * 0.1, -0.24), brass)
	_collide_box(Vector3(2.2, 2.0, 0.56), Vector3(-6.68, 1.0, -0.5))
	# 沙发 (靠东墙, 避开门洞 z 1.9..3.6)
	_box(self, Vector3(0.78, 0.45, 1.5), Vector3(-3.42, 0.22, 0.45), _mat(Color("5b2f2f"), 0.92))
	_box(self, Vector3(0.26, 0.72, 1.5), Vector3(-3.16, 0.55, 0.45), _mat(Color("4f2727"), 0.92))
	_collide_box(Vector3(0.8, 0.8, 1.54), Vector3(-3.42, 0.4, 0.45))
	# 挂画与经理标记
	var frame_gold := _mat(Color("c9a45a"), 0.4, 0.5)
	var a := Node3D.new()
	a.position = Vector3(-5.8, 2.35, 5.60)
	a.rotation_degrees.y = 180.0
	add_child(a)
	_box(a, Vector3(1.5, 1.05, 0.06), Vector3.ZERO, frame_gold)
	_box(a, Vector3(1.34, 0.9, 0.07), Vector3.ZERO, _mat(Color("6d3030"), 0.86))
	_ball(a, 0.24, Vector3(-0.25, 0.08, 0.02), _mat(Color("e8b84a"), 0.8), Vector3(1.0, 0.9, 0.12))
	_ball(a, 0.16, Vector3(0.28, -0.10, 0.02), _mat(Color("d7d0c0"), 0.8), Vector3(1.0, 1.0, 0.12))
	_zone_label("领 导 办 公 室", Vector3(-2.42, 2.95, 2.75), 90.0, 38, Color("f0d99a"))
	# 墙角箱子 (藏住暗门方向, 但不挡 z 4.2..5.4 的暗门)
	_add_crate(Vector3(-4.2, 0.0, 5.1), Vector3(0.8, 0.7, 0.7), 12.0, true)
	_add_crate(Vector3(-4.95, 0.0, 5.2), Vector3(0.6, 0.5, 0.6), -8.0, false)
	_add_lamp(Vector3(-5.8, 2.9, 2.4), Color(1.0, 0.80, 0.62), 0.9, 7.6)


func _build_decor_guard_room() -> void:
	var steel := _mat(Color("c9d2d8"), 0.32, 0.55)
	var steel_dark := _mat(Color("7f8b94"), 0.45, 0.5)
	var navy := _mat(Color("263e63"), 0.8)
	var wood_dark := _mat(Color("5f3f2b"), 0.82)
	# 一排储物柜 (靠北墙, 避开门洞 z 1.2..2.9 与暗门 z 4.35..5.55)
	for i in 7:
		var lx := 14.25 + float(i) * 0.7
		_box(self, Vector3(0.64, 2.0, 0.46), Vector3(lx, 1.0, -0.5), navy)
		_box(self, Vector3(0.05, 0.14, 0.04), Vector3(lx + 0.2, 1.12, -0.26), steel)
		_box(self, Vector3(0.26, 0.04, 0.03), Vector3(lx, 1.64, -0.26), steel_dark)
	_collide_box(Vector3(4.9, 2.0, 0.52), Vector3(16.35, 1.0, -0.5))
	# 军械桌与装备架
	_add_desk(Vector3(17.6, 0.0, 1.25), 1.9, 0.8, true)
	for i in 3:
		_box(self, Vector3(0.06, 0.06, 0.62), Vector3(17.0 + float(i) * 0.32, 0.88, 1.2), _mat(Color("2b2f36"), 0.5, 0.4), Vector3(0.0, 0.0, 0.0))
		_box(self, Vector3(0.12, 0.16, 0.10), Vector3(17.0 + float(i) * 0.32, 0.96, 1.2), _mat(Color("2b3038"), 0.6, 0.3))
	_box(self, Vector3(0.7, 0.36, 0.4), Vector3(18.3, 1.0, 1.22), _mat(Color("3c4a3a"), 0.8))
	# 值班板
	var board := Node3D.new()
	board.position = Vector3(19.86, 2.05, 1.45)
	board.rotation_degrees.y = -90.0
	add_child(board)
	_box(board, Vector3(1.9, 1.1, 0.05), Vector3.ZERO, _mat(Color("2c3a48"), 0.86))
	_box(board, Vector3(2.02, 0.07, 0.09), Vector3(0.0, 0.58, 0.0), wood_dark)
	_box(board, Vector3(2.02, 0.07, 0.09), Vector3(0.0, -0.58, 0.0), wood_dark)
	_label(board, "值 班 表", Vector3(0.0, 0.34, 0.035), 42, 0.0028, Color("f0d99a"))
	_label(board, "大门 1 人   巡逻 5 人", Vector3(0.0, 0.12, 0.035), 26, 0.0024, Color("dfe8f2"))
	_label(board, "餐区 A / B 各 1 人", Vector3(0.0, -0.08, 0.035), 26, 0.0024, Color("dfe8f2"))
	_label(board, "狗警卫 / 长驻后勤处", Vector3(0.0, -0.30, 0.035), 26, 0.0024, Color("f0b46a"))
	_zone_label("警 卫 后 勤 处", Vector3(13.56, 2.95, 2.05), -90.0, 38, Color("f0d99a"))
	# 角落的狗警卫卧垫与食盆
	_cyl(self, 0.48, 0.52, 0.10, Vector3(15.2, 0.05, 5.05), _mat(Color("3a4d6a"), 0.94), 20)
	_cyl(self, 0.18, 0.14, 0.10, Vector3(16.2, 0.05, 5.2), steel, 14)
	_add_lamp(Vector3(16.7, 2.9, 2.3), Color(0.88, 0.93, 1.0), 0.92, 7.6)


func _build_decor_dark_zones() -> void:
	# 西暗区: 木箱, 木桶, 低矮杂物, 暗黄小灯
	_add_crate(Vector3(-16.6, 0.0, -0.6), Vector3(0.9, 0.85, 0.9), 8.0, true)
	_add_crate(Vector3(-16.5, 0.0, 0.5), Vector3(0.75, 0.6, 0.75), -14.0, false)
	_add_crate(Vector3(-16.55, 0.85, -0.6), Vector3(0.6, 0.5, 0.6), 20.0, false)
	_add_crate(Vector3(-16.4, 0.0, 4.9), Vector3(1.0, 0.9, 0.8), 4.0, true)
	_cyl(self, 0.36, 0.40, 0.86, Vector3(-15.4, 0.43, 5.15), _mat(Color("6a4a35"), 0.9), 16)
	_cyl(self, 0.40, 0.40, 0.05, Vector3(-15.4, 0.50, 5.15), _mat(Color("3a3f46"), 0.5, 0.5), 16)
	_add_crate(Vector3(-9.9, 0.0, 4.9), Vector3(0.85, 0.8, 0.8), -6.0, true)
	_zone_label("暗 区 · 通 往 领 导 办 公 室", Vector3(-13.3, 2.6, 5.60), 180.0, 30, Color("b9a079"))
	_ball(self, 0.10, Vector3(-13.4, 2.75, 2.6), _mat(Color("ffcf7e"), 0.4, 0.0, Color("ffb04a"), 2.0))
	_cyl(self, 0.014, 0.014, 0.7, Vector3(-13.4, 3.25, 2.6), _mat(Color("2b2f36"), 0.5, 0.5), 8)
	_add_lamp(Vector3(-13.4, 2.6, 2.4), Color(1.0, 0.72, 0.46), 0.55, 8.2)
	# 东暗区
	_add_crate(Vector3(27.9, 0.0, -0.25), Vector3(0.95, 0.85, 0.9), -6.0, true)
	_add_crate(Vector3(28.0, 0.0, 0.75), Vector3(0.7, 0.55, 0.7), 12.0, false)
	_add_crate(Vector3(27.85, 0.85, -0.25), Vector3(0.62, 0.5, 0.62), 18.0, false)
	_add_crate(Vector3(27.8, 0.0, 4.85), Vector3(1.0, 0.9, 0.85), -4.0, true)
	_cyl(self, 0.36, 0.40, 0.86, Vector3(26.85, 0.43, 5.15), _mat(Color("6a4a35"), 0.9), 16)
	_cyl(self, 0.40, 0.40, 0.05, Vector3(26.85, 0.50, 5.15), _mat(Color("3a3f46"), 0.5, 0.5), 16)
	_add_crate(Vector3(21.0, 0.0, 4.95), Vector3(0.8, 0.75, 0.8), 10.0, true)
	_zone_label("暗 区 · 通 往 警 卫 后 勤 处", Vector3(24.4, 2.6, 5.60), 180.0, 30, Color("b9a079"))
	_ball(self, 0.10, Vector3(24.4, 2.75, 2.3), _mat(Color("ffd58a"), 0.4, 0.0, Color("ffb04a"), 2.0))
	_cyl(self, 0.014, 0.014, 0.7, Vector3(24.4, 3.25, 2.3), _mat(Color("2b2f36"), 0.5, 0.5), 8)
	_add_lamp(Vector3(24.4, 2.6, 2.2), Color(1.0, 0.72, 0.46), 0.55, 8.2)


func _zone_label(text: String, pos: Vector3, yaw_deg: float, font_size: int, color: Color) -> Label3D:
	return _label(self, text, pos, font_size, 0.0030, color, Vector3(0.0, yaw_deg, 0.0))


func _build_beacon() -> void:
	_beacon = Node3D.new()
	_beacon.name = "Beacon"
	_beacon.visible = false
	add_child(_beacon)
	var ring := CylinderMesh.new()
	ring.top_radius = 1.30
	ring.bottom_radius = 1.30
	ring.height = 0.012
	ring.radial_segments = 36
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.82, 0.36, 0.55)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.78, 0.30)
	ring_mat.emission_energy_multiplier = 1.6
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring
	ring_mi.material_override = ring_mat
	ring_mi.position = Vector3(0.0, 0.03, 0.0)
	_beacon.add_child(ring_mi)
	_beacon_arrow = Node3D.new()
	_beacon_arrow.position = Vector3(0.0, 1.98, 0.0)
	_beacon.add_child(_beacon_arrow)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.24
	cone.bottom_radius = 0.0
	cone.height = 0.46
	cone.radial_segments = 4
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffd86b")
	gold.emission_enabled = true
	gold.emission = Color("ffc94a")
	gold.emission_energy_multiplier = 1.4
	gold.roughness = 0.4
	var arrow_mi := MeshInstance3D.new()
	arrow_mi.mesh = cone
	arrow_mi.material_override = gold
	arrow_mi.rotation_degrees.y = 45.0
	_beacon_arrow.add_child(arrow_mi)
	var halo := SphereMesh.new()
	halo.radius = 0.09
	halo.height = 0.18
	var halo_mi := MeshInstance3D.new()
	halo_mi.mesh = halo
	halo_mi.material_override = gold
	halo_mi.position = Vector3(0.0, 0.38, 0.0)
	_beacon_arrow.add_child(halo_mi)


func _build_collision() -> void:
	# 室内外地坪
	_collide_box(Vector3(47.4, 0.4, 19.4), Vector3(5.5, -0.2, -3.55))
	_collide_box(Vector3(29.4, 0.4, 6.3), Vector3(5.5, -0.2, 9.0))
	# 前台柜体, 接待员与隔离柱
	_collide_box(Vector3(5.8, 1.1, 0.74), Vector3(5.115, 0.55, -4.03))
	_collide_box(Vector3(0.56, 1.8, 0.44), Vector3(RECEPTION_STAND.x, 0.9, RECEPTION_STAND.z))
	# 指示牌
	_collide_cyl(0.34, 1.8, Vector3(2.42, 0.9, 4.35))
	# 餐桌与椅子
	for idx in TABLES.size():
		var p: Vector3 = TABLES[idx]["pos"]
		_collide_cyl(1.05, 0.86, Vector3(p.x, 0.43, p.z))
		_collide_box(Vector3(0.52, 0.95, 0.52), Vector3(p.x - CHAIR_OFFSET, 0.475, p.z))
		_collide_box(Vector3(0.52, 0.95, 0.52), Vector3(p.x + CHAIR_OFFSET, 0.475, p.z))


# ---------------------------------------------------------------- 基础建模辅助

func _add_title_sprite(parent: Node3D, pos: Vector3, width_m: float) -> void:
	var tex_path := TITLE_TEXTURE_PATH
	if not ResourceLoader.exists(tex_path):
		return
	var tex: Texture2D = load(tex_path)
	if tex == null:
		return
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = width_m / float(tex.get_width())
	sp.position = pos
	sp.shaded = false
	sp.transparent = true
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.name = "TitleSprite"
	parent.add_child(sp)


func _mat(color: Color, rough: float = 0.85, metal: float = 0.02, emission: Color = Color(0.0, 0.0, 0.0), energy: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s|%.2f" % [color.to_html(true), rough, metal, emission.to_html(true), energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
		m.albedo_color = Color(color.r, color.g, color.b, color.a)
	_mats[key] = m
	return m


func _tex_mat(image: Image, uv_scale: Vector2, rough: float = 0.9) -> StandardMaterial3D:
	var tex := ImageTexture.create_from_image(image)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	m.roughness = rough
	m.metallic = 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


func _label(parent: Node3D, text: String, pos: Vector3, font_size: int, pixel: float, color: Color, rot_deg: Vector3 = Vector3.ZERO) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = _label_font
	l.font_size = font_size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 0
	l.shaded = false
	l.position = pos
	l.rotation_degrees = rot_deg
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(l)
	return l


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r_top: float, r_bottom: float, height: float, pos: Vector3, material: Material, segments: int = 16, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _ball(parent: Node3D, radius: float, pos: Vector3, material: Material, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 14
	mesh.rings = 7
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


func _collide_box(size: Vector3, pos: Vector3, rot_y_deg: float = 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	cs.rotation_degrees.y = rot_y_deg
	_static.add_child(cs)


func _collide_cyl(radius: float, height: float, pos: Vector3) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	_static.add_child(cs)


func _tile_texture(col_a: Color, col_b: Color, grout: Color) -> Image:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(grout)
	for ty in 2:
		for tx in 2:
			var col := col_a if (tx + ty) % 2 == 0 else col_b
			img.fill_rect(Rect2i(tx * 64 + 2, ty * 64 + 2, 60, 60), col)
			img.fill_rect(Rect2i(tx * 64 + 2, ty * 64 + 2, 60, 4), col.lightened(0.08))
	for i in 220:
		var px := (i * 37 + 11) % 128
		var py := (i * 53 + 7) % 128
		var c := img.get_pixel(px, py)
		img.set_pixel(px, py, c.darkened(0.05))
	return img


func _plank_texture(col_a: Color, col_b: Color, seam: Color) -> Image:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(col_a)
	for row in 4:
		var y0 := row * 32
		for col in 2:
			var x0 := ((col * 64) + (row % 2) * 32) % 128
			var c := col_a if (row + col) % 2 == 0 else col_b
			img.fill_rect(Rect2i(x0, y0, 64, 32), c)
			img.fill_rect(Rect2i(x0, y0 + 31, 64, 1), seam)
			img.fill_rect(Rect2i(x0 + 63, y0, 1, 32), seam)
			# 木纹细线
			img.fill_rect(Rect2i(x0 + 6, y0 + 9, 46, 1), c.darkened(0.08))
			img.fill_rect(Rect2i(x0 + 12, y0 + 21, 38, 1), c.darkened(0.06))
	return img


func _stripe_texture() -> Image:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	var base := Color("f3e7d2")
	var stripe := Color("ecdcc2")
	var line := Color("dcc8a8")
	img.fill(base)
	img.fill_rect(Rect2i(0, 0, 6, 48), stripe)
	img.fill_rect(Rect2i(24, 0, 2, 48), line)
	img.fill_rect(Rect2i(12, 0, 1, 48), stripe.darkened(0.04))
	return img


func _carpet_texture() -> Image:
	var img := Image.create(64, 256, false, Image.FORMAT_RGBA8)
	var base := Color("b8342f")
	var dark := Color("9c2a27")
	var gold := Color("e2b95c")
	img.fill(base)
	for b in [4, 10]:
		img.fill_rect(Rect2i(b, 8, 1, 240), gold)
		img.fill_rect(Rect2i(63 - b, 8, 1, 240), gold)
		img.fill_rect(Rect2i(8, b, 48, 1), gold)
		img.fill_rect(Rect2i(8, 255 - b, 48, 1), gold)
	for i in 10:
		var cy := 22 + i * 23
		for k in 5:
			img.fill_rect(Rect2i(32 - k, cy - (4 - k), (k * 2) + 1, 1), dark)
			img.fill_rect(Rect2i(32 - k, cy + (4 - k), (k * 2) + 1, 1), dark)
	return img