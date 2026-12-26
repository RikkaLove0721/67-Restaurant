class_name RestaurantGame
extends Node3D

## 67 餐厅第一人称互动原型 (v0.11.0) 的主控.
## 流程: 门廊进店 -> 前台登记 (大门警卫走向大门蓄力上锁, 顶部开始用餐倒计时) -> 去桌边按 E 就座 (东西两侧凳子都可坐) ->
## 服务员上菜 -> 对准菜按 E 蓄力吃掉 -> 清盘后到前台按 E 结账 -> 到安保区找大门警卫交互请他蓄力开门 -> 走出大门通关.
## v0.11.0: 食物不能再按 F 打包; 长时间不吃店长会来监督加菜并推进二阶段压击; NPC 有独立倒计时并会按狗警卫逻辑追击/反抗/逃跑.
## 交互: E 交互 (吃菜, 就座, 起身, 登记, 结账, 请开门, 用钥匙开暗门) / 隐匿偷窃 / 急迫突击 / 撞门,
## F 只拾取或交换地面道具, 左键使用手持道具 / 攻击 / 急迫飞扑, 1-3 或滚轮切换快捷栏, B 开关背包.

signal exit_requested
signal restart_requested

enum Stage { CHECKIN, FIND_TABLE, DINING, LEAVE, WON }

## 人数配置 (v0.9 扩充)
const NPC_DINER_COUNT := 8
const GUARD_COUNT := 6
const WAITER_COUNT := 4
const RESTRAIN_SECONDS := 8.0

## 玩家这一桌的上菜顺序: 摆盘位 -> 菜品 (烤鸡 3 口, 浓汤 2 口, 沙拉 2 口, 蛋糕 3 口, 合计 10 口)
const PLAYER_DISHES := [
	{"slot": 0, "kind": "roast"},
	{"slot": 2, "kind": "soup"},
	{"slot": 1, "kind": "salad"},
	{"slot": 3, "kind": "cake"},
]
const PLAYER_TABLE_CANDIDATES := [1, 3, 4, 5]  # 02 / 04 / 05 / 06 号桌, 都在餐区 A 的东侧过道旁好走
const AMBIENT_KINDS := ["soup", "drink", "cake", "roast"]
const AMBIENT_INTERVAL := 14.0

## 准心拾取与打包的食物判定半径 (射线到物体球心的距离), 交互距离上限.
const DISH_AIM_RADIUS := 0.27
const ITEM_AIM_RADIUS := 0.30
const DISH_REACH := 2.6
const ITEM_REACH := 2.9
## 打包食物与店长警戒: 前台检测到携带未吃完食物时先跳一截, 之后在店内持续上涨, 身处安保大厅时上涨更快.
const PACKED_ALERT_JUMP := 25.0
const PACKED_ALERT_RATE := 1.2
const PACKED_ALERT_RATE_HALL := 4.0
const MANAGER_ALERT_MAX := 100.0
## 安保大厅范围: v0.7 新版地图里是正对大门与前台之间的殿堂区域 (由 RestaurantRoom.in_security_hall 判定).

var room: RestaurantRoom
var player: FirstPersonPlayer
var inventory: Inventory

var _player_look: Dictionary = {}
var _seed_value := 0
var _rng := RandomNumberGenerator.new()
var _assigned_idx := -1
var _npc_tables: Array = []
var _diners: Array = []
var _waiter_a: WaiterActor
var _waiter_b: WaiterActor
var _waiter_c: WaiterActor
var _waiter_d: WaiterActor
var _waiters: Array = []
var _ambient_waiters: Array = []
var _dishes: Array = []
var _items_root: Node3D
var _item_entities: Array = []
var _served_slots: Dictionary = {}
var _stage := Stage.CHECKIN
var _seated := false
var _eaten_count := 0
var _packed_count := 0
var _bites_eaten := 0
var _leave_delay := 0.0
var _seat_side := "west"
var _gate_guard: GuardActor = null
var _open_requested := false
var _gate_down_notified := false
var _auto_stand_pending := false
var _checkout_done := false
var _packed_detected := false
var _manager_alert := 0.0
var _extra_required := 0
var _no_eat_t := 0.0
var _no_eat_warned := false
# v0.11.0: 用餐倒计时与 NPC 连锁冲突
var _meal_limit := 0.0
var _meal_left := 0.0
var _meal_started := false
var _meal_timeout := false
var _chaos_toast_cd := 0.0
var _dog_boss: BossGuardActor = null
var _manager_boss: ManagerActor = null
var _dog_escape_t := 0.0
var _hotbar_select := 0
var _backpack_open := false
var _won := false
var _paused := false
var _current_target: Dictionary = {}
var _aimed_entity: Object = null
var _ambient_timer := 3.5
var _ambient_served := 0
var _ambient_queue: Array = []
## v0.14.0: 狗警卫按超时先后排队的追击队列; 店长二阶段锁定目标与警卫视野发现记录.
var _dog_overdue_queue: Array = []
var _manager_lock_npc: NpcActor = null
var _manager_lock_player := false
var _restricted_seen: Dictionary = {}
var _manager_extra_count: Dictionary = {}
var _debug_hold_boss := false

# v0.6 玩家状态, 潜行偷窃与战斗
var _hp := ActorTuning.PLAYER_MAX_HP
var _hunger := ActorTuning.HUNGER_START
var _stamina := ActorTuning.STAMINA_MAX
var _stamina_delay := 0.0
var _crouching := false
var _urgent := false
var _sprinting := false
var _stun_timer := 0.0
var _restrained_timer := 0.0
var _attack_cd := 0.0
var _shout_cd := 0.0
var _steal_target: NpcActor = null
var _steal_t := 0.0
# v0.9: 进食蓄力, 扑倒硬控, 区域警戒
var _eat_active := false
var _eat_kind := ""
var _eat_dish: DishMesh = null
var _eat_hotbar := 0
var _eat_t := 0.0
var _eat_duration := 1.0
var _eat_start_pos := Vector3.ZERO
var _pinned_timer := 0.0
var _loiter_t := 0.0
var _loiter_warned := false
var _hall_alarm := false
var _restricted_cd := 0.0
var _restricted_inside := false
var _debug_zone_rules := true
var _steal_start_pos := Vector3.ZERO
var _steal_start_target_pos := Vector3.ZERO
var _steal_start_yaw := 0.0
var _steal_watch_t := 0.0
var _leap_targets: Array = []
var _lost := false
var _guards: Array = []
var _actors: Array = []
var _debug_force_crouch := false
var _debug_force_urgent := false

# v0.8 门锁, 撞门, 餐盘投掷与受击反馈
var _ever_inside := false
var _plate_projectiles: Array = []
var _ram_cd := 0.0
var _hurt_flash := 0.0
var _hurt_rect: ColorRect

const STAT_BAR_WIDTH := 150.0

# HUD
var _hud: CanvasLayer
var _obj_panel: PanelContainer
var _obj_label: Label
var _hint_label: Label
var _prompt_wrap: CenterContainer
var _prompt_label: Label
var _dialog_wrap: CenterContainer
var _dialog_label: Label
var _dialog_time := 0.0
var _dialog_total := 1.0
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_time := 0.0
var _toast_total := 1.0
var _crosshair: Control
var _pause_overlay: Control
var _win_overlay: Control
var _win_stats: Label
var _hotbar_wrap: CenterContainer
var _hotbar_panels: Array = []
var _hotbar_names: Array = []
var _hotbar_uses: Array = []
var _alert_label: Label
var _timer_panel: PanelContainer
var _timer_label: Label
var _boss_panel: PanelContainer
var _boss_rows: Dictionary = {}
var _backpack_ui: BackpackUI
var _charge_ring: ChargeRing
var _status_panel: PanelContainer
var _status_label: Label
var _stat_hp_fill: ColorRect
var _stat_hunger_fill: ColorRect
var _stat_stamina_fill: ColorRect
var _end_badge: Label
var _end_title: Label


func start(p_look: Dictionary, seed_value: int = -1) -> void:
	_player_look = Clothing.resolve_look(p_look)
	if seed_value < 0:
		_rng.randomize()
		_seed_value = int(_rng.seed)
		_rng.seed = _seed_value
	else:
		_seed_value = seed_value
		_rng.seed = seed_value
	inventory = Inventory.new()
	_build_room()
	_pick_tables()
	_build_player()
	_build_npcs()
	_build_hud()
	_refresh_hotbar()
	room.set_sign("前台登记", "请先到前台")
	_stage = Stage.CHECKIN
	_update_objective()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- 搭建

func _build_room() -> void:
	room = RestaurantRoom.new()
	room.name = "Room"
	add_child(room)
	_items_root = Node3D.new()
	_items_root.name = "Items"
	add_child(_items_root)


func _pick_tables() -> void:
	var cands: Array = PLAYER_TABLE_CANDIDATES.duplicate()
	_assigned_idx = int(cands[_rng.randi_range(0, cands.size() - 1)])
	var others: Array = []
	for i in room.table_count():
		if i != _assigned_idx:
			others.append(i)
	for i in range(others.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = others[i]
		others[i] = others[j]
		others[j] = tmp
	_npc_tables = others.slice(0, mini(NPC_DINER_COUNT, others.size()))


func _build_player() -> void:
	player = FirstPersonPlayer.new()
	player.name = "Player"
	add_child(player)
	player.teleport(RestaurantRoom.SPAWN_POS, 0.0, 8.0)


func _build_npcs() -> void:
	# 4 个随机外观食客, 各坐一桌, 面前先摆一道菜; 每人随机带 1-2 件初始道具 (后续偷窃 / 仇恨玩法用)
	var looks := DinerLooks.random_diners(_seed_value + 101, _npc_tables.size())
	var initial_kinds := ["roast", "soup", "salad", "cake"]
	for i in _npc_tables.size():
		var ti := int(_npc_tables[i])
		var side := "west" if _rng.randf() < 0.5 else "east"
		var actor := DinerActor.new()
		actor.name = "Diner_%d" % i
		add_child(actor)
		actor.global_position = room.chair_pos(ti, side)
		actor.rotation.y = room.chair_yaw(side)
		actor.setup(looks[i])
		var items := Items.random_diner_items(_rng, _rng.randi_range(1, 2))
		actor.give_items(items)
		_register_actor(actor)
		_diners.append({"actor": actor, "table": ti, "side": side, "look": looks[i], "items": items})
		var slot := 0 if side == "west" else 5
		var meal := _spawn_static_dish(ti, slot, str(initial_kinds[i % initial_kinds.size()]))
		actor.assign_meal(meal)

	# 前台接待员: 站在前台后面, 面向大门
	var host := CharacterModel.new()
	host.name = "Host"
	add_child(host)
	host.global_position = RestaurantRoom.RECEPTION_STAND
	host.rotation.y = 0.0
	host.set_look(DinerLooks.HOST_LOOK)

	# 四位服务员: A 专门给玩家这桌上菜, B/C/D 在食客桌之间跑堂补菜 (B/C 负责餐区 B, D 负责餐区 A)
	_waiter_a = _make_waiter("WaiterA", RestaurantRoom.PICKUP, true)
	_waiter_b = _make_waiter("WaiterB", RestaurantRoom.PICKUP_B, false)
	_waiter_b.dish_glow = false
	_waiter_c = _make_waiter("WaiterC", RestaurantRoom.PICKUP_B, false)
	_waiter_c.dish_glow = false
	_waiter_d = _make_waiter("WaiterD", RestaurantRoom.PICKUP_A, false)
	_waiter_d.dish_glow = false
	_ambient_waiters = [_waiter_b, _waiter_c, _waiter_d]
	_build_guards()
	_build_bosses()


func _build_bosses() -> void:
	# v0.10.0 首领: 狗警卫值守警卫后勤处, 店长艾慕杰值守领导办公室
	_dog_boss = BossGuardActor.new()
	_dog_boss.name = "BossGuardDog"
	add_child(_dog_boss)
	_dog_boss.setup(_rng)
	_register_actor(_dog_boss)
	_dog_boss.form_changed.connect(_on_dog_boss_form_changed)
	_manager_boss = ManagerActor.new()
	_manager_boss.name = "BossManager"
	add_child(_manager_boss)
	_manager_boss.setup()
	_register_actor(_manager_boss)
	_manager_boss.force_feed.connect(_on_manager_force_feed)
	_manager_boss.feed_random_requested.connect(_on_manager_feed_random)
	_manager_boss.slam_attack.connect(_on_manager_slam)


func _make_waiter(node_name: String, start_pos: Vector3, with_glow: bool) -> WaiterActor:
	var w := WaiterActor.new()
	w.name = node_name
	add_child(w)
	w.dish_glow = with_glow
	w.setup(room, start_pos)
	w.inventory = Inventory.new()
	w.inventory.add_instance(Items.random_diner_items(_rng, 1)[0])
	w.placed.connect(_on_waiter_placed)
	_register_actor(w)
	_waiters.append(w)
	return w


func _build_guards() -> void:
	# 大门警卫: 站在大门内侧偏东的安保区, 面向门外值守, 固定电棍 + 大门钥匙, 300 血
	var gate := GuardActor.new()
	gate.name = "GateGuard"
	add_child(gate)
	gate.global_position = Vector3(8.6, 0.0, 4.8)
	gate.rotation.y = 0.0
	gate.setup(ActorTuning.GUARD_GATE_ROLE, [Vector3(8.6, 0.0, 4.8)], _rng)
	_register_actor(gate)
	_gate_guard = gate
	# 巡逻警卫 A: 在殿堂与前台服务区之间沿过道绕圈 (穿过殿堂到前台的宽拱门)
	var g1 := GuardActor.new()
	g1.name = "GuardA"
	add_child(g1)
	var w1 := [Vector3(9.2, 0.0, 4.1), Vector3(9.2, 0.0, -2.15), Vector3(5.2, 0.0, -2.15), Vector3(5.2, 0.0, 4.1)]
	g1.global_position = w1[0]
	g1.setup(ActorTuning.GUARD_ROLE, w1, _rng)
	_register_actor(g1)
	# 巡逻警卫 B: 沿餐区 A 的东侧上菜过道与两列餐桌之间的中巷绕圈
	var g2 := GuardActor.new()
	g2.name = "GuardB"
	add_child(g2)
	var w2 := [Vector3(-4.05, 0.0, -2.85), Vector3(-4.05, 0.0, -12.2), Vector3(-9.1, 0.0, -12.2), Vector3(-9.1, 0.0, -2.45), Vector3(-4.05, 0.0, -2.45)]
	g2.global_position = w2[0]
	g2.setup(ActorTuning.GUARD_ROLE, w2, _rng)
	_register_actor(g2)
	# 巡逻警卫 C: 沿餐区 B 东侧过道与北侧通道绕圈
	var g3 := GuardActor.new()
	g3.name = "GuardC"
	add_child(g3)
	var w3 := [Vector3(14.55, 0.0, -2.5), Vector3(14.55, 0.0, -12.2), Vector3(24.6, 0.0, -12.2), Vector3(24.6, 0.0, -2.5)]
	g3.global_position = w3[0]
	g3.setup(ActorTuning.GUARD_ROLE, w3, _rng)
	_register_actor(g3)
	# 巡逻警卫 D: 在前台服务区与安保区之间沿前台前过道绕圈
	var g4 := GuardActor.new()
	g4.name = "GuardD"
	add_child(g4)
	var w4 := [Vector3(-1.85, 0.0, -2.0), Vector3(10.15, 0.0, -2.0), Vector3(10.15, 0.0, -3.35), Vector3(-1.85, 0.0, -3.35)]
	g4.global_position = w4[0]
	g4.setup(ActorTuning.GUARD_ROLE, w4, _rng)
	_register_actor(g4)
	# 巡逻警卫 E: 沿殿堂西侧与前台入口绕圈
	var g5 := GuardActor.new()
	g5.name = "GuardE"
	add_child(g5)
	var w5 := [Vector3(3.4, 0.0, 4.0), Vector3(3.4, 0.0, 0.7), Vector3(10.6, 0.0, 0.7), Vector3(10.6, 0.0, 4.0)]
	g5.global_position = w5[0]
	g5.setup(ActorTuning.GUARD_ROLE, w5, _rng)
	_register_actor(g5)


func _register_actor(actor: NpcActor) -> void:
	if not _actors.has(actor):
		_actors.append(actor)
	actor.player_ref = player
	actor.game_ref = self
	actor.strike_player.connect(_on_npc_strike_player)
	actor.knocked_items.connect(_on_npc_knocked_items)
	actor.pounce_player.connect(_on_npc_pounce_player)
	if actor is WaiterActor:
		(actor as WaiterActor).throw_plate.connect(_on_waiter_throw_plate)
	if actor is GuardActor:
		_guards.append(actor)
		(actor as GuardActor).door_duty_done.connect(_on_door_duty_done)


func _staff() -> Array:
	var list: Array = []
	for w in _waiters:
		if w != null and is_instance_valid(w):
			list.append(w)
	for g in _guards:
		if is_instance_valid(g):
			list.append(g)
	return list


func _diner_actors() -> Array:
	var list: Array = []
	for d in _diners:
		var a = d.get("actor", null)
		if a != null and is_instance_valid(a):
			list.append(a)
	return list


func _spawn_static_dish(table_idx: int, slot: int, kind: String) -> DishMesh:
	var dish := DishMesh.make(kind, false)
	room.dishes_root.add_child(dish)
	dish.global_position = room.slot_position(table_idx, slot)
	return dish


# ---------------------------------------------------------------- 流程

func _do_checkin() -> void:
	if _stage != Stage.CHECKIN:
		return
	if not room.is_inside(player.global_position):
		return
	_stage = Stage.FIND_TABLE
	_ever_inside = true
	_loiter_t = 0.0
	_loiter_warned = false
	var num := room.table_number(_assigned_idx)
	room.set_sign(num + " 号桌", "请前往就座")
	room.assign_table(_assigned_idx)
	if _gate_guard != null and is_instance_valid(_gate_guard) and not _gate_guard.dead:
		_gate_guard.order_door_duty("lock")
		_show_dialog("接待员：欢迎光临 67 餐厅！您的桌位是 %s 号桌，跟着金色箭头走就到～ 大门警卫这就去把门锁上，吃完结账后找他为您开门。" % num, 6.0)
		_toast("大门警卫正走向大门上锁…", 2.0)
	else:
		room.set_door_locked(true)
		_show_dialog("接待员：欢迎光临 67 餐厅！您的桌位是 %s 号桌，跟着金色箭头走就到～" % num, 5.0)
	_waiter_a.wait_for_seat = true
	for entry in PLAYER_DISHES:
		_waiter_a.deliver(_assigned_idx, int(entry["slot"]), str(entry["kind"]))
	# v0.11.0: 登记即游戏开始, 玩家与全部普通 NPC 同时开始随机用餐倒计时
	_start_meal_timers()
	_update_objective()


func _start_meal_timers() -> void:
	_meal_limit = _rng.randf_range(ActorTuning.MEAL_LIMIT_MIN, ActorTuning.MEAL_LIMIT_MAX)
	_meal_left = _meal_limit
	_meal_started = true
	_meal_timeout = false
	for a in _actors:
		if not is_instance_valid(a):
			continue
		if _is_boss_actor(a):
			continue
		var npc: NpcActor = a
		npc.meal_limit = _rng.randf_range(ActorTuning.MEAL_LIMIT_MIN, ActorTuning.MEAL_LIMIT_MAX)
		npc.meal_left = npc.meal_limit
		npc.overdue = false
		npc.conflict_active = false
		npc.conflict_target = null
		npc.conflict_fleeing = false
		if npc is DinerActor:
			## v0.12.0: 每位食客按随机初始饱食开始吃自己面前的菜, 很快吃不下并留下剩菜.
			var d: DinerActor = npc
			d.staff_alert = 0.0
			d.staff_alert_idle = 0.0
			d.staff_alert_tier = 0
			d.confront_cd = 0.0
			d.begin_meal(
				_rng.randf_range(ActorTuning.DINER_HUNGER_START_MIN, ActorTuning.DINER_HUNGER_START_MAX),
				_rng.randf_range(ActorTuning.DINER_FIRST_BITE_DELAY, ActorTuning.DINER_FIRST_BITE_DELAY + 2.4)
			)
	# v0.13.0: 其他食客桌也大量补菜, 桌序, 菜品与摆盘位全部随机.
	_ambient_queue.clear()
	var all_kinds := ["soup", "drink", "cake", "roast", "salad", "steak"]
	for i in _npc_tables.size():
		var ti := int(_npc_tables[i])
		var side := "west"
		for entry in _diners:
			if int(entry.get("table", -1)) == ti:
				side = str(entry.get("side", "west"))
				break
		var init_slot := 0 if side == "west" else 5
		var free_slots: Array = []
		for s in 6:
			if s != init_slot:
				free_slots.append(s)
		for r in range(int(ActorTuning.AMBIENT_EXTRA_PER_TABLE) + 1):
			for j in range(free_slots.size() - 1, 0, -1):
				var sj := _rng.randi_range(0, j)
				var tmp = free_slots[j]
				free_slots[j] = free_slots[sj]
				free_slots[sj] = tmp
			_ambient_queue.append({
				"table": ti,
				"slot": int(free_slots[r % free_slots.size()]),
				"kind": str(all_kinds[_rng.randi_range(0, all_kinds.size() - 1)]),
				"side": side,
			})
	for j in range(_ambient_queue.size() - 1, 0, -1):
		var k := _rng.randi_range(0, j)
		var tmp2 = _ambient_queue[j]
		_ambient_queue[j] = _ambient_queue[k]
		_ambient_queue[k] = tmp2
	_ambient_served = 0
	_ambient_timer = 3.0
	_dog_overdue_queue.clear()
	_restricted_seen.clear()
	_manager_extra_count.clear()
	_manager_lock_npc = null
	_manager_lock_player = false
	if _dog_boss != null and is_instance_valid(_dog_boss):
		_dog_boss.clear_attack_target()
		_dog_boss.set_engaged(false)
		_dog_boss.alert = 0.0
		_dog_boss.alert_tier = 0
	if _manager_boss != null and is_instance_valid(_manager_boss) and not _manager_boss.dead:
		_manager_boss.clear_phase2_target()
		_manager_boss.engage_phase(1)
		_manager_alert = maxf(_manager_alert, ActorTuning.MANAGER_PHASE1_ALERT)
	if _timer_panel != null:
		_timer_panel.visible = true
	_update_timer_label()


func _is_boss_actor(a) -> bool:
	return a is BossGuardActor or a is ManagerActor


func _on_door_duty_done(action: String) -> void:
	## 大门警卫完成蓄力: 真正上锁或解锁大门.
	if action == "lock":
		room.set_door_locked(true)
		_toast("大门已上锁！结账后找大门警卫开门", 2.0)
	elif action == "unlock":
		room.set_door_locked(false)
		if _gate_guard != null and is_instance_valid(_gate_guard) and not _gate_guard.dead:
			_gate_guard.say("大门已经为您打开了，请慢走，欢迎下次光临。", 3.0)
		_toast("大门已解锁，可以离店了！", 2.4)
		room.set_sign("大门已打开", "请从大门离店")
		_open_requested = false
	_update_objective()


func _required_dish_count() -> int:
	return PLAYER_DISHES.size() + _extra_required


func _all_served() -> bool:
	return _served_slots.size() >= _required_dish_count()


func _table_cleared() -> bool:
	return _all_served() and _eaten_count >= _required_dish_count()


func _do_sit(side: String = "west") -> void:
	if _seated or _is_over():
		return
	if _stage != Stage.FIND_TABLE and _stage != Stage.DINING:
		return
	_cancel_eat("")
	_seated = true
	_seat_side = side if side == "east" else "west"
	_auto_stand_pending = false
	_leave_delay = 0.0
	if _stage == Stage.FIND_TABLE:
		_stage = Stage.DINING
	var seat := room.chair_pos(_assigned_idx, _seat_side)
	var tp := room.table_pos(_assigned_idx)
	player.sit_at(seat, (tp - seat).normalized(), deg_to_rad(-11.0))
	_waiter_a.release_hold()
	_update_objective()


func _on_waiter_placed(table_idx: int, slot: int, kind: String, dish: DishMesh) -> void:
	if table_idx != _assigned_idx:
		## v0.13.0: 跑堂补上的其他食客菜也进入该食客的待吃队列.
		var td := _diner_at_table(table_idx)
		if td != null and is_instance_valid(td):
			td.add_extra_meal(dish)
		return
	dish.set_meta("slot", slot)
	_served_slots[slot] = true
	_dishes.append(dish)
	if _seated:
		_toast("上菜啦：%s" % dish.display_name, 1.8)
	if _all_served():
		room.set_sign("菜已上齐", "吃完后到前台结账")
	_update_objective()


func _relieve_manager_alert() -> void:
	## 保留每口降低店长警戒的反馈; 店长阶段警戒不会低于当前阶段基线.
	var floor_v := 0.0
	if _manager_boss != null and is_instance_valid(_manager_boss) and not _manager_boss.dead:
		if _manager_boss.phase >= 2:
			floor_v = ActorTuning.MANAGER_PHASE2_ALERT
		elif _manager_boss.phase >= 1:
			floor_v = ActorTuning.MANAGER_PHASE1_ALERT
	_manager_alert = maxf(floor_v, _manager_alert - ActorTuning.MANAGER_EAT_ALERT_RELIEF)


# ---------------------------------------------------------------- 进食 (v0.9 蓄力行为)

static func hunger_overflow_damage(current_hunger: float, gain: float) -> float:
	## v0.10.0: 饱食溢出转伤害. 超出满饱食的部分按 HUNGER_OVERFLOW_DAMAGE_PER_POINT 扣生命.
	var space := maxf(0.0, ActorTuning.HUNGER_MAX - current_hunger)
	var overflow := maxf(0.0, gain - space)
	return overflow * ActorTuning.HUNGER_OVERFLOW_DAMAGE_PER_POINT


func _apply_hunger_gain() -> float:
	## 每口增加 BITE_HUNGER, 超过满饱食的部分按 1:1 扣生命; 返回实际造成的伤害.
	var gain := ActorTuning.BITE_HUNGER
	var dmg := hunger_overflow_damage(_hunger, gain)
	_hunger = minf(ActorTuning.HUNGER_MAX, _hunger + gain)
	if dmg > 0.0:
		_hp = maxf(0.0, _hp - dmg)
		_hurt_flash = maxf(_hurt_flash, 0.75)
		player.add_shake(0.75)
		if _hp <= 0.0:
			_lose("吃得太撑，身体再也撑不住了……")
	return dmg


func _begin_eat_dish(dish: DishMesh) -> void:
	if not _seated or dish == null or not is_instance_valid(dish) or dish.bites <= 0:
		return
	if _eat_active or _stun_timer > 0.0 or _restrained_timer > 0.0 or _pinned_timer > 0.0:
		return
	_eat_active = true
	_eat_kind = "dish"
	_eat_dish = dish
	_eat_t = 0.0
	_eat_duration = ActorTuning.EAT_TIME_TABLE
	_eat_start_pos = player.global_position
	_set_aimed_entity(null)


func _begin_eat_packed() -> void:
	var held = inventory.get_slot(_hotbar_select)
	if held == null or not Items.is_food(held):
		return
	if _eat_active or _stun_timer > 0.0 or _restrained_timer > 0.0 or _pinned_timer > 0.0:
		return
	_eat_active = true
	_eat_kind = "packed"
	_eat_dish = null
	_eat_hotbar = _hotbar_select
	_eat_t = 0.0
	_eat_duration = ActorTuning.EAT_TIME_PACKED
	_eat_start_pos = player.global_position


func _cancel_eat(reason: String = "") -> void:
	if not _eat_active:
		return
	_eat_active = false
	_eat_kind = ""
	_eat_dish = null
	_eat_t = 0.0
	if reason != "":
		_toast(reason, 1.5)


func _update_eat(delta: float) -> void:
	if not _eat_active:
		return
	if _stun_timer > 0.0 or _restrained_timer > 0.0 or _pinned_timer > 0.0:
		_cancel_eat("受到干扰，进食被打断")
		return
	if _eat_kind == "dish":
		if _eat_dish == null or not is_instance_valid(_eat_dish) or _eat_dish.bites <= 0:
			_cancel_eat("")
			return
	if player.global_position.distance_to(_eat_start_pos) > ActorTuning.EAT_MOVE_TOLERANCE:
		_cancel_eat("移动打断了进食")
		return
	_eat_t += delta
	if _eat_t < _eat_duration:
		return
	var kind := _eat_kind
	var dish := _eat_dish
	var slot := _eat_hotbar
	_eat_active = false
	_eat_kind = ""
	_eat_dish = null
	_eat_t = 0.0
	if kind == "dish":
		if dish != null and is_instance_valid(dish):
			_apply_bite(dish)
	elif kind == "packed":
		_finish_eat_packed(slot)


func _apply_bite(dish: DishMesh) -> void:
	## 完成一口: 口数减少, 饱食大幅增加 (溢出转伤害), 同时瞬间压低一部分店长警戒.
	if dish == null or not is_instance_valid(dish) or dish.bites <= 0:
		return
	var remaining := dish.eat_bite()
	_bites_eaten += 1
	_no_eat_t = 0.0
	_no_eat_warned = false
	var overflow_dmg := _apply_hunger_gain()
	_relieve_manager_alert()
	var over_txt := "，吃撑溢出 -%d 生命" % int(round(overflow_dmg)) if overflow_dmg > 0.0 else ""
	if _is_over():
		return
	if remaining > 0:
		_toast("吃下一口 %s（剩 %d 口），饱食 +%d%s" % [dish.display_name, remaining, int(ActorTuning.BITE_HUNGER), over_txt], 1.7)
	else:
		_eaten_count += 1
		_toast("吃完了 %s%s！" % [dish.display_name, over_txt], 1.7)
		_update_objective()
		if _table_cleared():
			_finish_dining()


func _finish_eat_packed(slot: int) -> void:
	var inst = inventory.get_slot(slot)
	if inst == null or not Items.is_food(inst):
		return
	inst["uses"] = int(inst.get("uses", 1)) - 1
	_bites_eaten += 1
	_no_eat_t = 0.0
	_no_eat_warned = false
	var overflow_dmg := _apply_hunger_gain()
	_relieve_manager_alert()
	if _is_over():
		return
	var over_txt := "，吃撑溢出 -%d 生命" % int(round(overflow_dmg)) if overflow_dmg > 0.0 else ""
	if int(inst["uses"]) <= 0:
		inventory.set_slot(slot, null)
		_toast("吃完了 %s%s" % [Items.display_name(inst), over_txt], 1.6)
	else:
		inventory.set_slot(slot, inst)
		_toast("吃了一口 %s（剩 %d 口），饱食 +%d%s" % [Items.display_name(inst), int(inst["uses"]), int(ActorTuning.BITE_HUNGER), over_txt], 1.6)
	_after_inventory_change()
	_update_objective()


func _finish_dining() -> void:
	if _stage != Stage.DINING or _checkout_done or _auto_stand_pending:
		return
	_auto_stand_pending = true
	_leave_delay = 0.9
	if _eaten_count >= _required_dish_count():
		room.set_sign("全部吃光", "请到前台确认结账")
		_toast("太棒了，%s 号桌全部清盘！请到前台确认结账" % room.table_number(_assigned_idx), 2.2)
	else:
		room.set_sign("桌上已清空", "请到前台确认结账")
		_toast("清空 %d 道菜，请到前台确认结账" % _eaten_count, 2.2)
	_update_objective()


func _stand_from_seat() -> void:
	if not _seated:
		return
	_cancel_eat("")
	_seated = false
	_auto_stand_pending = false
	_leave_delay = 0.0
	player.stand_at(room.stand_point(_assigned_idx, _seat_side), Vector3(0.0, 0.0, 1.0))
	room.reset_beacon()
	if _stage == Stage.DINING and _table_cleared() and not _checkout_done:
		room.set_sign("请前往前台", "确认结账")
	_update_objective()


func _do_checkout() -> void:
	if _stage != Stage.DINING or _checkout_done or _seated:
		return
	if not _all_served():
		_toast("菜还没上齐，还不能结账", 1.6)
		return
	if not _table_cleared():
		_toast("还没吃完！必须把桌上的菜全部吃光才能结账", 1.9)
		return
	_checkout_done = true
	_stage = Stage.LEAVE
	_open_requested = false
	_gate_down_notified = false
	var packed := inventory.count_packed_food()
	if packed > 0:
		_packed_detected = true
		_manager_alert = minf(MANAGER_ALERT_MAX, _manager_alert + PACKED_ALERT_JUMP)
		_show_dialog("接待员：检测到您包里有 %d 份没吃完的食物……已放行，请到安保区找大门警卫，他会为您打开大门，不过店长已经注意到您了。" % packed, 5.5)
		_toast("前台放行，请到安保区找大门警卫开门；店长警戒上升！", 2.4)
		room.set_sign("前台检测放行", "找大门警卫开门")
	else:
		_show_dialog("接待员：感谢惠顾 67 餐厅！请到安保区找大门警卫，他会为您打开大门，欢迎下次光临。", 5.0)
		_toast("结账完成，去找大门警卫为你开门", 2.2)
		room.set_sign("结账完成", "找大门警卫开门")
	_auto_stand_pending = false
	_update_objective()


func _in_security_hall() -> bool:
	if player == null:
		return false
	return room.in_security_hall(player.global_position)


func _win() -> void:
	if _won or _lost:
		return
	if _backpack_open:
		_set_backpack_open(false)
	_cancel_steal("")
	_cancel_eat("")
	_pinned_timer = 0.0
	_won = true
	_stage = Stage.WON
	_seated = false
	_auto_stand_pending = false
	_set_aimed_entity(null)
	player.control_enabled = false
	player.leaping = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_prompt_wrap.visible = false
	_crosshair.visible = false
	_dialog_wrap.visible = false
	_obj_panel.visible = false
	_hint_label.visible = false
	if _hotbar_wrap != null:
		_hotbar_wrap.visible = false
	if _alert_label != null:
		_alert_label.visible = false
	if _timer_panel != null:
		_timer_panel.visible = false
	if _boss_panel != null:
		_boss_panel.visible = false
	if _status_panel != null:
		_status_panel.visible = false
	if _charge_ring != null:
		_charge_ring.visible = false
	_toast_time = 0.0
	_toast_panel.modulate.a = 0.0
	room.reset_beacon()
	# 走出大门后大门警卫重新上锁; 已经撞破的门保持破门状态
	if not room.door_broken:
		room.set_door_locked(true)
	_end_badge.text = "6 7 餐 厅  ·  用 餐 结 算"
	_end_title.text = "游 戏 胜 利"
	_end_title.add_theme_color_override("font_color", Color("ffffff"))
	if not _checkout_done:
		# v0.8: 没结账也算胜利, 只要逃出大门
		if room.door_broken:
			_end_badge.text = "6 7 餐 厅  ·  强 行 逃 离"
			_end_title.text = "破 门 而 出"
			_win_stats.text = "你撞破了 67 餐厅的上锁大门逃了出来！这顿霸王餐的账，服务员、警卫和店长可都记下了……"
		else:
			_end_badge.text = "6 7 餐 厅  ·  成 功 逃 离"
			_end_title.text = "逃 出 餐 厅"
			_win_stats.text = "你没结账就溜出了 67 餐厅，身后传来服务员和警卫的喊声……"
	elif _packed_detected:
		_win_stats.text = "你在 %s 号桌吃光了 %d 道菜、打包了 %d 道食物，带着店长 %.0f%% 的警戒惊险离店！" % [
			room.table_number(_assigned_idx), _eaten_count, _packed_count, _manager_alert,
		]
	else:
		_win_stats.text = "你在 %s 号桌吃光了 %d 道菜，一共 %d 口，顺利离店！" % [room.table_number(_assigned_idx), _eaten_count, _bites_eaten]
	_win_overlay.visible = true


func _lose(reason: String) -> void:
	if _won or _lost:
		return
	if _backpack_open:
		_set_backpack_open(false)
	_cancel_steal("")
	_cancel_eat("")
	_lost = true
	_seated = false
	_auto_stand_pending = false
	_restrained_timer = 0.0
	_stun_timer = 0.0
	_pinned_timer = 0.0
	_set_aimed_entity(null)
	player.control_enabled = false
	player.input_locked = false
	player.leaping = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_prompt_wrap.visible = false
	_crosshair.visible = false
	_dialog_wrap.visible = false
	_obj_panel.visible = false
	_hint_label.visible = false
	if _hotbar_wrap != null:
		_hotbar_wrap.visible = false
	if _alert_label != null:
		_alert_label.visible = false
	if _timer_panel != null:
		_timer_panel.visible = false
	if _boss_panel != null:
		_boss_panel.visible = false
	if _status_panel != null:
		_status_panel.visible = false
	if _charge_ring != null:
		_charge_ring.visible = false
	_toast_time = 0.0
	_toast_panel.modulate.a = 0.0
	room.reset_beacon()
	_end_badge.text = "6 7 餐 厅  ·  被 驱 逐 出 店"
	_end_title.text = "游 戏 失 败"
	_end_title.add_theme_color_override("font_color", Color("ff8a7a"))
	_win_stats.text = reason
	_win_overlay.visible = true


func _is_over() -> bool:
	return _won or _lost


func _set_paused(p: bool) -> void:
	if _is_over():
		return
	if p and _backpack_open:
		_set_backpack_open(false)
	_cancel_steal("")
	_cancel_eat("")
	_paused = p
	player.control_enabled = not p
	_pause_overlay.visible = p
	_crosshair.visible = not p
	if p:
		_prompt_wrap.visible = false
		_set_aimed_entity(null)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------------------------------------------------------------- 交互检测

func _ray_sphere_area(cam_pos: Vector3, fwd: Vector3, center: Vector3, radius: float, max_dist: float) -> float:
	## 准心射线到球心的投影距离, 命中返回沿射线距离, 未命中返回 -1; 保证只有真正对准物体才算交互目标.
	var to := center - cam_pos
	var along := to.dot(fwd)
	if along < 0.0 or along > max_dist:
		return -1.0
	var perp_sq := to.length_squared() - along * along
	if perp_sq > radius * radius:
		return -1.0
	return along


func find_interactable() -> Dictionary:
	if player == null or _eat_active:
		return {}
	var aim := player.get_aim()
	var cam_pos: Vector3 = aim["pos"]
	var fwd: Vector3 = aim["forward"]
	# 结账后请大门警卫开门 (需大门仍上锁且警卫清醒在岗)
	if _stage == Stage.LEAVE and _checkout_done and not _seated and room.door_locked and not room.door_broken and not _open_requested:
		if _gate_guard != null and is_instance_valid(_gate_guard) and not _gate_guard.dead and _gate_guard.stun_timer <= 0.0 and not _gate_guard.is_on_door_duty():
			var gp := _gate_guard.global_position + Vector3(0.0, 0.9, 0.0)
			var to_g := gp - cam_pos
			var gd := to_g.length()
			if gd <= 3.6 and gd > 0.05 and fwd.dot(to_g / gd) > 0.45:
				return {"kind": "ask_open", "point": gp, "prompt": "[ E ]   请大门警卫开门", "entity": _gate_guard}
	# 隐匿: 对准 NPC 显示偷窃; 急迫: 对准 NPC 显示突击
	if _crouching and not _seated:
		var npc := _aimed_npc(cam_pos, fwd, ActorTuning.STEAL_REACH)
		if npc != null:
			var label := npc.display_label
			var prompt := "[ E ]   偷窃 %s" % label
			if npc.inventory == null or npc.inventory.item_count() == 0:
				prompt = "[ E ]   偷窃 %s（对方身上没有可偷取的道具）" % label
			elif not _steal_allowed(npc):
				prompt = "[ E ]   偷窃 %s（在对方正面，会被发现）" % label
			return {"kind": "steal", "prompt": prompt, "npc": npc}
	if _urgent and not _seated:
		var npc2 := _aimed_npc(cam_pos, fwd, ActorTuning.ASSAULT_RANGE)
		if npc2 != null and not npc2.dead:
			return {"kind": "assault", "prompt": "[ E ]   突击 %s" % npc2.display_label, "npc": npc2}
	# 精确目标: 地面道具与桌上菜品, 必须准心射线命中物体球体
	var best_precise := {}
	var best_along := 999.0
	for e in _item_entities:
		if not is_instance_valid(e):
			continue
		var ent: ItemEntity = e
		var center: Vector3 = ent.global_position + Vector3(0.0, 0.10, 0.0)
		var along := _ray_sphere_area(cam_pos, fwd, center, ent.pick_radius, ITEM_REACH)
		if along < 0.0 or along >= best_along:
			continue
		best_along = along
		var cur = inventory.get_slot(_hotbar_select)
		var prompt := "[ F ]   拾取 %s" % Items.display_name(ent.data)
		if cur != null:
			prompt = "[ F ]   交换为 %s（当前 %s 丢到脚下）" % [Items.display_name(ent.data), Items.short_name(cur)]
		best_precise = {"kind": "pickup", "prompt": prompt, "entity": ent}
	## v0.13.0: 吃完的空餐盘可以按 F 拾取; 被服务员看见会增加警戒.
	for d in _dishes:
		if not is_instance_valid(d):
			continue
		var plate_dish: DishMesh = d
		if plate_dish.bites > 0 or bool(plate_dish.get_meta("plate_taken", false)):
			continue
		var pcenter: Vector3 = plate_dish.global_position + Vector3(0.0, 0.10, 0.0)
		var palong := _ray_sphere_area(cam_pos, fwd, pcenter, DISH_AIM_RADIUS, ITEM_REACH)
		if palong < 0.0 or palong >= best_along:
			continue
		best_along = palong
		best_precise = {
			"kind": "empty_plate",
			"prompt": "[ F ]   拾取空餐盘（被服务员看见会增加警戒）",
			"entity": plate_dish,
			"dish": plate_dish,
		}
	if _seated:
		for d in _dishes:
			var dish: DishMesh = d
			if not is_instance_valid(dish) or dish.bites <= 0:
				continue
			var center: Vector3 = dish.global_position + Vector3(0.0, 0.10, 0.0)
			var along := _ray_sphere_area(cam_pos, fwd, center, DISH_AIM_RADIUS, DISH_REACH)
			if along < 0.0 or along >= best_along:
				continue
			best_along = along
			best_precise = {
				"kind": "dish",
				"prompt": "[ E ]   吃 %s（剩 %d 口）" % [dish.display_name, dish.bites],
				"entity": dish,
				"dish": dish,
			}
	if not best_precise.is_empty():
		return best_precise
	if _seated:
		return {"kind": "stand", "prompt": "[ E ]   起身离开座位"}

	# v0.9 上锁的暗门: 有对应钥匙时按 E 开门; 急迫时可撞门
	for id in ["west", "east"]:
		if not room.secret_door_locked(id) or room.secret_door_broken(id):
			continue
		var sc := room.secret_door_center(id)
		var sp := Vector3(player.global_position.x - sc.x, 0.0, player.global_position.z - sc.z)
		var sdist := sp.length()
		var to_sec := Vector3(sc.x, 1.0, sc.z) - cam_pos
		var slen := to_sec.length()
		if sdist < ActorTuning.DOOR_RAM_RANGE and slen > 0.05 and fwd.dot(to_sec / slen) > 0.30:
			var sname := ("西暗区暗门" if id == "west" else "东暗区暗门")
			if _player_has_key(room.secret_door_key(id)):
				return {
					"kind": "secret_unlock",
					"prompt": "[ E ]   用钥匙打开%s" % sname,
					"point": Vector3(sc.x, 1.0, sc.z),
					"door": id,
				}
			if _urgent:
				return {
					"kind": "ram_door",
					"prompt": "[ E ]   撞%s（耐久 %d%%）" % [sname, int(round(room.secret_door_hp_ratio(id) * 100.0))],
					"point": Vector3(sc.x, 1.0, sc.z),
					"door": id,
				}
			return {"kind": "secret_locked", "prompt": "%s已上锁 · 需要%s（Shift 急迫可撞开）" % [sname, Items.display_name({"id": room.secret_door_key(id)})], "point": Vector3(sc.x, 1.0, sc.z), "door": id}

	# v0.8 上锁的大门: 靠近并朝向大门时显示门锁提示; 急迫状态下可撞门
	if room.door_locked and not room.door_broken:
		var door_pt := Vector3(RestaurantRoom.DOOR_CENTER.x, 1.20, RestaurantRoom.DOOR_CENTER.z)
		var pflat := Vector3(RestaurantRoom.DOOR_CENTER.x, player.global_position.y + 1.20, RestaurantRoom.DOOR_CENTER.z)
		var pdist := Vector2(player.global_position.x - RestaurantRoom.DOOR_CENTER.x, player.global_position.z - RestaurantRoom.DOOR_CENTER.z).length()
		var to_door := pflat - cam_pos
		var dlen := to_door.length()
		if pdist < ActorTuning.DOOR_RAM_RANGE and dlen > 0.05:
			var ddot := fwd.dot(to_door / dlen)
			if ddot > 0.30:
				if _urgent:
					return {
						"kind": "ram_door",
						"prompt": "[ E ]   撞门（大门耐久 %d%%）" % int(round(room.door_hp_ratio() * 100.0)),
						"point": door_pt,
					}
				return {"kind": "door_locked", "prompt": "大门已上锁 · 结账后找大门警卫开门（按住 Shift 急迫可撞门）", "point": door_pt}

	# 粗目标: 前台, 座位与结账, 仍在附近并朝向目标时可用
	var cands: Array = []
	if _stage == Stage.CHECKIN and room.is_inside(player.global_position):
		cands.append({"kind": "reception", "point": RestaurantRoom.RECEPTION_FRONT, "radius": 2.9, "prompt": "[ E ]   到前台登记", "bias": 0.0})
	if not _seated and (_stage == Stage.FIND_TABLE or (_stage == Stage.DINING and not _checkout_done)):
		cands.append({"kind": "seat", "side": "west", "point": room.chair_pos(_assigned_idx, "west") + Vector3(0.0, 0.85, 0.0), "radius": 2.1, "prompt": "[ E ]   在 %s 号桌西侧就座" % room.table_number(_assigned_idx), "bias": 0.0})
		cands.append({"kind": "seat", "side": "east", "point": room.chair_pos(_assigned_idx, "east") + Vector3(0.0, 0.85, 0.0), "radius": 2.1, "prompt": "[ E ]   在 %s 号桌东侧就座" % room.table_number(_assigned_idx), "bias": 0.0})
	if _stage == Stage.DINING and not _seated and _table_cleared() and not _checkout_done and room.is_inside(player.global_position):
		cands.append({"kind": "checkout", "point": RestaurantRoom.RECEPTION_FRONT, "radius": 2.9, "prompt": "[ E ]   前台确认结账", "bias": 0.0})
	var best := {}
	var best_score := -999.0
	for c in cands:
		var to: Vector3 = c["point"] - cam_pos
		var dist := to.length()
		if dist > float(c["radius"]):
			continue
		var dot := fwd.dot(to / maxf(dist, 0.001))
		if dot < 0.45:
			continue
		var score := dot * 2.0 - dist * 0.16 + float(c["bias"])
		if score > best_score:
			best_score = score
			best = c
	return best


func _do_interact(target: Dictionary) -> void:
	match str(target.get("kind", "")):
		"reception":
			_do_checkin()
		"seat":
			_do_sit(str(target.get("side", "west")))
		"stand":
			_stand_from_seat()
		"dish":
			_begin_eat_dish(target["dish"])
		"checkout":
			_do_checkout()
		"ram_door":
			_do_ram_door(str(target.get("door", "main")))
		"secret_unlock":
			var sdid := str(target.get("door", "west"))
			if room.unlock_secret_door(sdid):
				_show_dialog("用 %s 打开了%s，后面就是暗区通道。" % [Items.display_name({"id": room.secret_door_key(sdid)}), ("西暗区暗门" if sdid == "west" else "东暗区暗门")], 3.0)
				_toast("暗门已解锁（钥匙不消耗）", 1.8)
			_cancel_eat("")
		"secret_locked":
			_toast("这扇暗门已上锁，需要对应钥匙；按住 Shift 急迫可以撞开", 2.2)
		"door_locked":
			_toast("大门已上锁！结账后找大门警卫开门，或按住 Shift 急迫冲撞破门", 2.2)
		"ask_open":
			_ask_gate_open()


func _player_has_key(key_id: String) -> bool:
	if inventory == null:
		return false
	for i in Inventory.TOTAL_SIZE:
		var inst = inventory.get_slot(i)
		if inst != null and str(inst.get("id", "")) == key_id:
			return true
	return false


func _ask_gate_open() -> void:
	## 结账后请大门警卫走向大门蓄力解锁.
	if _open_requested or _is_over():
		return
	if _gate_guard == null or not is_instance_valid(_gate_guard) or _gate_guard.dead:
		_toast("大门警卫倒下了，没人能开门……只能撞门了", 2.2)
		return
	if _gate_guard.is_on_door_duty():
		return
	_open_requested = true
	_gate_guard.order_door_duty("unlock")
	_gate_guard.say("好的，我这就去给您开门，请稍等。", 2.4)
	_toast("大门警卫正走向大门解锁…", 2.0)
	_update_objective()


func _do_ram_door(target: String = "main") -> void:
	## 急迫冲撞上锁的门 (main 大门 / west, east 暗门): 消耗体力, 扣耐久, 极高仇恨并引来守卫聚集堵门.
	if _is_over():
		return
	var is_secret := target == "west" or target == "east"
	if is_secret:
		if not room.secret_door_locked(target) or room.secret_door_broken(target):
			return
	else:
		if not room.door_locked or room.door_broken:
			return
	if _ram_cd > 0.0:
		_toast("撞门冷却中 %.1f 秒" % _ram_cd, 1.0)
		return
	if not _urgent:
		_toast("按住 Shift 进入急迫并移动冲撞，才能撞开上锁的门", 1.8)
		return
	if _stamina < ActorTuning.DOOR_RAM_STAMINA:
		_toast("体力不足，撞不动门", 1.2)
		return
	_cancel_eat("")
	_cancel_steal("")
	_stamina = maxf(0.0, _stamina - ActorTuning.DOOR_RAM_STAMINA)
	_stamina_delay = ActorTuning.STAMINA_REGEN_DELAY
	_ram_cd = ActorTuning.DOOR_RAM_COOLDOWN
	_attack_cd = maxf(_attack_cd, 0.35)
	# v0.14.0: 撞门只惊动警卫集结; 店长阶段不再因此推进, 狗警卫只按超时队列出动.
	var broken := false
	var center := Vector3(RestaurantRoom.DOOR_CENTER.x, 0.0, RestaurantRoom.DOOR_CENTER.z)
	var hp_txt := 0
	if is_secret:
		var res_s := room.damage_secret_door(target, ActorTuning.DOOR_RAM_DAMAGE)
		broken = bool(res_s["broken"])
		hp_txt = int(round(room.secret_door_hp_ratio(target) * 100.0))
		center = room.secret_door_center(target)
	else:
		var res := room.damage_door(ActorTuning.DOOR_RAM_DAMAGE)
		broken = bool(res["broken"])
		hp_txt = int(round(room.door_hp_ratio() * 100.0))
	var away := player.global_position - center
	away.y = 0.0
	if away.length() < 0.05:
		away = Vector3(0.0, 0.0, -1.0)
	player.apply_knockback(away, ActorTuning.DOOR_RAM_BACKSTEP)
	player.add_shake(0.5)
	# 所有员工警戒暴涨, 附近食客仇恨上升
	door_ram_alert_player()
	for s in _staff():
		if is_instance_valid(s):
			s.add_alert(ActorTuning.DOOR_RAM_ALERT)
	for d in _diner_actors():
		if is_instance_valid(d) and d.global_position.distance_to(player.global_position) < 9.5:
			d.add_hatred(ActorTuning.DOOR_RAM_DINER_HATRED)
	# 警卫迅速聚集: 大门警卫与最近巡逻警卫去门口堵门, 其余警卫二档赶来
	_rally_guards_to(center)
	if _shout_cd <= 0.0:
		_shout_cd = ActorTuning.SHOUT_COOLDOWN
		var shouter := _nearest_guard_to(center)
		if shouter != null:
			shouter.say("有人在撞门！全体集合，堵住门口，抓住他！", 2.8)
	_toast("%s被撞破！趁现在逃出去！" % ("暗门" if is_secret else "大门") if broken else "撞门！耐久剩余 %d%%" % hp_txt, 2.2 if broken else 1.6)
	_update_objective()


func door_ram_alert_player() -> void:
	## 撞门会极快拉高全体警戒, 并让大厅未结账警报生效.
	if not _checkout_done:
		_hall_alarm = true


func _rally_guards_to(pos: Vector3) -> void:
	var alive: Array = []
	for g in _guards:
		if is_instance_valid(g) and not g.dead:
			alive.append(g)
	if alive.is_empty():
		return
	# 选两名最近的警卫去门口堵门, 其余人拉满二档向玩家聚集
	alive.sort_custom(func(a, b): return a.global_position.distance_to(pos) < b.global_position.distance_to(pos))
	var blockers := 0
	for g in alive:
		var guard: GuardActor = g
		if blockers < 2:
			var ang := 0.9 + float(blockers) * 1.3
			var bp := Vector3(RestaurantRoom.DOOR_CENTER.x + cos(ang) * 1.1, 0.0, RestaurantRoom.DOOR_CENTER.z - 1.0 + sin(ang) * 0.35)
			guard.assign_block_duty(bp, ActorTuning.DOOR_RAM_BLOCK_HOLD)
			guard.raise_alert_to(ActorTuning.ALERT_TIER1 + 8.0)
			blockers += 1
		else:
			guard.clear_block_duty()
			guard.raise_alert_to(ActorTuning.GUARD_POUNCE_SWARM_ALERT)


# ---------------------------------------------------------------- 道具, 快捷栏与背包

func _do_pickup_or_pack(target: Dictionary) -> void:
	var kind := str(target.get("kind", ""))
	if kind == "pickup":
		var ent: ItemEntity = target["entity"]
		if not is_instance_valid(ent):
			return
		var incoming: Dictionary = ent.data.duplicate(true)
		var slot := _hotbar_select
		var old = inventory.get_slot(slot)
		_remove_item_entity(ent)
		inventory.set_slot(slot, incoming)
		if old != null:
			_spawn_world_item(old, _feet_drop_pos())
			_toast("已拾取 %s，%s 掉在脚下" % [Items.display_name(incoming), Items.short_name(old)], 1.8)
		else:
			_toast("已拾取 %s（快捷栏 %d）" % [Items.display_name(incoming), slot + 1], 1.5)
		_after_inventory_change()
	elif kind == "empty_plate":
		## v0.13.0: 拾取空餐盘进快捷栏; 服务员看见会提高警戒并喊话.
		var pd: DishMesh = target.get("dish", null)
		if pd == null or not is_instance_valid(pd) or pd.bites > 0 or bool(pd.get_meta("plate_taken", false)):
			return
		pd.set_meta("plate_taken", true)
		_dishes.erase(pd)
		pd.queue_free()
		var plate_inst := Items.make_instance("plate")
		var old_plate = inventory.get_slot(_hotbar_select)
		inventory.set_slot(_hotbar_select, plate_inst)
		if old_plate != null:
			_spawn_world_item(old_plate, _feet_drop_pos())
		_after_inventory_change()
		var seen_by: WaiterActor = null
		for w in _waiters:
			if is_instance_valid(w) and not w.dead and _can_see(w, player.global_position):
				seen_by = w
				w.add_alert(ActorTuning.EMPTY_PLATE_ALERT)
				w.say("喂！别随便拿店里的盘子！", 2.2)
				break
		if seen_by != null:
			_toast("捡走空餐盘被服务员看见了，警戒上升！", 1.9)
		else:
			_toast("拾取空餐盘（快捷栏 %d）" % (_hotbar_select + 1), 1.5)
	elif kind == "dish":
		## v0.11.0: 食物不能再打包带走, 只能按 E 吃掉.
		_toast("食物不能打包，请按 E 吃掉", 1.4)


func _use_current_item() -> void:
	if inventory == null:
		return
	var inst = inventory.get_slot(_hotbar_select)
	if inst == null:
		return
	var d := Items.def(str(inst.get("id", "")))
	var kind := str(d.get("kind", Items.KIND_MISC))
	if kind == Items.KIND_FOOD:
		_begin_eat_packed()
		if _eat_active:
			_toast("正在吃 %s…保持不动" % Items.display_name(inst), 0.9)
	else:
		_toast("手持 %s：%s（左键挥击）" % [Items.display_name(inst), str(d.get("desc", ""))], 2.0)


func _select_hotbar(index: int) -> void:
	_hotbar_select = clampi(index, 0, Inventory.HOTBAR_SIZE - 1)
	_refresh_hotbar()
	var inst = inventory.get_slot(_hotbar_select)
	if inst == null:
		_toast("快捷栏 %d：空手" % (_hotbar_select + 1), 1.0)
	else:
		_toast("快捷栏 %d：%s" % [_hotbar_select + 1, Items.display_name(inst)], 1.1)


func _cycle_hotbar(step: int) -> void:
	var next := (_hotbar_select + step + Inventory.HOTBAR_SIZE) % Inventory.HOTBAR_SIZE
	_select_hotbar(next)


func _set_backpack_open(open: bool) -> void:
	if _is_over() or _backpack_open == open:
		return
	if open and _paused:
		return
	if open:
		_cancel_steal("")
		_cancel_eat("")
	_backpack_open = open
	if open:
		if _backpack_ui != null:
			_backpack_ui.open(inventory)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		player.control_enabled = false
		_crosshair.visible = false
		_prompt_wrap.visible = false
		_set_aimed_entity(null)
	else:
		if _backpack_ui != null:
			_backpack_ui.close()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		player.control_enabled = true
		_crosshair.visible = true


func _on_backpack_drop(index: int) -> void:
	_drop_inventory_slot(index)


func _drop_inventory_slot(index: int) -> void:
	if inventory == null:
		return
	var inst = inventory.get_slot(index)
	if inst == null:
		return
	inventory.set_slot(index, null)
	_spawn_world_item(inst, _feet_drop_pos())
	_after_inventory_change()
	_toast("已丢弃 %s，掉在脚下" % Items.display_name(inst), 1.4)


func _feet_drop_pos() -> Vector3:
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		fwd = Vector3(0.0, 0.0, 1.0)
	fwd = fwd.normalized()
	var p := player.global_position + fwd * 0.42
	var ang := float(_item_entities.size()) * 1.7
	p += Vector3(cos(ang), 0.0, sin(ang)) * 0.07
	p.y = 0.02
	return p


func _spawn_world_item(inst: Dictionary, pos: Vector3) -> ItemEntity:
	var ent := ItemEntity.spawn(_items_root, inst, pos)
	_item_entities.append(ent)
	return ent


func _remove_item_entity(ent: ItemEntity) -> void:
	_item_entities.erase(ent)
	if _aimed_entity == ent:
		_aimed_entity = null
	ent.queue_free()


func _set_aimed_entity(obj: Object) -> void:
	if _aimed_entity == obj:
		return
	if _aimed_entity != null and is_instance_valid(_aimed_entity) and _aimed_entity.has_method("set_highlighted"):
		_aimed_entity.set_highlighted(false)
	_aimed_entity = obj
	if _aimed_entity != null and is_instance_valid(_aimed_entity) and _aimed_entity.has_method("set_highlighted"):
		_aimed_entity.set_highlighted(true)


# ---------------------------------------------------------------- 状态, 隐匿, 战斗与 NPC 反应

func _aimed_npc(cam_pos: Vector3, fwd: Vector3, reach: float) -> NpcActor:
	var best: NpcActor = null
	var best_along := 999.0
	for a in _actors:
		if not is_instance_valid(a):
			continue
		var npc: NpcActor = a
		var along := _ray_sphere_area(cam_pos, fwd, npc.aim_center(), ActorTuning.ATTACK_NPC_RADIUS, reach)
		if along < 0.0 or along >= best_along:
			continue
		best_along = along
		best = npc
	return best


func _steal_allowed(npc: NpcActor) -> bool:
	## 处于对方视野之外: 对方昏迷或死亡, 或者玩家在对方背后.
	if npc.dead or npc.stun_timer > 0.0:
		return true
	var to_player := player.global_position - npc.global_position
	to_player.y = 0.0
	if to_player.length() < 0.01:
		return true
	return to_player.normalized().dot(npc.forward_flat()) < ActorTuning.STEAL_BEHIND_DOT


func _can_see(npc: NpcActor, pos: Vector3) -> bool:
	if npc.dead or npc.stun_timer > 0.0:
		return false
	var to := pos - npc.global_position
	to.y = 0.0
	var dist := to.length()
	if dist < 1.15:
		return true
	var view_range := ActorTuning.WAITER_VIEW_RANGE
	if npc is GuardActor:
		view_range = ActorTuning.GUARD_VIEW_RANGE
	if dist > view_range:
		return false
	return npc.forward_flat().dot(to / dist) > ActorTuning.VIEW_CONE_DOT


func _shout(npc: NpcActor, text: String) -> void:
	if _shout_cd > 0.0:
		return
	_shout_cd = ActorTuning.SHOUT_COOLDOWN
	npc.say(text, 2.2)


func _nearest_guard_to(pos: Vector3) -> GuardActor:
	## v0.9.1: 找距离指定位置最近的存活警卫, 用于让他头顶弹出喊话气泡.
	var best: GuardActor = null
	var best_d := 1e9
	for g in _guards:
		if not is_instance_valid(g) or g.dead:
			continue
		var d: float = g.global_position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = g
	return best


func _raise_violence_alert(pos: Vector3, victim: NpcActor, big: bool) -> void:
	## v0.14.0: 只有视野内看见玩家打人的警卫会提高警戒; 服务员不管打人, 其他食客也不因目睹而涨仇恨.
	var amount := ActorTuning.ALERT_ASSAULT_SEEN if big else ActorTuning.ALERT_VIOLENCE_SEEN
	for g in _guards:
		if not is_instance_valid(g) or g.dead or g == victim:
			continue
		if _can_see(g, pos):
			g.add_alert(amount)
			_shout(g, "有人闹事！")


func _begin_steal(npc: NpcActor) -> void:
	if npc == null or not is_instance_valid(npc) or _is_over():
		return
	if _stun_timer > 0.0 or _restrained_timer > 0.0 or _pinned_timer > 0.0 or _eat_active:
		return
	if not _crouching or _seated:
		return
	if not _steal_allowed(npc):
		_steal_detected(npc, "在对方正面伸手，被当场发现了！")
		return
	if npc.inventory == null or npc.inventory.item_count() == 0:
		_toast("%s 身上没有可偷取的道具" % npc.display_label, 1.6)
		return
	_steal_target = npc
	_steal_t = 0.0
	_steal_start_pos = player.global_position
	_steal_start_target_pos = npc.global_position
	_steal_start_yaw = npc.rotation.y
	_steal_watch_t = 0.0
	_set_aimed_entity(null)
	_prompt_wrap.visible = false


func _steal_callout(witness: NpcActor) -> void:
	## v0.14.0: 偷窃被看见: 目击者喊话并让周围 NPC 回头; 不额外系统提示, 服务员不因普通偷窃涨警戒.
	if witness == null or not is_instance_valid(witness):
		return
	witness.say("抓小偷！有人偷东西！", 2.6)
	if witness.model != null and witness.model.has_method("play_attack"):
		witness.model.play_attack(0.28)
	var center := player.global_position
	for a in _actors:
		if not is_instance_valid(a) or a == witness or a == player:
			continue
		var n: NpcActor = a
		if n.dead:
			continue
		if n.global_position.distance_to(center) <= ActorTuning.STEAL_CALLOUT_RADIUS:
			n.alert_turn_to(center, 2.6)


func _steal_detected(npc: NpcActor, msg: String) -> void:
	## v0.14.0: 偷窃被目标或目击者发现: 被偷者仇恨上升并安排回击一次 (所有角色都有仇恨值).
	_toast(msg, 1.9)
	if npc != null and is_instance_valid(npc) and not npc.dead:
		npc.add_hatred(ActorTuning.HATRED_TRIGGER + 6.0)
		npc.provoke_retaliation(1)
		if npc is GuardActor:
			npc.add_alert(ActorTuning.GUARD_SEE_STEAL_ALERT)
	_cancel_steal("")


func _update_steal(delta: float) -> void:
	var npc := _steal_target
	if npc == null or not is_instance_valid(npc):
		_cancel_steal("")
		return
	if not _crouching or _seated:
		_cancel_steal("离开隐匿状态，偷窃取消")
		return
	if player.global_position.distance_to(_steal_start_pos) > ActorTuning.STEAL_MOVE_TOLERANCE:
		_cancel_steal("移动打断了偷窃")
		return
	if npc.global_position.distance_to(_steal_start_target_pos) > ActorTuning.STEAL_TARGET_MOVE_TOLERANCE:
		_cancel_steal("%s 动了一下，偷窃被打断" % npc.display_label)
		return
	if player.global_position.distance_to(npc.global_position) > ActorTuning.STEAL_TARGET_MAX_DIST:
		_cancel_steal("%s 走开了，偷窃被打断" % npc.display_label)
		return
	if not npc.dead and absf(angle_difference(_steal_start_yaw, npc.rotation.y)) > ActorTuning.STEAL_TURN_TOLERANCE:
		_steal_detected(npc, "%s 回头察觉了你的动作！" % npc.display_label)
		return
	_steal_watch_t -= delta
	if _steal_watch_t <= 0.0:
		_steal_watch_t = 0.2
		for s in _staff():
			if not is_instance_valid(s) or s == npc:
				continue
			if _can_see(s, player.global_position):
				## v0.14.0: 只有警卫发现偷东西会涨警戒; 服务员只对偷盘子有反应.
				if s is GuardActor:
					s.add_alert(ActorTuning.GUARD_SEE_STEAL_ALERT)
				_steal_callout(s)
				_steal_detected(npc, "%s 偷东西被 %s 看见了！" % [npc.display_label, s.display_label])
				return
	_steal_t += delta
	if _steal_t >= ActorTuning.STEAL_TIME:
		_finish_steal()


func _finish_steal() -> void:
	var npc := _steal_target
	_steal_target = null
	_steal_t = 0.0
	_hide_charge()
	if npc == null or not is_instance_valid(npc):
		return
	var got: Dictionary = {}
	if npc.inventory != null:
		got = npc.inventory.take_random(_rng)
	if got.is_empty():
		_toast("%s 身上没有可偷取的道具" % npc.display_label, 1.6)
		return
	var inst: Dictionary = got["inst"]
	var slot := inventory.first_empty_hotbar()
	if slot < 0:
		slot = inventory.first_empty()
	if slot < 0:
		_spawn_world_item(inst, _feet_drop_pos())
		_toast("背包已满，偷到的 %s 掉在脚下" % Items.display_name(inst), 2.0)
	else:
		inventory.set_slot(slot, inst)
		var where := ("快捷栏 %d" % (slot + 1)) if slot < Inventory.HOTBAR_SIZE else "背包"
		_toast("偷到了 %s（放进%s）" % [Items.display_name(inst), where], 1.9)
	_after_inventory_change()


func _cancel_steal(reason: String = "") -> void:
	if _steal_target == null:
		return
	_steal_target = null
	_steal_t = 0.0
	_hide_charge()
	if reason != "":
		_toast(reason, 1.5)


func _do_assault(npc: NpcActor) -> void:
	if npc == null or not is_instance_valid(npc) or npc.dead or _is_over():
		return
	if _attack_cd > 0.0 or player.is_recovering() or player.leaping or _eat_active or _pinned_timer > 0.0:
		return
	if _stamina < ActorTuning.STAMINA_ASSAULT_COST:
		_toast("体力不足，无法突击", 1.4)
		return
	_stamina = maxf(0.0, _stamina - ActorTuning.STAMINA_ASSAULT_COST)
	_stamina_delay = ActorTuning.STAMINA_REGEN_DELAY
	_attack_cd = 0.45
	_hunger = maxf(0.0, _hunger - ActorTuning.HUNGER_DECAY_ACTION * 1.2)
	var res: Dictionary = npc.take_hit(ActorTuning.ASSAULT_DAMAGE, ActorTuning.ASSAULT_STUN, player.global_position, ActorTuning.ASSAULT_KNOCKBACK, false)
	if bool(res.get("died", false)):
		_toast("突击击倒了 %s" % npc.display_label, 1.8)
	else:
		_toast("突击命中 %s，击退并眩晕" % npc.display_label, 1.5)
	if npc.inventory != null and npc.inventory.item_count() > 0 and _rng.randf() < ActorTuning.ASSAULT_DROP_CHANCE:
		var got: Dictionary = npc.inventory.take_random(_rng)
		if not got.is_empty():
			var inst: Dictionary = got["inst"]
			var drop := npc.global_position + Vector3(_rng.randf_range(-0.3, 0.3), 0.0, _rng.randf_range(0.3, 0.5))
			drop.y = 0.02
			_spawn_world_item(inst, drop)
			_toast("把 %s 的 %s 踹飞了" % [npc.display_label, Items.display_name(inst)], 1.8)
	_raise_violence_alert(player.global_position, npc, true)


func _primary_action() -> void:
	if _is_over() or _paused or _backpack_open or _seated or _eat_active:
		return
	if _stun_timer > 0.0 or _restrained_timer > 0.0 or _pinned_timer > 0.0:
		return
	if _attack_cd > 0.0 or player.is_recovering() or player.leaping:
		return
	if _steal_target != null:
		return
	var held = inventory.get_slot(_hotbar_select)
	if held != null and Items.is_food(held):
		_use_current_item()
		return
	if _sprinting:
		_start_leap()
		return
	_do_melee(held)


func _start_leap() -> void:
	if _stamina < ActorTuning.STAMINA_LEAP_COST:
		_toast("体力不足 %d%%，无法飞扑" % int(ActorTuning.STAMINA_LEAP_COST), 1.4)
		return
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.01:
		return
	_stamina = maxf(0.0, _stamina - ActorTuning.STAMINA_LEAP_COST)
	_stamina_delay = ActorTuning.STAMINA_REGEN_DELAY
	player.start_leap(fwd.normalized(), ActorTuning.LEAP_DISTANCE, ActorTuning.LEAP_DURATION)
	if not player.leaping:
		return
	_leap_targets.clear()
	_attack_cd = ActorTuning.LEAP_DURATION + ActorTuning.LEAP_RECOVER + 0.1


func _update_leap_hits() -> void:
	var p := player.global_position
	for a in _actors:
		if not is_instance_valid(a):
			continue
		var npc: NpcActor = a
		if npc.dead or _leap_targets.has(npc):
			continue
		var d := npc.global_position - p
		d.y = 0.0
		if d.length() > ActorTuning.LEAP_HIT_RADIUS:
			continue
		_leap_targets.append(npc)
		var res: Dictionary = npc.take_hit(ActorTuning.LEAP_DAMAGE, ActorTuning.LEAP_STUN, p, ActorTuning.LEAP_HIT_KNOCKBACK, false)
		var tail := "，将其击倒" if bool(res.get("died", false)) else ""
		_toast("飞跃命中 %s%s" % [npc.display_label, tail], 1.5)
		_raise_violence_alert(p, npc, true)


func _do_melee(held) -> void:
	_attack_cd = ActorTuning.ATTACK_COOLDOWN
	var dmg := ActorTuning.ATTACK_UNARMED_DAMAGE
	var stun := ActorTuning.ATTACK_UNARMED_STUN
	var weapon := false
	if held != null and Items.is_weapon(held):
		weapon = true
		var d := Items.def(str(held.get("id", "")))
		dmg = float(d.get("damage", 10))
		stun = float(d.get("stun", 0.4))
	var aim := player.get_aim()
	var cam_pos: Vector3 = aim["pos"]
	var fwd: Vector3 = aim["forward"]
	var best: NpcActor = null
	var best_dist := 999.0
	for a in _actors:
		if not is_instance_valid(a):
			continue
		var npc: NpcActor = a
		if npc.dead:
			continue
		var to := npc.aim_center() - cam_pos
		var flat := Vector3(to.x, 0.0, to.z)
		var dist := flat.length()
		if dist > ActorTuning.ATTACK_REACH:
			continue
		var dot := fwd.dot(to.normalized())
		if dot < ActorTuning.ATTACK_CONE_DOT:
			continue
		if dist < best_dist:
			best_dist = dist
			best = npc
	if weapon:
		_hunger = maxf(0.0, _hunger - ActorTuning.HUNGER_DECAY_ACTION * 0.5)
		held["uses"] = int(held.get("uses", 1)) - 1
		if int(held["uses"]) <= 0:
			inventory.set_slot(_hotbar_select, null)
			_toast("%s 用完了" % Items.display_name(held), 1.3)
		else:
			inventory.set_slot(_hotbar_select, held)
		_after_inventory_change()
	if best == null:
		return
	var stealth := _crouching
	var lethal := stealth and best.hp <= dmg
	var res: Dictionary = best.take_hit(dmg, stun, player.global_position, 1.2, lethal)
	var died := bool(res.get("died", false))
	if lethal and died:
		_toast("无声击杀 %s" % best.display_label, 1.9)
	elif died:
		_toast("击倒了 %s" % best.display_label, 1.6)
	else:
		_toast("命中 %s  -%d" % [best.display_label, int(dmg)], 1.1)
	if not (lethal and died):
		_raise_violence_alert(player.global_position, best, false)


func _update_timers(delta: float) -> void:
	if _attack_cd > 0.0:
		_attack_cd = maxf(0.0, _attack_cd - delta)
	if _shout_cd > 0.0:
		_shout_cd = maxf(0.0, _shout_cd - delta)
	if _ram_cd > 0.0:
		_ram_cd = maxf(0.0, _ram_cd - delta)
	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
	if _restrained_timer > 0.0:
		_restrained_timer = maxf(0.0, _restrained_timer - delta)
		if _restrained_timer <= 0.0:
			_toast("扣押结束，可以行动了", 1.5)
	if _pinned_timer > 0.0:
		_pinned_timer = maxf(0.0, _pinned_timer - delta)
		if _pinned_timer <= 0.0:
			_toast("挣脱了扑倒压制，快跑！", 1.6)
	if _restricted_cd > 0.0:
		_restricted_cd = maxf(0.0, _restricted_cd - delta)


func _update_modes(delta: float) -> void:
	var locked := _seated or _backpack_open or _paused or _is_over()
	var control_lock := _stun_timer > 0.0 or _restrained_timer > 0.0 or _pinned_timer > 0.0
	var ctrl := (Input.is_key_pressed(KEY_CTRL) or _debug_force_crouch) and not locked and not control_lock
	var shift := (Input.is_key_pressed(KEY_SHIFT) or _debug_force_urgent) and not locked and not control_lock
	_crouching = ctrl
	_urgent = shift and not ctrl and _stamina > 0.0
	_sprinting = _urgent and not _seated and player.input_moving() and not player.is_recovering() and not player.leaping and _steal_target == null
	var spd := ActorTuning.SPEED_WALK
	if _crouching:
		spd = ActorTuning.SPEED_CROUCH
	elif _sprinting:
		spd = ActorTuning.SPEED_SPRINT
	if _hunger < ActorTuning.HUNGER_LOW:
		spd *= ActorTuning.HUNGER_LOW_SPEED_SCALE
	elif _hunger > ActorTuning.HUNGER_HIGH:
		spd *= ActorTuning.HUNGER_HIGH_SPEED_SCALE
	player.move_speed = spd
	player.set_crouch_eye(_crouching and not _seated)
	if not _seated:
		player.input_locked = control_lock
	# 体力: 奔跑消耗, 停止后延迟回复
	if _sprinting:
		_stamina = maxf(0.0, _stamina - ActorTuning.STAMINA_SPRINT_DRAIN * delta)
		_stamina_delay = ActorTuning.STAMINA_REGEN_DELAY
	else:
		if _stamina_delay > 0.0:
			_stamina_delay = maxf(0.0, _stamina_delay - delta)
		elif _stamina < ActorTuning.STAMINA_MAX:
			_stamina = minf(ActorTuning.STAMINA_MAX, _stamina + ActorTuning.STAMINA_REGEN * delta)
	# 饱食: 随时间下降, 移动与奔跑更快; 吃撑或过饿会降低移速; 饱食够高缓慢回血
	if not locked:
		var rate := ActorTuning.HUNGER_DECAY_IDLE
		if _sprinting:
			rate += ActorTuning.HUNGER_DECAY_SPRINT
		elif player.is_moving():
			rate += ActorTuning.HUNGER_DECAY_MOVE
		_hunger = clampf(_hunger - rate * delta, 0.0, ActorTuning.HUNGER_MAX)
		if _hunger >= ActorTuning.HUNGER_REGEN_FROM and _hp < ActorTuning.PLAYER_MAX_HP:
			_hp = minf(ActorTuning.PLAYER_MAX_HP, _hp + ActorTuning.HUNGER_REGEN_RATE * delta)


func _update_door_alert(_delta: float) -> void:
	## v0.14.0: 取消靠近大门自动给全体员工涨警戒; 未结账跑出去只由后续玩法与狗警卫超时队列处理.
	pass


func _show_charge(progress: float, text: String, color: Color) -> void:
	if _charge_ring == null:
		return
	_charge_ring.visible = true
	_charge_ring.set_charge(progress, text, color)


func _hide_charge() -> void:
	if _charge_ring != null:
		_charge_ring.visible = false


func _update_charge_ring() -> void:
	if _charge_ring == null:
		return
	if _steal_target != null:
		var left := maxf(0.0, ActorTuning.STEAL_TIME - _steal_t)
		_show_charge(_steal_t / ActorTuning.STEAL_TIME, "偷窃 %.1fs" % left, Color("ffd870"))
		return
	if _eat_active:
		_show_charge(_eat_t / maxf(_eat_duration, 0.01), "进食中…保持不动", Color("9be08a"))
		return
	# v0.11.0: 他人 (服务员投掷, 警卫扑倒, 大门警卫锁门/开门, 首领蓄力等) 的蓄力不再在玩家视角显示加载条
	_hide_charge()


func _update_status_hud() -> void:
	if _status_panel == null:
		return
	_stat_hp_fill.size.x = STAT_BAR_WIDTH * clampf(_hp / ActorTuning.PLAYER_MAX_HP, 0.0, 1.0)
	_stat_hunger_fill.size.x = STAT_BAR_WIDTH * clampf(_hunger / ActorTuning.HUNGER_MAX, 0.0, 1.0)
	_stat_stamina_fill.size.x = STAT_BAR_WIDTH * clampf(_stamina / ActorTuning.STAMINA_MAX, 0.0, 1.0)
	var hunger_col := Color(0.95, 0.68, 0.26)
	if _hunger < ActorTuning.HUNGER_LOW or _hunger > ActorTuning.HUNGER_HIGH:
		hunger_col = Color(0.95, 0.36, 0.30)
	_stat_hunger_fill.color = hunger_col
	var txt := ""
	var col := Color("dfe8f2")
	if _pinned_timer > 0.0:
		txt = "被扑倒压制  %.1f 秒（其他警卫正在围上来）" % _pinned_timer
		col = Color("ff7d70")
	elif _restrained_timer > 0.0:
		txt = "被扣押  %.1f 秒（不能移动）" % _restrained_timer
		col = Color("ff7d70")
	elif _stun_timer > 0.0:
		txt = "眩晕中  %.1f 秒" % _stun_timer
		col = Color("ffb26b")
	elif _eat_active:
		txt = "进食中…不要移动（受击会打断）"
		col = Color("9be08a")
	elif _steal_target != null:
		txt = "潜行偷窃中…不要移动"
		col = Color("ffd870")
	elif _crouching:
		txt = "隐匿（脚步轻，靠近可偷窃）"
		col = Color("8fd0ff")
	elif _sprinting:
		txt = "急迫奔跑（消耗体力）"
		col = Color("ffb26b")
	elif _urgent:
		txt = "急迫（对准 NPC 按 E 突击）"
		col = Color("ffb26b")
	elif _hunger < ActorTuning.HUNGER_LOW:
		txt = "饥饿：移动变慢"
		col = Color("ff9f7a")
	elif _hunger > ActorTuning.HUNGER_HIGH:
		txt = "吃撑了：移动变慢"
		col = Color("ff9f7a")
	_status_label.text = txt
	_status_label.add_theme_color_override("font_color", col)


func _on_npc_strike_player(damage: float, stun: float, from_pos: Vector3, knock: float = 0.0) -> void:
	if _is_over():
		return
	_hp = maxf(0.0, _hp - damage)
	# v0.8 击退反馈: 沿攻击来源反方向推开玩家并伴随镜头震动与红色受击闪屏
	var away := player.global_position - from_pos
	away.y = 0.0
	if away.length() < 0.05:
		away = Vector3(sin(player.yaw), 0.0, cos(player.yaw))
	if knock > 0.0:
		player.apply_knockback(away, knock)
	else:
		player.apply_knockback(away, minf(4.0, damage * 0.25))
	_hurt_flash = 0.55
	_cancel_eat("受击，进食被打断")
	_cancel_steal("")
	_toast("受到攻击  -%d" % int(round(damage)), 1.2)
	if stun > 0.0:
		_stun_timer = maxf(_stun_timer, stun)
		player.input_locked = true
	if _hp <= 0.0:
		_lose("你被餐厅的人打倒在地，被扔出了大门……")


func _on_waiter_throw_plate(thrower: NpcActor, from_pos: Vector3, target_pos: Vector3, flight_time: float, damage: float, stun: float, knock: float) -> void:
	## 服务员二阶段蓄力完成, 生成一只沿抛物线飞向预判落点的餐盘 (可误伤沿途其他 NPC).
	if _is_over():
		return
	var plate := PlateProjectile.new()
	plate.name = "PlateProjectile"
	add_child(plate)
	plate.setup(player, thrower, _actors)
	plate.launch(from_pos, target_pos, flight_time, damage, stun, knock)
	plate.hit_player.connect(_on_plate_hit_player)
	plate.hit_npc.connect(_on_plate_hit_npc)
	_plate_projectiles.append(plate)


func _on_plate_hit_npc(npc: NpcActor, damage: float, stun: float, from_pos: Vector3, knock: float, thrower: NpcActor) -> void:
	## v0.11.0: 餐盘误伤其他角色, 被砸中者会对投掷者产生仇恨/冲突.
	if _is_over() or npc == null or not is_instance_valid(npc) or npc.dead:
		return
	npc.take_hit(damage, stun, from_pos, knock, false, thrower)
	_notify_chaos()


func _on_plate_hit_player(damage: float, stun: float, from_pos: Vector3, knock: float) -> void:
	if _is_over():
		return
	_on_npc_strike_player(damage, stun, from_pos, knock)
	_toast("被飞来的餐盘砸中  -%d" % int(round(damage)), 1.6)


func _on_npc_knocked_items(count: int) -> void:
	if _is_over() or inventory == null:
		return
	for i in count:
		var got: Dictionary = inventory.take_random(_rng)
		if got.is_empty():
			break
		var inst: Dictionary = got["inst"]
		_spawn_world_item(inst, _feet_drop_pos())
		_after_inventory_change()
		_toast("被警卫打掉了 %s" % Items.display_name(inst), 1.6)


func _on_npc_custody_player_removed(_confiscate: int = 0, _collector: NpcActor = null) -> void:
	## v0.11.0: 警卫扣押行为已取消, 仅保留扑倒.
	pass


func _on_npc_pounce_player(guard: NpcActor) -> void:
	## 二档警卫扑倒命中: 玩家被硬控, 其他警卫拉高一档以上并解除堵门, 一拥而上.
	if _is_over():
		return
	_cancel_eat("被扑倒，进食被打断")
	_cancel_steal("")
	_pinned_timer = ActorTuning.GUARD_POUNCE_PIN_SECONDS
	_stun_timer = 0.0
	player.velocity = Vector3.ZERO
	player.input_locked = true
	var from_pos := guard.global_position if (guard != null and is_instance_valid(guard)) else player.global_position
	_hp = maxf(0.0, _hp - ActorTuning.GUARD_POUNCE_DAMAGE)
	var away := player.global_position - from_pos
	away.y = 0.0
	if away.length() > 0.05:
		player.apply_knockback(away, 1.2)
	_hurt_flash = 0.7
	player.add_shake(0.8)
	var who := guard.display_label if (guard != null and is_instance_valid(guard)) else "警卫"
	for g in _guards:
		if not is_instance_valid(g) or g == guard or g.dead:
			continue
		g.clear_block_duty()
		g.raise_alert_to(ActorTuning.GUARD_POUNCE_SWARM_ALERT)
	_toast("被%s扑倒！其他警卫一拥而上！" % who, 2.4)
	if _hp <= 0.0:
		_lose("你被警卫扑倒压制，随后被拖出了大门……")


func is_player_pinned() -> bool:
	return _pinned_timer > 0.0


func guard_collect_contraband(guard: GuardActor) -> void:
	## 警卫路过自动拾取地上的违禁物 (武器与钥匙) 收进自己的背包.
	if guard == null or not is_instance_valid(guard) or guard.dead or guard.inventory == null:
		return
	for e in _item_entities.duplicate():
		if not is_instance_valid(e):
			continue
		var ent: ItemEntity = e
		if not Items.is_contraband(ent.data):
			continue
		var d := ent.global_position.distance_to(guard.global_position)
		if d > ActorTuning.GUARD_PICKUP_RADIUS:
			continue
		var inst: Dictionary = ent.data.duplicate(true)
		if guard.inventory.add_instance(inst, false) < 0:
			continue
		var nm := Items.display_name(inst)
		_remove_item_entity(ent)


func _update_zone_rules(_delta: float) -> void:
	## v0.14.0 警戒判定: 一般警戒只在对应角色视野内触发.
	## 警卫: 看见偷东西 / 看见闯安保大厅或员工违禁区 / 看见玩家打人; 服务员: 只对偷盘子有反应.
	if _is_over() or room == null or player == null or not _debug_zone_rules:
		return
	var pp := player.global_position
	# 未结账闯入安保大厅: 只有当时看得见玩家的警卫会立刻拉高警戒, 不再全店同步上涨.
	var bad_hall := _stage != Stage.CHECKIN and not _checkout_done and not _seated and room.in_security_hall(pp) and not room.door_broken
	if bad_hall:
		if not _hall_alarm:
			_hall_alarm = true
			for g in _guards:
				if is_instance_valid(g) and not g.dead and _can_see(g, pp):
					g.raise_alert_to(ActorTuning.ALERT_HALL_IMMEDIATE)
					g.say("还没结账就闯进安保区？！拦住他！", 2.4)
			_toast("未结账闯入安保区，被看见的警卫立刻警戒！", 2.2)
	else:
		_hall_alarm = false
	# 员工违禁区: 被警卫亲眼看见才涨他的警戒, 每个警卫每次闯入只触发一次; 服务员不理.
	var inside_restricted := room.in_restricted_zone(pp) and not _seated
	if inside_restricted:
		for g in _guards:
			if not is_instance_valid(g) or g.dead:
				continue
			if not _can_see(g, pp):
				continue
			if _restricted_seen.has(g):
				continue
			_restricted_seen[g] = true
			g.add_alert(ActorTuning.GUARD_SEE_RESTRICTED_ALERT)
			g.say("这里是员工禁区，谁让你进来的！", 2.2)
		if not _restricted_inside:
			_restricted_inside = true
			toast_restricted_warn()
		_restricted_cd -= _delta
		if _restricted_cd <= 0.0:
			_restricted_cd = ActorTuning.ALERT_RESTRICTED_REPEAT
			_toast("你闯入了员工违禁区域！", 1.6)
	else:
		_restricted_inside = false
		_restricted_cd = 0.0
		_restricted_seen.clear()


func in_restricted_zone(p: Vector3) -> bool:
	return room != null and room.in_restricted_zone(p)


func obstacle_circles() -> Array:
	return room.obstacle_circles() if room != null else []


func toast_restricted_warn() -> void:
	_toast("前方是员工违禁区域，被警卫看见会提高警戒！", 2.2)


func _after_inventory_change() -> void:
	_refresh_hotbar()
	if _backpack_ui != null and _backpack_ui.visible:
		_backpack_ui.refresh()


func _refresh_hotbar() -> void:
	if _hotbar_panels.is_empty() or inventory == null:
		return
	for i in Inventory.HOTBAR_SIZE:
		var panel: Panel = _hotbar_panels[i]
		var nm: Label = _hotbar_names[i]
		var uses: Label = _hotbar_uses[i]
		var inst = inventory.get_slot(i)
		var active := i == _hotbar_select
		var bg := Color(0.05, 0.09, 0.15, 0.78)
		var border := Color(1.0, 1.0, 1.0, 0.34) if inst != null else Color(1.0, 1.0, 1.0, 0.14)
		if active:
			bg = Color(0.10, 0.16, 0.24, 0.90)
			border = Color(0.98, 0.84, 0.45, 0.95)
		panel.add_theme_stylebox_override("panel", UIStyle.flat_box(bg, 10, border, 2 if active else 1, 0.0, 0.0))
		if inst == null:
			nm.text = "空"
			nm.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.30))
			uses.text = ""
		else:
			nm.text = Items.short_name(inst)
			nm.add_theme_color_override("font_color", Color("fff6dc"))
			var n := int(inst.get("uses", 1))
			uses.text = ("×%d" % n) if n > 1 else ""


# ---------------------------------------------------------------- v0.10.0 首领逻辑

func _provoke_dog_boss(amount: float = ActorTuning.DOG_BOSS_ENGAGE_ALERT, line: String = "") -> void:
	if _dog_boss == null or not is_instance_valid(_dog_boss) or _dog_boss.dead:
		return
	if line != "":
		_dog_boss.provoke_boss(amount, line)
	else:
		_dog_boss.provoke_boss(amount)


func _on_boss_provoked(_boss: NpcActor) -> void:
	## v0.14.0: 不再用首领被激怒的全局提示; 仇恨由各角色通用回击处理.
	pass


func _on_dog_boss_form_changed(form: String) -> void:
	if _is_over():
		return
	if form == Villains.GUARD_FORM_DOG:
		_toast("狗警卫进入狗形态！", 2.2)
		player.add_shake(0.8)
	else:
		_toast("狗警卫切回了人形态", 1.6)


func _on_manager_feed_random() -> void:
	## v0.14.0: 店长一阶段每隔 30 秒随机挑一位食客 (含玩家) 增加待用餐数量, 配善意喊话.
	if _is_over() or _stage != Stage.DINING or _checkout_done or room == null:
		return
	if _manager_boss == null or not is_instance_valid(_manager_boss) or _manager_boss.dead:
		return
	var candidates: Array = []
	for entry in _diners:
		var d = entry.get("actor", null)
		if d == null or not is_instance_valid(d):
			continue
		var dn: DinerActor = d
		if dn.dead or dn.escaped or dn.meal_finished:
			continue
		candidates.append({"npc": dn, "table": int(entry.get("table", -1))})
	var player_unfinished := _player_dining_unfinished()
	if player_unfinished:
		candidates.append({"player": true})
	if candidates.is_empty():
		return
	var picked: Dictionary = candidates[_rng.randi_range(0, candidates.size() - 1)]
	if picked.has("player"):
		_on_manager_force_feed(1)
		return
	var dn: DinerActor = picked["npc"]
	var table_idx := int(picked.get("table", -1))
	if table_idx < 0:
		return
	var kinds := ["roast", "cake", "soup", "steak", "salad", "drink"]
	var kind := str(kinds[_rng.randi_range(0, kinds.size() - 1)])
	var added_count := int(_manager_extra_count.get(dn, 0))
	var slot := 1 + (added_count % 4)
	_manager_extra_count[dn] = added_count + 1
	var dish := DishMesh.make(kind, false)
	room.dishes_root.add_child(dish)
	dish.global_position = room.slot_position(table_idx, slot)
	dn.add_extra_meal(dish)
	dn.meal_finished = false
	if not dn.eating_started and not dn.stuffed:
		dn.eating_started = true
		dn._eat_timer = maxf(dn._eat_timer, 2.4)


func _player_dining_unfinished() -> bool:
	return _stage == Stage.DINING and not _checkout_done and not _table_cleared()


func _on_manager_force_feed(count: int) -> void:
	if _is_over() or _stage != Stage.DINING or _checkout_done or room == null:
		return
	var added := 0
	var kinds := ["roast", "cake"]
	for slot in [4, 5]:
		if added >= count:
			break
		if _served_slots.has(slot):
			continue
		var occupied := false
		for d in _dishes:
			if is_instance_valid(d) and int(d.get_meta("slot", -1)) == slot:
				occupied = true
				break
		if occupied:
			continue
		var kind := str(kinds[added % kinds.size()])
		var dish := DishMesh.make(kind, true)
		dish.set_meta("slot", slot)
		room.dishes_root.add_child(dish)
		dish.global_position = room.slot_position(_assigned_idx, slot)
		_served_slots[slot] = true
		_dishes.append(dish)
		_extra_required += 1
		added += 1
	if added <= 0:
		_toast("店长想给你加餐，但桌上已经摆满了", 1.8)
		return
	if _seated:
		_auto_stand_pending = false
		_leave_delay = 0.0
	room.set_sign("店长加餐", "把新上的菜也清盘")
	_toast("店长热心加餐：又上了 %d 道菜，慢慢吃" % added, 2.4)
	_update_objective()


func _on_manager_slam(pos: Vector3, radius: float, damage: float, stun: float, knock: float) -> void:
	## v0.14.0: 二阶段压击锁定目标 (食客或玩家), 并对周围其他人提高对目标食客的仇恨值而不是警戒值.
	if _is_over():
		return
	var victim_npc: NpcActor = null
	if _manager_boss != null and is_instance_valid(_manager_boss):
		var sn: NpcActor = _manager_boss.slam_target_npc
		if sn != null and is_instance_valid(sn) and not sn.dead:
			victim_npc = sn
	var pp := player.global_position
	var player_hit := false
	if victim_npc == null:
		var flat := Vector3(pp.x - pos.x, 0.0, pp.z - pos.z)
		if flat.length() <= radius:
			player_hit = true
			_on_npc_strike_player(damage, stun, pos, knock)
			player.add_shake(1.0)
			_toast("店长从天而降砸中了你！周围食客对你的仇恨大幅上升", 2.6)
		else:
			player.add_shake(0.35)
			_toast("店长压空了！趁机拉开距离", 1.6)
		for d in _diner_actors():
			if is_instance_valid(d) and not d.dead and not d.escaped and d.global_position.distance_to(pp) <= ActorTuning.MANAGER_SLAM_HATRED_RADIUS:
				d.add_hatred(ActorTuning.MANAGER_SLAM_HATRED)
		return
	# 锁定食客: 只结算该食客受击; 玩家若站在落点内也会被震到.
	var vpos := victim_npc.global_position
	var vflat := Vector3(vpos.x - pos.x, 0.0, vpos.z - pos.z)
	if vflat.length() <= radius and not victim_npc.dead:
		victim_npc.take_hit(damage, stun, pos, knock, false, _manager_boss)
	_notify_chaos()
	var pflat := Vector3(pp.x - pos.x, 0.0, pp.z - pos.z)
	if pflat.length() <= radius:
		player_hit = true
		_on_npc_strike_player(damage, stun, pos, knock)
		player.add_shake(0.8)
	if player_hit:
		_toast("店长压中了目标，你也受到波及！", 2.0)
	# 周围其他人对这位被压的食客仇恨大幅上升: 进入针对该食客的冲突追击.
	var center := victim_npc.global_position if is_instance_valid(victim_npc) else pos
	for a in _actors:
		if not is_instance_valid(a) or a == victim_npc or a == _manager_boss:
			continue
		if _is_boss_actor(a):
			continue
		var other: NpcActor = a
		if other.dead:
			continue
		if other is DinerActor and (other as DinerActor).escaped:
			continue
		if other.global_position.distance_to(center) > ActorTuning.MANAGER_SLAM_TARGET_HATRED_RADIUS:
			continue
		if other.conflict_active and other.conflict_target == victim_npc:
			continue
		other.start_conflict(victim_npc, false, 12.0)


func is_manager_lock_active() -> bool:
	return _manager_lock_player or (_manager_lock_npc != null and is_instance_valid(_manager_lock_npc))


func _clear_manager_lock() -> void:
	_manager_lock_npc = null
	_manager_lock_player = false
	if _manager_boss != null and is_instance_valid(_manager_boss):
		_manager_boss.clear_phase2_target()
		_manager_alert = maxf(_manager_alert, ActorTuning.MANAGER_PHASE1_ALERT)


func _update_manager_phase2() -> void:
	## 太久没吃东西的食客会被店长二阶段锁定; 锁定时暂停店长对其他人的警戒增长.
	if _debug_hold_boss:
		return
	if not _meal_started or _is_over():
		return
	if _manager_boss == null or not is_instance_valid(_manager_boss) or _manager_boss.dead:
		if is_manager_lock_active():
			_manager_lock_npc = null
			_manager_lock_player = false
		return
	var grace := ActorTuning.MANAGER_PHASE2_LOCK_GRACE
	# 已锁定目标咬了一口 / 吃完 / 逃跑 / 倒下后解除锁定.
	if _manager_lock_player:
		if not _player_dining_unfinished() or _no_eat_t < grace * 0.35:
			_clear_manager_lock()
	elif _manager_lock_npc != null:
		var cur := _manager_lock_npc
		var cur_d := cur as DinerActor
		if not is_instance_valid(cur) or cur.dead or cur_d == null or cur_d.escaped or cur_d.meal_finished or cur_d.stuffed or cur_d.no_eat_t < grace * 0.35:
			_clear_manager_lock()
	if is_manager_lock_active():
		_manager_alert = maxf(_manager_alert, ActorTuning.MANAGER_PHASE2_ALERT)
		return
	# 寻找最久没吃东西且尚未吃完的食客; 食客优先, 其次才是玩家自己.
	var victim: DinerActor = null
	var worst := grace
	for d in _diner_actors():
		if not is_instance_valid(d) or d.dead or d.escaped or d.meal_finished or d.stuffed:
			continue
		if d.no_eat_t >= worst:
			worst = d.no_eat_t
			victim = d
	var player_lock := false
	if victim == null and _player_dining_unfinished() and _no_eat_t >= grace:
		player_lock = true
	if victim == null and not player_lock:
		return
	_manager_alert = maxf(_manager_alert, ActorTuning.MANAGER_PHASE2_ALERT)
	_manager_boss.engage_phase(2)
	if player_lock:
		_manager_lock_player = true
		_manager_lock_npc = null
		_manager_boss.lock_to_player()
		_toast("太久没吃东西，店长展开二阶段锁定了你！", 2.6)
	else:
		_manager_lock_npc = victim
		_manager_lock_player = false
		_manager_boss.lock_to_npc(victim)
		_toast("店长展开二阶段，盯上了太久没吃东西的食客！", 2.2)


func _update_boss_logic(delta: float) -> void:
	## v0.14.0: 店长阶段由阶段一闲逛加餐与二阶段食客锁定驱动; 狗警卫不再自然涨警戒, 只按超时队列追捕.
	if _is_over():
		return
	## 店长锁定了某个食客时, 暂停玩家这边不吃东西计时与店长对其他人的警戒增长.
	var locked_on_diner := is_manager_lock_active() and _manager_lock_npc != null
	if not locked_on_diner and _stage == Stage.DINING and not _checkout_done and not _table_cleared():
		_no_eat_t += delta
	elif not locked_on_diner:
		_no_eat_t = 0.0
	if _manager_boss != null and is_instance_valid(_manager_boss) and not _manager_boss.dead:
		if _manager_boss.phase >= 2 or is_manager_lock_active():
			_manager_alert = maxf(_manager_alert, ActorTuning.MANAGER_PHASE2_ALERT)
		elif _manager_boss.phase >= 1:
			_manager_alert = maxf(_manager_alert, ActorTuning.MANAGER_PHASE1_ALERT)
	_update_manager_phase2()
	if _dog_boss != null and is_instance_valid(_dog_boss) and not _dog_boss.dead:
		# 保持形态切换阈值条件只用超时队列或血量, 不因逃跑/撞门/禁区自动出动.
		if not _dog_boss.engaged and _dog_boss.alert > 0.0:
			_dog_boss.alert = maxf(0.0, _dog_boss.alert - ActorTuning.ALERT_DECAY * delta)
			_dog_boss.alert_tier = _dog_boss._tier_for(_dog_boss.alert, _dog_boss.alert_tier)


func _build_boss_panel(root: Control) -> void:
	_boss_panel = PanelContainer.new()
	_boss_panel.name = "BossPanel"
	_boss_panel.anchor_left = 0.0
	_boss_panel.anchor_right = 0.0
	_boss_panel.anchor_top = 0.0
	_boss_panel.anchor_bottom = 0.0
	_boss_panel.offset_left = 24.0
	_boss_panel.offset_right = 504.0
	_boss_panel.offset_top = 134.0
	_boss_panel.offset_bottom = 222.0
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_theme_stylebox_override("panel", UIStyle.flat_box(Color(0.10, 0.05, 0.06, 0.76), 10, Color(0.95, 0.45, 0.38, 0.55), 1, 14, 8))
	_boss_panel.visible = false
	root.add_child(_boss_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_panel.add_child(v)
	for key in ["dog", "manager"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.visible = false
		v.add_child(row)
		var lbl := Label.new()
		UIStyle.style_label(lbl, 14, Color("ffe6d8"), 700, 0)
		lbl.custom_minimum_size = Vector2(210.0, 0.0)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(220.0, 12.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
		var bg := ColorRect.new()
		bg.color = Color(1.0, 1.0, 1.0, 0.14)
		bg.size = Vector2(220.0, 12.0)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(bg)
		var fill := ColorRect.new()
		fill.color = Color(0.95, 0.34, 0.28)
		fill.size = Vector2(220.0, 12.0)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(fill)
		_boss_rows[key] = {"row": row, "label": lbl, "fill": fill, "width": 220.0}


func _update_boss_hud() -> void:
	if _boss_panel == null:
		return
	if _is_over():
		_boss_panel.visible = false
		return
	var any := false
	var dog_row: Dictionary = _boss_rows.get("dog", {})
	if _dog_boss != null and is_instance_valid(_dog_boss) and not _dog_boss.dead and _dog_boss.engaged:
		any = true
		dog_row["row"].visible = true
		var dog_form := _dog_boss.form == Villains.GUARD_FORM_DOG
		dog_row["label"].text = "狗警卫 · %s  %d/%d" % ["狗形态" if dog_form else "人形态", int(ceil(_dog_boss.hp)), int(_dog_boss.max_hp)]
		dog_row["fill"].size.x = float(dog_row["width"]) * clampf(_dog_boss.hp / _dog_boss.max_hp, 0.0, 1.0)
		dog_row["fill"].color = Color(0.95, 0.28, 0.24) if dog_form else Color(0.95, 0.62, 0.30)
	elif dog_row.has("row"):
		dog_row["row"].visible = false
	var mgr_row: Dictionary = _boss_rows.get("manager", {})
	if _manager_boss != null and is_instance_valid(_manager_boss) and not _manager_boss.dead and _manager_boss.phase >= 1:
		any = true
		mgr_row["row"].visible = true
		var p2 := _manager_boss.phase >= 2
		mgr_row["label"].text = "店长 艾慕杰 · %s  %d/%d" % ["二阶段" if p2 else "一阶段", int(ceil(_manager_boss.hp)), int(_manager_boss.max_hp)]
		mgr_row["fill"].size.x = float(mgr_row["width"]) * clampf(_manager_boss.hp / _manager_boss.max_hp, 0.0, 1.0)
		mgr_row["fill"].color = Color(0.78, 0.28, 0.72) if p2 else Color(0.92, 0.48, 0.42)
	elif mgr_row.has("row"):
		mgr_row["row"].visible = false
	_boss_panel.visible = any


func _update_alert_hud() -> void:
	if _alert_label == null:
		return
	if _manager_alert <= 0.5 or _is_over():
		_alert_label.visible = false
		return
	_alert_label.visible = true
	var stage_txt := ""
	if _manager_boss != null and is_instance_valid(_manager_boss) and not _manager_boss.dead:
		if _manager_boss.phase >= 2:
			stage_txt = " · 二阶段 67餐厅展开"
		elif _manager_boss.phase >= 1:
			stage_txt = " · 一阶段 闲逛加餐"
	elif _manager_boss != null and _manager_boss.dead:
		stage_txt = " · 已倒下"
	_alert_label.text = "店长警戒  %d%%%s" % [int(round(_manager_alert)), stage_txt]
	var hot := clampf(_manager_alert / MANAGER_ALERT_MAX, 0.0, 1.0)
	_alert_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.45).lerp(Color(1.0, 0.36, 0.30), hot))


# ---------------------------------------------------------------- v0.11.0 NPC 碰撞, 倒计时与连锁冲突

func resolve_npc_position(pos: Vector3, radius: float) -> Vector3:
	## NPC 移动/击退/扑倒后的落点修正: 不让任何 NPC 穿进墙体或上锁的门.
	if room == null:
		return pos
	return room.resolve_npc_circle(pos, radius)


func get_all_actors() -> Array:
	## 供警卫扑倒等动作查询场上全部角色 (含首领), 返回副本避免遍历时被外部改动.
	return _actors.duplicate()


func _update_meal_timers(delta: float) -> void:
	## v0.14.0: 玩家与食客各自倒计时; 到点未吃完进入狗警卫超时队列, 按到点先后依次追捕.
	if not _meal_started or _is_over():
		return
	if _chaos_toast_cd > 0.0:
		_chaos_toast_cd = maxf(0.0, _chaos_toast_cd - delta)
	_meal_left = maxf(0.0, _meal_left - delta)
	if _meal_left <= 0.0 and not _meal_timeout:
		_meal_timeout = true
		if _player_dining_unfinished():
			_enqueue_dog_overdue("player")
		_toast("你的用餐倒计时结束了！", 2.4)
	for a in _actors:
		if not is_instance_valid(a):
			continue
		if _is_boss_actor(a):
			continue
		if not (a is DinerActor):
			continue
		var dn: DinerActor = a
		if dn.dead or dn.escaped:
			continue
		if not dn.overdue:
			dn.meal_left = maxf(0.0, dn.meal_left - delta)
			if dn.meal_left <= 0.0:
				assign_overdue_target(dn)
	_update_timer_label()


func _enqueue_dog_overdue(item) -> void:
	for old in _dog_overdue_queue:
		if old == item:
			return
		if old is NpcActor and item is NpcActor and old == item:
			return
	_dog_overdue_queue.append(item)


func _update_dog_priority(_delta: float) -> void:
	## v0.14.0: 狗警卫严格按超时队列先后追捕最先到点且还没吃完的食客/玩家; 队列空了就回岗, 不再默认追玩家.
	if _debug_hold_boss:
		return
	if not _meal_started or _is_over():
		return
	if _dog_boss == null or not is_instance_valid(_dog_boss) or _dog_boss.dead:
		return
	var pick_npc: NpcActor = null
	var pick_player := false
	while not _dog_overdue_queue.is_empty():
		var item = _dog_overdue_queue[0]
		if item is String and str(item) == "player":
			if _meal_timeout and _player_dining_unfinished():
				pick_player = true
				break
			_dog_overdue_queue.pop_front()
			continue
		if item is DinerActor:
			var dn: DinerActor = item
			if is_instance_valid(dn) and not dn.dead and not dn.escaped and dn.is_meal_unfinished():
				pick_npc = dn
				break
		_dog_overdue_queue.pop_front()
	var was_engaged := _dog_boss.engaged
	if pick_player:
		_dog_boss.set_player_target()
		_dog_boss.set_engaged(true)
		if not was_engaged:
			_dog_boss.provoke_boss(ActorTuning.MEAL_TIMEOUT_DOG_ALERT)
		else:
			_dog_boss.raise_alert_to(maxf(_dog_boss.alert, ActorTuning.MEAL_TIMEOUT_DOG_ALERT))
		return
	if pick_npc != null:
		_dog_boss.set_priority_target(pick_npc)
		_dog_boss.set_engaged(true)
		if not was_engaged:
			_dog_boss.provoke_boss(ActorTuning.MEAL_TIMEOUT_DOG_ALERT)
		else:
			_dog_boss.raise_alert_to(maxf(_dog_boss.alert, ActorTuning.MEAL_TIMEOUT_DOG_ALERT))
		return
	if _dog_boss.engaged:
		_dog_boss.clear_attack_target()
		_dog_boss.set_engaged(false)
		_dog_boss.alert = minf(_dog_boss.alert, ActorTuning.DOG_BOSS_ENGAGE_ALERT)


func _update_diner_staff_alert(_delta: float) -> void:
	## v0.14.0: 旧的剩菜个人警戒自动触发盯人已移除; 店长只按太久没吃东西锁定, 锁定时其警戒增长暂停.
	pass


func _trigger_staff_on_diner_alert(diner: DinerActor) -> void:
	## v0.14.0: 保留旧接口为空实现, 避免旧探针或外部调用报错; 不再自动派员工盯人.
	if diner == null:
		return


func _pick_staff_for_waste(diner: DinerActor) -> NpcActor:
	## 优先选附近的跑堂服务员或巡逻警卫 (不动玩家专属服务员与大门警卫), 距离太远则不处理.
	var best: NpcActor = null
	var best_dist := 18.0
	for w in _ambient_waiters:
		if not is_instance_valid(w) or w.dead or w.conflict_active:
			continue
		var wd: float = w.global_position.distance_to(diner.global_position)
		if wd < best_dist:
			best_dist = wd
			best = w
	for g in _guards:
		if not is_instance_valid(g) or g.dead or g.conflict_active:
			continue
		if g == _gate_guard or g.is_on_door_duty():
			continue
		var gd: float = g.global_position.distance_to(diner.global_position)
		if gd < best_dist:
			best_dist = gd
			best = g
	return best


func _diner_at_table(table_idx: int) -> DinerActor:
	for d in _diners:
		if int(d.get("table", -1)) == table_idx:
			var a = d.get("actor", null)
			if a != null and is_instance_valid(a):
				return a
	return null


func _update_timer_label() -> void:
	if _timer_panel == null or _timer_label == null:
		return
	_timer_panel.visible = _meal_started and not _is_over()
	if not _timer_panel.visible:
		return
	if _meal_timeout:
		_timer_label.text = "用餐超时  ·  狗警卫正在抓人！"
		_timer_label.add_theme_color_override("font_color", Color("ff6b5e"))
		return
	var secs := maxi(0, int(ceil(_meal_left)))
	_timer_label.text = "用餐倒计时  %02d:%02d" % [int(secs / 60), secs % 60]
	if secs <= 30:
		_timer_label.add_theme_color_override("font_color", Color("ff7d70"))
	else:
		_timer_label.add_theme_color_override("font_color", Color("ffe6b0"))


func assign_overdue_target(actor: NpcActor) -> void:
	## v0.14.0: 食客到点没吃完时进入狗警卫超时队列 (先进先出), 同时起身趁乱逃向大门.
	if actor == null or not is_instance_valid(actor) or actor.dead or _is_over():
		return
	actor.overdue = true
	actor.meal_left = 0.0
	if actor is DinerActor:
		var dn: DinerActor = actor
		if dn.escaped:
			return
		_enqueue_dog_overdue(dn)
		if dn.is_meal_unfinished():
			dn.begin_escape()


func _notify_chaos() -> void:
	## v0.14.0: 不显示其他 NPC 的具体互动文案, 有人打起来时统一提示餐厅发生动乱.
	if _is_over():
		return
	if _chaos_toast_cd > 0.0:
		return
	_chaos_toast_cd = ActorTuning.NPC_CONFLICT_TOAST_CD
	_toast("餐厅发生动乱", 2.0)


func _choose_conflict_flee(t: NpcActor) -> bool:
	## 被追者的反应: 警卫反抗, 服务员多半逃跑, 食客按血量与随机决定反抗或逃跑.
	if t is GuardActor:
		return false
	if t is WaiterActor:
		return _rng.randf() < 0.72
	if t is DinerActor:
		return t.hp < 55.0 or _rng.randf() < 0.42
	return _rng.randf() < 0.5


func _request_conflict_response(victim: NpcActor, attacker: NpcActor) -> void:
	## 被袭击/被追的 NPC 立刻做出反抗或逃跑反应.
	if victim == null or attacker == null or not is_instance_valid(victim) or not is_instance_valid(attacker):
		return
	if victim == attacker or victim.dead or _is_boss_actor(victim):
		return
	if victim.conflict_active and victim.conflict_target == attacker:
		return
	victim.start_conflict(attacker, _choose_conflict_flee(victim), 9.0)


func on_npc_hurt_npc(victim: NpcActor, attacker: NpcActor) -> void:
	## v0.14.0: NPC 互相打到会引发反抗/逃跑与连锁冲突, 但不额外给员工涨警戒; 统一只提示一次"餐厅发生动乱".
	if _is_over() or victim == null or attacker == null or not is_instance_valid(victim) or not is_instance_valid(attacker):
		return
	_notify_chaos()
	if victim is ManagerActor or victim is BossGuardActor:
		return
	if attacker is ManagerActor or attacker is BossGuardActor:
		return
	if not victim.dead:
		_request_conflict_response(victim, attacker)
	var center := victim.global_position
	for a in _actors:
		if not is_instance_valid(a) or a == victim or a == attacker:
			continue
		if _is_boss_actor(a):
			continue
		var w: NpcActor = a
		if w.dead or w.conflict_active:
			continue
		if w is DinerActor and (w as DinerActor).escaped:
			continue
		if w.global_position.distance_to(center) > ActorTuning.NPC_CONFLICT_CHAIN_RADIUS:
			continue
		if _rng.randf() < ActorTuning.NPC_CONFLICT_CHAIN_CHANCE:
			_request_conflict_response(w, attacker)


func on_npc_conflict_strike_player(_attacker: NpcActor) -> void:
	## v0.14.0: 冲突中打到玩家只算打架动乱, 不自动给附近员工涨警戒.
	_notify_chaos()


func _separate_actors() -> void:
	## NPC 之间加实体挤压: 两个角色圆形脚底重叠时按体重分配推开, 避免人物站在同一位置.
	if _actors.size() < 2:
		return
	for _iter in ActorTuning.NPC_BODY_SEPARATION_ITER:
		for i in range(_actors.size()):
			var a = _actors[i]
			if not is_instance_valid(a):
				continue
			var na: NpcActor = a
			if na.dead or (na is DinerActor and (na as DinerActor).escaped):
				continue
			for j in range(i + 1, _actors.size()):
				var b = _actors[j]
				if not is_instance_valid(b):
					continue
				var nb: NpcActor = b
				if nb.dead or (nb is DinerActor and (nb as DinerActor).escaped):
					continue
				var da := na.global_position
				var db := nb.global_position
				var dx := db.x - da.x
				var dz := db.z - da.z
				var dist := sqrt(dx * dx + dz * dz)
				var min_dist := na.body_radius() + nb.body_radius() + ActorTuning.NPC_BODY_SEPARATION_PAD
				if dist >= min_dist:
					continue
				var dir := Vector2(1.0, 0.0) if dist < 0.001 else Vector2(dx / dist, dz / dist)
				var overlap := min_dist - dist
				var wa := maxf(0.1, na.body_weight())
				var wb := maxf(0.1, nb.body_weight())
				var total := wa + wb
				var push_a := overlap * (wb / total)
				var push_b := overlap * (wa / total)
				var pos_a := da - Vector3(dir.x * push_a, 0.0, dir.y * push_a)
				var pos_b := db + Vector3(dir.x * push_b, 0.0, dir.y * push_b)
				na.global_position = resolve_npc_position(pos_a, na.body_radius())
				nb.global_position = resolve_npc_position(pos_b, nb.body_radius())


# ---------------------------------------------------------------- 主循环

func _process(delta: float) -> void:
	if player == null or room == null:
		return
	room.focus_pos = player.global_position
	_update_toast(delta)
	_update_dialog(delta)
	if _hurt_flash > 0.0:
		_hurt_flash = maxf(0.0, _hurt_flash - delta * 1.8)
		if _hurt_rect != null:
			_hurt_rect.color = Color(0.86, 0.08, 0.05, _hurt_flash * 0.34)
	_prune_projectiles()
	if _won or _lost:
		return

	if _auto_stand_pending and _seated:
		_leave_delay -= delta
		if _leave_delay <= 0.0:
			_stand_from_seat()

	# 跑堂服务员 B/C/D: 按随机队列给食客桌上很多道菜 (随机桌序, 随机菜品, 随机摆位)
	if _meal_started and not _ambient_queue.is_empty():
		_ambient_timer -= delta
		if _ambient_timer <= 0.0:
			var job: Dictionary = _ambient_queue[0]
			var ti_next := int(job["table"])
			var target_diner := _diner_at_table(ti_next)
			## 食客已经吃不下或被反派盯上时, 跑堂不再给他补菜.
			if target_diner == null or target_diner.dead or target_diner.is_wasting() or target_diner.staff_alert_tier >= 1:
				_ambient_queue.pop_front()
				_ambient_served += 1
				_ambient_timer = 1.2
			else:
				var z_next := room.table_zone(ti_next)
				var pick_next := RestaurantRoom.PICKUP_B if z_next == "B" else RestaurantRoom.PICKUP_A
				var picked: WaiterActor = null
				for w in _ambient_waiters:
					if not is_instance_valid(w) or not w.is_idle():
						continue
					if w.home_pos.distance_to(pick_next) < 0.8:
						picked = w
						break
				if picked != null:
					_ambient_queue.pop_front()
					picked.deliver(ti_next, int(job["slot"]), str(job["kind"]))
					_ambient_served += 1
					_ambient_timer = 7.0
				else:
					_ambient_timer = 1.2

	# 结账后请开门期间, 大门警卫若倒下或被撞破门, 取消请求
	if _open_requested and (_gate_guard == null or not is_instance_valid(_gate_guard) or _gate_guard.dead or room.door_broken):
		_open_requested = false
		if not _gate_down_notified:
			_gate_down_notified = true
			_toast("大门警卫倒下了，没人能为你开门……只能撞门了", 2.4)
			_update_objective()

	_update_boss_logic(delta)
	if not _paused:
		_update_meal_timers(delta)
		_update_dog_priority(delta)
		_update_diner_staff_alert(delta)
		_separate_actors()
	_update_player(delta)
	_update_alert_hud()
	_update_boss_hud()
	_update_status_hud()
	_update_charge_ring()

	if _paused or _backpack_open:
		_prompt_wrap.visible = false
		_set_aimed_entity(null)
		_current_target = {}
		return

	if _steal_target != null:
		_prompt_wrap.visible = false
		_set_aimed_entity(null)
		_current_target = {}
	else:
		_current_target = find_interactable()
		if _current_target.is_empty():
			_prompt_wrap.visible = false
			_set_aimed_entity(null)
		else:
			_prompt_label.text = str(_current_target["prompt"])
			_prompt_wrap.visible = true
			_set_aimed_entity(_current_target.get("entity", null))

	if _stage == Stage.LEAVE and not _seated and player.global_position.z > RestaurantRoom.EXIT_Z:
		_win()
		return
	# v0.8: 只要进过餐厅并成功逃出大门就算胜利 (不强求结账, 未结账逃出记为强行逃离)
	if not _ever_inside and (_stage != Stage.CHECKIN or room.is_inside(player.global_position)):
		_ever_inside = true
	# v0.9.3: 未在前台登记前游戏还没开始, 出门不算结算; 登记后进过餐厅再逃出大门才算胜利
	if _stage != Stage.CHECKIN and _ever_inside and not _seated and not _is_over() and player.global_position.z > RestaurantRoom.EXIT_Z:
		_win()


func _prune_projectiles() -> void:
	## 清理已经碎裂并 queue_free 的餐盘投掷物引用.
	if _plate_projectiles.is_empty():
		return
	var keep: Array = []
	for p in _plate_projectiles:
		if is_instance_valid(p) and p.active:
			keep.append(p)
	_plate_projectiles = keep


func _update_player(delta: float) -> void:
	_update_timers(delta)
	_update_modes(delta)
	_update_door_alert(delta)
	_update_zone_rules(delta)
	if _eat_active:
		_update_eat(delta)
	if _steal_target != null:
		_update_steal(delta)
	if player.leaping:
		_update_leap_hits()


func _input(event: InputEvent) -> void:
	# 鼠标因失焦或切出窗口变成可见时, 点击游戏画面即可重新捕获鼠标
	if event is InputEventMouseButton and event.pressed:
		if player != null and not _is_over() and not _paused and not _backpack_open and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if player != null and not _is_over() and not _paused and not _backpack_open:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_ESCAPE:
			if _backpack_open:
				_set_backpack_open(false)
				get_viewport().set_input_as_handled()
			elif not _is_over():
				_set_paused(not _paused)
				get_viewport().set_input_as_handled()
			return
		if _is_over() or _paused:
			return
		if key == KEY_B:
			_set_backpack_open(not _backpack_open)
			get_viewport().set_input_as_handled()
			return
		if _backpack_open:
			return
		if _eat_active:
			return
		if key == KEY_1 or key == KEY_KP_1:
			_select_hotbar(0)
			get_viewport().set_input_as_handled()
		elif key == KEY_2 or key == KEY_KP_2:
			_select_hotbar(1)
			get_viewport().set_input_as_handled()
		elif key == KEY_3 or key == KEY_KP_3:
			_select_hotbar(2)
			get_viewport().set_input_as_handled()
		elif key == KEY_E and not _current_target.is_empty() and _steal_target == null:
			var k := str(_current_target.get("kind", ""))
			if k == "steal":
				_begin_steal(_current_target["npc"])
				get_viewport().set_input_as_handled()
			elif k == "assault":
				_do_assault(_current_target["npc"])
				get_viewport().set_input_as_handled()
			elif k != "pickup":
				_do_interact(_current_target)
				get_viewport().set_input_as_handled()
		elif key == KEY_F and not _current_target.is_empty() and _steal_target == null:
			var k := str(_current_target.get("kind", ""))
			if k == "pickup":
				_do_pickup_or_pack(_current_target)
				get_viewport().set_input_as_handled()
			elif k == "empty_plate":
				_do_pickup_or_pack(_current_target)
				get_viewport().set_input_as_handled()
			elif k == "dish":
				_toast("食物不能打包，对准菜品按 E 吃掉", 1.4)
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if _is_over() or _paused or _backpack_open or _eat_active:
			return
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_hotbar(-1)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_hotbar(1)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			_primary_action()
			get_viewport().set_input_as_handled()


func _update_objective() -> void:
	if _obj_label == null:
		return
	match _stage:
		Stage.CHECKIN:
			_obj_label.text = "走进餐厅，到前台找接待员登记"
		Stage.FIND_TABLE:
			if room.door_broken:
				_obj_label.text = "大门已被撞破！冲出大门即可获胜（不结账算强行逃离）"
			else:
				_obj_label.text = "前往 %s 号桌（金色箭头标记），到桌边按 E 就座（东西两侧凳子都可坐）" % room.table_number(_assigned_idx)
		Stage.DINING:
			var total := _required_dish_count()
			if room.door_broken:
				_obj_label.text = "大门已被撞破！趁乱跑出大门即可获胜"
			elif not _seated:
				if _table_cleared():
					_obj_label.text = "餐桌已清盘：到前台按 E 确认结账"
				elif _all_served():
					_obj_label.text = "还没吃完！回座位把剩下的菜吃光再去前台结账"
				else:
					_obj_label.text = "服务员正在上菜…（已上 %d / %d 道）" % [_served_slots.size(), total]
			elif not _all_served():
				_obj_label.text = "等待上菜…（已上 %d / %d 道），可以先吃上桌的菜" % [_served_slots.size(), total]
			elif _eaten_count == 0 and _bites_eaten == 0:
				_obj_label.text = "对准菜按 E 蓄力吃（共 %d 道，全部吃光后去前台结账）" % total
			else:
				_obj_label.text = "对准菜按 E 蓄力吃（已清盘 %d / %d 道）" % [_eaten_count, total]
		Stage.LEAVE:
			if room.door_broken:
				_obj_label.text = "大门已被撞破！冲出大门离开餐厅"
			elif _open_requested or (room.door_locked and _gate_guard != null and is_instance_valid(_gate_guard) and _gate_guard.is_on_door_duty()):
				_obj_label.text = "等待大门警卫走到大门处蓄力开门…"
			elif _gate_guard == null or not is_instance_valid(_gate_guard) or _gate_guard.dead:
				_obj_label.text = "大门警卫倒下了，没人能开门……只能撞门了（Shift 急迫冲撞）"
			elif _packed_detected:
				_obj_label.text = "前台已放行：到安保区按 E 请大门警卫开门（店长警戒持续上升，尽快离开！）"
			else:
				_obj_label.text = "结账完成！到安保区按 E 请大门警卫为你开门"
		Stage.WON:
			_obj_label.text = "通关：顺利离店" if _checkout_done else "通关：强行逃离"


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 10
	add_child(_hud)
	var root := Control.new()
	root.name = "HudRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(root)
	# 受击红色闪屏 (最底层, 不挡其它 HUD 也不吃鼠标)
	_hurt_rect = ColorRect.new()
	_hurt_rect.name = "HurtFlash"
	_hurt_rect.color = Color(0.86, 0.08, 0.05, 0.0)
	_hurt_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hurt_rect)

	# 左上目标卡
	_obj_panel = PanelContainer.new()
	_obj_panel.position = Vector2(24.0, 20.0)
	_obj_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_panel.add_theme_stylebox_override("panel", UIStyle.flat_box(Color(0.06, 0.10, 0.16, 0.66), 10, Color(0.88, 0.75, 0.45, 0.5), 1, 16, 10))
	root.add_child(_obj_panel)
	var obj_v := VBoxContainer.new()
	obj_v.add_theme_constant_override("separation", 4)
	obj_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_obj_panel.add_child(obj_v)
	var obj_head := Label.new()
	UIStyle.style_label(obj_head, 13, Color("f0d99a"), 600, 2)
	obj_head.text = "当 前 目 标  ·  6 7 餐 厅"
	obj_v.add_child(obj_head)
	_obj_label = Label.new()
	UIStyle.style_label(_obj_label, 19, Color("ffffff"), 600, 0)
	obj_v.add_child(_obj_label)

	# 右上操作提示
	_hint_label = Label.new()
	UIStyle.style_label(_hint_label, 12, Color(1.0, 1.0, 1.0, 0.85), 500, 0)
	_hint_label.text = "WASD 移动 · Ctrl 隐匿 · Shift 急迫奔跑 · E 交互/偷窃/突击 · F 拾取/交换 · 左键 使用/攻击/飞跃 · 1-3/滚轮 切换 · B 背包 · Esc 暂停"
	_hint_label.anchor_left = 1.0
	_hint_label.anchor_right = 1.0
	_hint_label.offset_left = -780.0
	_hint_label.offset_right = -24.0
	_hint_label.offset_top = 24.0
	_hint_label.offset_bottom = 46.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.7))
	_hint_label.add_theme_constant_override("outline_size", 5)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint_label)

	# 准星
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)
	var c_out := ColorRect.new()
	c_out.color = Color(0.0, 0.0, 0.0, 0.35)
	c_out.position = Vector2(-5.0, -5.0)
	c_out.size = Vector2(10.0, 10.0)
	c_out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.add_child(c_out)
	var c_dot := ColorRect.new()
	c_dot.color = Color(1.0, 1.0, 1.0, 0.95)
	c_dot.position = Vector2(-2.5, -2.5)
	c_dot.size = Vector2(5.0, 5.0)
	c_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.add_child(c_dot)

	# 底部交互提示 (位于快捷栏上方)
	_prompt_wrap = CenterContainer.new()
	_prompt_wrap.anchor_left = 0.0
	_prompt_wrap.anchor_right = 1.0
	_prompt_wrap.anchor_top = 1.0
	_prompt_wrap.anchor_bottom = 1.0
	_prompt_wrap.offset_top = -172.0
	_prompt_wrap.offset_bottom = -120.0
	_prompt_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_wrap.visible = false
	root.add_child(_prompt_wrap)
	var prompt_panel := PanelContainer.new()
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_panel.add_theme_stylebox_override("panel", UIStyle.parchment_box(11, 22, 8, 2))
	_prompt_wrap.add_child(prompt_panel)
	_prompt_label = Label.new()
	UIStyle.style_parchment_label(_prompt_label, 19, 700, 0)
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_panel.add_child(_prompt_label)

	# 底部对话条 (位于交互提示上方)
	_dialog_wrap = CenterContainer.new()
	_dialog_wrap.anchor_left = 0.0
	_dialog_wrap.anchor_right = 1.0
	_dialog_wrap.anchor_top = 1.0
	_dialog_wrap.anchor_bottom = 1.0
	_dialog_wrap.offset_top = -240.0
	_dialog_wrap.offset_bottom = -194.0
	_dialog_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialog_wrap.visible = false
	root.add_child(_dialog_wrap)
	var dialog_panel := PanelContainer.new()
	dialog_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog_panel.custom_minimum_size = Vector2(660, 0)
	dialog_panel.add_theme_stylebox_override("panel", UIStyle.parchment_box(12, 28, 13, 2))
	_dialog_wrap.add_child(dialog_panel)
	_dialog_label = Label.new()
	UIStyle.style_parchment_label(_dialog_label, 17, 600, 0)
	_dialog_label.custom_minimum_size = Vector2(604, 0)
	_dialog_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dialog_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog_panel.add_child(_dialog_label)

	# 顶部中间吐司反馈
	var toast_wrap := CenterContainer.new()
	toast_wrap.anchor_left = 0.0
	toast_wrap.anchor_right = 1.0
	toast_wrap.anchor_top = 0.0
	toast_wrap.anchor_bottom = 0.0
	toast_wrap.offset_top = 92.0
	toast_wrap.offset_bottom = 132.0
	toast_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_wrap)
	_toast_panel = PanelContainer.new()
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", UIStyle.parchment_box(11, 24, 7, 2))
	_toast_panel.modulate.a = 0.0
	toast_wrap.add_child(_toast_panel)
	_toast_label = Label.new()
	UIStyle.style_parchment_label(_toast_label, 21, 700, 1)
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_child(_toast_label)

	# 顶部店长警戒提示 (仅在携带未吃完食物被前台检测到之后显示)
	_alert_label = Label.new()
	UIStyle.style_label(_alert_label, 18, Color("ffd870"), 700, 2)
	_alert_label.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.12, 0.9))
	_alert_label.add_theme_constant_override("outline_size", 7)
	_alert_label.anchor_left = 0.0
	_alert_label.anchor_right = 1.0
	_alert_label.anchor_top = 0.0
	_alert_label.anchor_bottom = 0.0
	_alert_label.offset_top = 196.0
	_alert_label.offset_bottom = 224.0
	_alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_label.visible = false
	root.add_child(_alert_label)

	# v0.11.0 左上角用餐倒计时 (位于目标卡下方, 登记后出现)
	_timer_panel = PanelContainer.new()
	_timer_panel.name = "MealTimerPanel"
	_timer_panel.position = Vector2(24.0, 86.0)
	_timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_panel.add_theme_stylebox_override("panel", UIStyle.flat_box(Color(0.05, 0.09, 0.15, 0.78), 10, Color(0.95, 0.80, 0.42, 0.72), 1, 16, 6))
	_timer_panel.visible = false
	root.add_child(_timer_panel)
	_timer_label = Label.new()
	UIStyle.style_label(_timer_label, 21, Color("ffe6b0"), 700, 1)
	_timer_label.text = "用餐倒计时  03:00"
	_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_timer_panel.add_child(_timer_label)

	_build_boss_panel(root)
	_build_status_panel(root)
	_build_charge_ring(root)
	_build_hotbar(root)
	_build_backpack(root)
	_build_pause_overlay(root)
	_build_win_overlay(root)


func _build_status_panel(root: Control) -> void:
	_status_panel = PanelContainer.new()
	_status_panel.name = "StatusPanel"
	_status_panel.anchor_left = 0.0
	_status_panel.anchor_right = 0.0
	_status_panel.anchor_top = 1.0
	_status_panel.anchor_bottom = 1.0
	_status_panel.offset_left = 24.0
	_status_panel.offset_top = -152.0
	_status_panel.offset_right = 272.0
	_status_panel.offset_bottom = -20.0
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_theme_stylebox_override("panel", UIStyle.flat_box(Color(0.05, 0.09, 0.15, 0.74), 10, Color(0.62, 0.76, 0.90, 0.35), 1, 14, 10))
	root.add_child(_status_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_panel.add_child(v)
	_status_label = Label.new()
	UIStyle.style_label(_status_label, 13, Color("dfe8f2"), 700, 0)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_label.custom_minimum_size = Vector2(0.0, 18.0)
	_status_label.clip_text = true
	v.add_child(_status_label)
	_stat_hp_fill = _add_stat_row(v, "生命", Color(0.92, 0.36, 0.32))
	_stat_hunger_fill = _add_stat_row(v, "饱食", Color(0.95, 0.68, 0.26))
	_stat_stamina_fill = _add_stat_row(v, "体力", Color(0.36, 0.72, 0.95))


func _add_stat_row(parent: VBoxContainer, text: String, color: Color) -> ColorRect:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = text
	UIStyle.style_label(lbl, 13, Color("dfe8f2"), 600, 0)
	lbl.custom_minimum_size = Vector2(34.0, 0.0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(STAT_BAR_WIDTH, 12.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var bg := ColorRect.new()
	bg.color = Color(1.0, 1.0, 1.0, 0.14)
	bg.size = Vector2(STAT_BAR_WIDTH, 12.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(bg)
	var fill := ColorRect.new()
	fill.color = color
	fill.size = Vector2(STAT_BAR_WIDTH, 12.0)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(fill)
	return fill


func _build_charge_ring(root: Control) -> void:
	_charge_ring = ChargeRing.new()
	_charge_ring.name = "ChargeRing"
	_charge_ring.anchor_left = 0.5
	_charge_ring.anchor_right = 0.5
	_charge_ring.anchor_top = 0.5
	_charge_ring.anchor_bottom = 0.5
	_charge_ring.offset_left = -140.0
	_charge_ring.offset_right = 140.0
	_charge_ring.offset_top = -70.0
	_charge_ring.offset_bottom = 70.0
	_charge_ring.visible = false
	root.add_child(_charge_ring)


func _build_hotbar(root: Control) -> void:
	_hotbar_wrap = CenterContainer.new()
	_hotbar_wrap.name = "HotbarWrap"
	_hotbar_wrap.anchor_left = 0.0
	_hotbar_wrap.anchor_right = 1.0
	_hotbar_wrap.anchor_top = 1.0
	_hotbar_wrap.anchor_bottom = 1.0
	_hotbar_wrap.offset_top = -100.0
	_hotbar_wrap.offset_bottom = -26.0
	_hotbar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hotbar_wrap)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar_wrap.add_child(row)
	for i in Inventory.HOTBAR_SIZE:
		var panel := Panel.new()
		panel.name = "HotbarSlot_%d" % i
		panel.custom_minimum_size = Vector2(68.0, 68.0)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", UIStyle.flat_box(Color(0.05, 0.09, 0.15, 0.78), 10, Color(1.0, 1.0, 1.0, 0.14), 1, 0.0, 0.0))
		row.add_child(panel)
		var num := Label.new()
		num.offset_left = 7.0
		num.offset_top = 3.0
		num.offset_right = 26.0
		num.offset_bottom = 21.0
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIStyle.style_label(num, 12, Color(1.0, 1.0, 1.0, 0.5), 600, 0)
		num.text = str(i + 1)
		panel.add_child(num)
		var nm := Label.new()
		nm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		nm.offset_left = 4.0
		nm.offset_top = 6.0
		nm.offset_right = -4.0
		nm.offset_bottom = -10.0
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIStyle.style_label(nm, 14, Color(1.0, 1.0, 1.0, 0.30), 600, 0)
		nm.text = "空"
		panel.add_child(nm)
		var uses := Label.new()
		uses.anchor_left = 1.0
		uses.anchor_right = 1.0
		uses.anchor_top = 1.0
		uses.anchor_bottom = 1.0
		uses.offset_left = -40.0
		uses.offset_top = -22.0
		uses.offset_right = -6.0
		uses.offset_bottom = -4.0
		uses.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		uses.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIStyle.style_label(uses, 12, Color("f0d99a"), 600, 0)
		panel.add_child(uses)
		_hotbar_panels.append(panel)
		_hotbar_names.append(nm)
		_hotbar_uses.append(uses)


func _build_backpack(root: Control) -> void:
	_backpack_ui = BackpackUI.new()
	_backpack_ui.name = "BackpackUI"
	root.add_child(_backpack_ui)
	_backpack_ui.close_requested.connect(func() -> void: _set_backpack_open(false))
	_backpack_ui.inventory_changed.connect(func() -> void: _refresh_hotbar())
	_backpack_ui.drop_requested.connect(_on_backpack_drop)


func _build_pause_overlay(root: Control) -> void:
	_pause_overlay = Control.new()
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.visible = false
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_pause_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.07, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.flat_box(Color(0.07, 0.12, 0.18, 0.97), 16, Color(0.78, 0.64, 0.38, 0.65), 1, 40, 30))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(v)
	var title := Label.new()
	UIStyle.style_label(title, 34, Color("ffffff"), 700, 2)
	title.text = "已 暂 停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var sub := Label.new()
	UIStyle.style_label(sub, 15, Color("a9c4de"), 500, 0)
	sub.text = "67 餐厅 · 用餐进行中"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 10.0)
	v.add_child(gap)
	var resume_btn := _primary_button("继续用餐")
	resume_btn.pressed.connect(_on_resume_pressed)
	v.add_child(resume_btn)
	var back_btn := _ghost_button("返回主界面")
	back_btn.pressed.connect(_on_exit_pressed)
	v.add_child(back_btn)


func _build_win_overlay(root: Control) -> void:
	_win_overlay = Control.new()
	_win_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_win_overlay.visible = false
	_win_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_win_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.08, 0.66)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_win_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_win_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.flat_box(Color(0.07, 0.12, 0.18, 0.97), 16, Color(0.90, 0.76, 0.44, 0.75), 1, 48, 34))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(v)
	_end_badge = Label.new()
	UIStyle.style_label(_end_badge, 14, Color("f0d99a"), 700, 4)
	_end_badge.text = "6 7 餐 厅  ·  用 餐 结 算"
	_end_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_end_badge)
	_end_title = Label.new()
	UIStyle.style_label(_end_title, 52, Color("ffffff"), 800, 6)
	_end_title.text = "游 戏 胜 利"
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_end_title)
	var line := UIStyle.hline(Color(0.9, 0.78, 0.48, 0.35), 1)
	v.add_child(line)
	_win_stats = Label.new()
	UIStyle.style_label(_win_stats, 18, Color("e6eef6"), 500, 0)
	_win_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_win_stats.custom_minimum_size = Vector2(540.0, 0.0)
	v.add_child(_win_stats)
	var line2 := UIStyle.hline(Color(0.9, 0.78, 0.48, 0.2), 1)
	v.add_child(line2)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 6.0)
	v.add_child(gap)
	var again_btn := _primary_button("再来一局")
	again_btn.pressed.connect(_on_restart_pressed)
	v.add_child(again_btn)
	var back_btn := _ghost_button("返回主界面")
	back_btn.pressed.connect(_on_exit_pressed)
	v.add_child(back_btn)


func _primary_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240.0, 48.0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UIStyle.font(700, 2))
	b.add_theme_font_size_override("font_size", 18)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, Color("ffffff"))
	b.add_theme_stylebox_override("normal", UIStyle.flat_box(UIStyle.BLUE, 8, Color(0, 0, 0, 0), 0, 20, 10))
	b.add_theme_stylebox_override("hover", UIStyle.flat_box(UIStyle.BLUE_HOVER, 8, Color(0, 0, 0, 0), 0, 20, 10))
	b.add_theme_stylebox_override("pressed", UIStyle.flat_box(UIStyle.BLUE_DEEP, 8, Color(0, 0, 0, 0), 0, 20, 10))
	b.add_theme_stylebox_override("focus", UIStyle.flat_box(Color(0, 0, 0, 0), 8, Color(0, 0, 0, 0), 0, 20, 10))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


func _ghost_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(240.0, 44.0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UIStyle.font(600, 1))
	b.add_theme_font_size_override("font_size", 16)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, Color(0.88, 0.93, 0.98))
	b.add_theme_stylebox_override("normal", UIStyle.flat_box(Color(1, 1, 1, 0.06), 8, Color(1, 1, 1, 0.22), 1, 20, 9))
	b.add_theme_stylebox_override("hover", UIStyle.flat_box(Color(1, 1, 1, 0.12), 8, Color(1, 1, 1, 0.32), 1, 20, 9))
	b.add_theme_stylebox_override("pressed", UIStyle.flat_box(Color(1, 1, 1, 0.18), 8, Color(1, 1, 1, 0.36), 1, 20, 9))
	b.add_theme_stylebox_override("focus", UIStyle.flat_box(Color(0, 0, 0, 0), 8, Color(0, 0, 0, 0), 0, 20, 9))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


func _toast(text: String, seconds: float = 1.8) -> void:
	_toast_label.text = text
	_toast_time = seconds
	_toast_total = seconds


func _show_dialog(text: String, seconds: float = 4.5) -> void:
	_dialog_label.text = text
	_dialog_time = seconds
	_dialog_total = seconds
	_dialog_wrap.visible = true


func _update_toast(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		var fade := clampf(_toast_time / 0.35, 0.0, 1.0) * clampf((_toast_total - _toast_time) / 0.12, 0.0, 1.0)
		_toast_panel.modulate.a = fade
	else:
		_toast_panel.modulate.a = 0.0


func _update_dialog(delta: float) -> void:
	if _dialog_time > 0.0:
		_dialog_time -= delta
		if _dialog_time <= 0.0:
			_dialog_wrap.visible = false


func _on_resume_pressed() -> void:
	_set_paused(false)


func _on_exit_pressed() -> void:
	exit_requested.emit()


func _on_restart_pressed() -> void:
	restart_requested.emit()


# ---------------------------------------------------------------- 调试与截图探针

func debug_mouse_look(dx: float, dy: float) -> float:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var before := player.yaw
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(dx, dy)
	Input.parse_input_event(ev)
	await get_tree().process_frame
	return player.yaw - before


func debug_teleport(pos: Vector3, yaw_deg: float, pitch_deg: float) -> void:
	player.teleport(pos, yaw_deg, pitch_deg)


func debug_face_hall() -> void:
	player.teleport(Vector3(4.4, 0.0, 4.45), 3.0, -4.0)


func debug_face_reception() -> void:
	player.teleport(Vector3(5.0, 0.0, -1.95), -3.5, -15.0)


func debug_face_sign() -> void:
	player.teleport(Vector3(1.2, 0.0, 5.3), -52.0, 1.5)


func debug_face_seat() -> void:
	player.teleport(room.stand_point(_assigned_idx), 0.0, -26.0)


func debug_face_corner() -> void:
	## v0.9.1: 站到餐区 A 西北内墙角斜看, 检查墙角立柱是否完全包住墙体交接.
	player.teleport(Vector3(-12.55, 0.0, -11.25), 45.0, 2.0)


func debug_set_hunger(value: float) -> void:
	_hunger = clampf(value, 0.0, ActorTuning.HUNGER_MAX)


func debug_diner_hatreds() -> Array:
	var out: Array = []
	for d in _diner_actors():
		if is_instance_valid(d) and not d.dead:
			out.append(snappedf(d.hatred, 0.1))
	return out


func debug_diner_staff_alerts() -> Array:
	var out: Array = []
	for d in _diner_actors():
		if is_instance_valid(d) and not d.dead:
			out.append(snappedf(d.staff_alert, 0.1))
	return out


func debug_diner_hungers() -> Array:
	var out: Array = []
	for d in _diner_actors():
		if is_instance_valid(d) and not d.dead:
			out.append(snappedf(d.hunger, 0.1))
	return out


func debug_diner_wasting_count() -> int:
	var n := 0
	for d in _diner_actors():
		if is_instance_valid(d) and not d.dead and d.is_wasting():
			n += 1
	return n


func debug_target_kind() -> String:
	return str(_current_target.get("kind", "none"))


func debug_do_checkin() -> void:
	player.teleport(Vector3(5.0, 0.0, -2.3), -3.5, -15.0)
	_do_checkin()


func debug_sit() -> void:
	_do_sit("west")


func debug_sit_side(side: String) -> void:
	_do_sit(side)


func debug_waiter_ready() -> bool:
	var st := _waiter_a.current_state()
	return st == "placing" or st == "waiting" or _dishes.size() > 0


func debug_finish_serving() -> void:
	_waiter_a.cancel_all()
	_waiter_a.wait_for_seat = false
	for entry in PLAYER_DISHES:
		var slot := int(entry["slot"])
		var exists := false
		for d in _dishes:
			if int(d.get_meta("slot", -1)) == slot:
				exists = true
		if exists:
			continue
		var dish := DishMesh.make(str(entry["kind"]))
		dish.set_meta("slot", slot)
		room.dishes_root.add_child(dish)
		dish.global_position = room.slot_position(_assigned_idx, slot)
		_served_slots[slot] = true
		_dishes.append(dish)
	if _all_served():
		room.set_sign("菜已上齐", "可到前台结账")
	_update_objective()


func debug_aim_first_dish() -> void:
	for d in _dishes:
		var dish: DishMesh = d
		if is_instance_valid(dish) and dish.bites > 0:
			player.aim_at_point(dish.global_position + Vector3(0.0, 0.10, 0.0))
			return


func debug_pack_first_dish() -> void:
	## v0.11.0: 食物禁止 F 打包, 探针调用不再改变桌面状态, 只提示只能按 E 吃.
	_toast("食物不能打包，对准菜品按 E 吃掉", 1.6)


func debug_meal_time_left() -> float:
	return _meal_left


func debug_set_meal_time_left(seconds: float) -> void:
	_meal_left = maxf(0.0, seconds)


func debug_overdue_count() -> int:
	var n := 0
	for a in _actors:
		if is_instance_valid(a) and a is NpcActor and (a as NpcActor).overdue:
			n += 1
	return n


func debug_eat_all() -> void:
	for d in _dishes.duplicate():
		var dish: DishMesh = d
		if not is_instance_valid(dish):
			continue
		var guard := 0
		while dish.bites > 0 and guard < 12:
			guard += 1
			# 探针/自测专用: 每口前清空饱食, 避免溢出扣血干扰后续流程
			_hunger = 0.0
			_apply_bite(dish)


func debug_stand() -> void:
	_stand_from_seat()


func debug_exit() -> void:
	if _seated:
		_stand_from_seat()
	player.teleport(Vector3(RestaurantRoom.DOOR_CENTER.x, 0.0, RestaurantRoom.EXIT_Z + 0.15), 0.0, -4.0)
	_win()


func debug_open_bag(open: bool) -> void:
	_set_backpack_open(open)


func debug_do_checkout() -> void:
	_do_checkout()


func debug_manager_alert() -> float:
	return _manager_alert


func debug_packed_detected() -> bool:
	return _packed_detected


func debug_hotbar_item_id() -> String:
	if inventory == null:
		return ""
	var inst = inventory.get_slot(_hotbar_select)
	if inst == null:
		return ""
	return str(inst.get("id", ""))


func debug_inventory_count() -> int:
	if inventory == null:
		return 0
	return inventory.item_count()


func debug_served_count() -> int:
	return _served_slots.size()


func debug_eaten_count() -> int:
	return _eaten_count


func debug_stage() -> int:
	return int(_stage)


# ---------------------------------------------------------------- v0.6 调试接口

func debug_hp() -> float:
	return _hp


func debug_hunger() -> float:
	return _hunger


func debug_stamina() -> float:
	return _stamina


func debug_is_crouching() -> bool:
	return _crouching


func debug_is_sprinting() -> bool:
	return _sprinting


func debug_actor_count() -> int:
	return _actors.size()


func debug_force_mode(mode: String) -> void:
	## 探针用: 没有真实键盘时强制 隐匿 / 急迫 状态.
	_debug_force_crouch = mode == "crouch"
	_debug_force_urgent = mode == "urgent"


func debug_freeze_actors(on: bool) -> void:
	for a in _actors:
		if is_instance_valid(a):
			a.set_process(not on)


func debug_face_guard_behind() -> bool:
	## 探针用: 把玩家放到大门警卫背后 1.15m 并对准其躯干 (按隐匿视高瞄准).
	if _guards.is_empty():
		return false
	var guard: GuardActor = _gate_guard if (_gate_guard != null and is_instance_valid(_gate_guard)) else _guards[0]
	var fwd := guard.forward_flat()
	var pos := guard.global_position - fwd * 1.15
	pos.y = 0.0
	var cam := pos + Vector3(0.0, ActorTuning.EYE_CROUCH, 0.0)
	var dir := (guard.aim_center() - cam).normalized()
	var yaw := atan2(-dir.x, -dir.z)
	var pitch := asin(clampf(dir.y, -1.0, 1.0))
	player.teleport(pos, rad_to_deg(yaw), rad_to_deg(pitch))
	return true


func debug_steal_free() -> bool:
	## 探针用: 大门警卫身后 1.15m 的站位是否暂时没有其他员工能看见 (巡逻警卫走开后返回 true).
	if _guards.is_empty():
		return false
	var gate: GuardActor = _guards[0]
	var pos := gate.global_position - gate.forward_flat() * 1.15
	pos.y = 0.0
	for s in _staff():
		if not is_instance_valid(s) or s == gate:
			continue
		if _can_see(s, pos):
			return false
	return true


func debug_begin_steal_current() -> bool:
	if _current_target.is_empty() or str(_current_target.get("kind", "")) != "steal":
		return false
	_begin_steal(_current_target["npc"])
	return _steal_target != null


func debug_steal_progress() -> float:
	if _steal_target == null:
		return -1.0
	return _steal_t / ActorTuning.STEAL_TIME


func debug_shadow_prompt() -> String:
	return str(_current_target.get("prompt", ""))


func debug_guard_alerts() -> Array:
	var out: Array = []
	for g in _guards:
		if is_instance_valid(g):
			out.append(g.alert)
	return out


func debug_door_locked() -> bool:
	return room != null and room.door_locked


func debug_door_broken() -> bool:
	return room != null and room.door_broken


func debug_door_hp() -> float:
	return room.door_hp if room != null else 0.0


func debug_ram_door() -> void:
	_do_ram_door()


func debug_face_locked_door() -> void:
	## 探针用: 站到殿堂内正对上锁的大门 (距离约 2.4m), 水平视角略低一点好看清门锁与提示.
	player.teleport(Vector3(RestaurantRoom.DOOR_CENTER.x, 0.0, 3.40), 180.0, -2.0)


func debug_plate_active() -> bool:
	for p in _plate_projectiles:
		if is_instance_valid(p) and p.active and not p._resolved:
			return true
	return false


func debug_plate_count() -> int:
	return _plate_projectiles.size()


func debug_prepare_throw_shot() -> bool:
	## 探针用: 把服务员 A 放到殿堂东侧并拉到二档警戒, 玩家站在殿堂中正对服务员, 等服务端蓄力扔盘.
	if _waiter_a == null:
		return false
	_waiter_a.set_process(true)
	_waiter_a.global_position = Vector3(8.2, 0.0, 2.8)
	_waiter_a.rotation.y = deg_to_rad(-90.0)
	_waiter_a._alert_mode = false
	_waiter_a._throwing = false
	_waiter_a._throw_t = 0.0
	_waiter_a._throw_cd = 0.0
	_waiter_a._state = "idle"
	_waiter_a.charge_kind = ""
	_waiter_a.alert = ActorTuning.ALERT_TIER2 + 6.0
	_waiter_a.alert_idle = 90.0
	_waiter_a.alert_tier = 2
	player.teleport(Vector3(4.6, 0.0, 2.8), -90.0, -2.0)
	return true


# ---------------------------------------------------------------- v0.9 调试接口

func debug_reset_alert() -> void:
	## 探针用: 清空全部员工的警戒 / 堵门 / 执勤 / 蓄力状态, 方便继续拍下一张截图.
	for s in _staff():
		if not is_instance_valid(s):
			continue
		s.alert = 0.0
		s.alert_tier = 0
		s.alert_idle = 0.0
		s.charge_kind = ""
		if s is GuardActor:
			s.clear_block_duty()
			s.cancel_door_duty()
			s.debug_force_state("idle", 0.0)
		elif s is WaiterActor:
			s._alert_mode = false
			s._throwing = false
			s._throw_t = 0.0
	_hall_alarm = false
	_loiter_t = 0.0
	_loiter_warned = false
	_restricted_inside = false
	_restricted_cd = 0.0
	_steal_target = null
	_steal_t = 0.0
	_manager_alert = 0.0
	_no_eat_t = 0.0
	_no_eat_warned = false
	_dog_escape_t = 0.0
	_dog_overdue_queue.clear()
	_manager_lock_npc = null
	_manager_lock_player = false
	_debug_hold_boss = false
	# v0.10.0: 探针复位时一并让两位首领回到值守岗位, 避免撞门探针触发狗警卫后追杀到后续截图流程
	if _dog_boss != null and is_instance_valid(_dog_boss):
		_dog_boss.engaged = false
		_dog_boss.alert = 0.0
		_dog_boss.alert_tier = 0
		_dog_boss.alert_idle = 0.0
		_dog_boss.stun_timer = 0.0
		_dog_boss.charge_kind = ""
		if _dog_boss.form != Villains.GUARD_FORM_HUMAN:
			_dog_boss.form = Villains.GUARD_FORM_HUMAN
			_dog_boss.model.set_form(Villains.GUARD_FORM_HUMAN)
		_dog_boss._state = "chase"
		_dog_boss._phase_t = 0.0
		_dog_boss._shoot_cd = 0.0
		_dog_boss._melee_cd = 0.0
		_dog_boss._bite_cd = 0.0
		_dog_boss.model.position = Vector3.ZERO
		_dog_boss.global_position = BossGuardActor.HOME_POS
		_dog_boss.rotation_degrees.y = BossGuardActor.HOME_YAW
	if _manager_boss != null and is_instance_valid(_manager_boss):
		_manager_boss.engaged = false
		_manager_boss.phase = 0
		_manager_boss._announced1 = false
		_manager_boss._announced2 = false
		_manager_boss._feed_cd = 0.0
		_manager_boss._slam_cd = 0.0
		_manager_boss._slam_t = 0.0
		_manager_boss._slam_active = false
		_manager_boss.charge_kind = ""
		_manager_boss.stun_timer = 0.0
		_manager_boss.model.position = Vector3.ZERO
		_manager_boss.global_position = ManagerActor.HOME_POS
		_manager_boss.rotation_degrees.y = ManagerActor.HOME_YAW
	_hide_charge()


func debug_ask_open() -> void:
	_ask_gate_open()


func debug_gate_duty_active() -> bool:
	return _gate_guard != null and is_instance_valid(_gate_guard) and _gate_guard.is_on_door_duty()


func debug_face_gate_guard() -> void:
	## 探针用: 玩家站到大门警卫正前方约 2.2m 并看向他.
	if _gate_guard == null or not is_instance_valid(_gate_guard):
		return
	var gp := _gate_guard.global_position
	var pos := gp + Vector3(0.0, 0.0, -2.2)
	pos.y = 0.0
	var cam := pos + Vector3(0.0, 1.62, 0.0)
	var dir := (_gate_guard.aim_center() - cam).normalized()
	var yaw := atan2(-dir.x, -dir.z)
	var pitch := asin(clampf(dir.y, -1.0, 1.0))
	player.teleport(pos, rad_to_deg(yaw), rad_to_deg(pitch))


func debug_face_secret_door(id: String) -> void:
	## 探针用: 站到西/东暗门南侧 (餐区一侧) 1.6m 面向暗门.
	var c := room.secret_door_center(id)
	var pos := Vector3(c.x, 0.0, c.z - 1.6)
	var cam := pos + Vector3(0.0, 1.62, 0.0)
	var dir := (Vector3(c.x, 1.1, c.z) - cam).normalized()
	var yaw := atan2(-dir.x, -dir.z)
	var pitch := asin(clampf(dir.y, -1.0, 1.0))
	player.teleport(pos, rad_to_deg(yaw), rad_to_deg(pitch))


func debug_give_item(id: String) -> bool:
	## 探针用: 往快捷栏/背包塞一件道具.
	if inventory == null:
		return false
	var inst := Items.make_instance(id)
	if inst.is_empty():
		return false
	var slot := -1
	for i in range(Inventory.HOTBAR_SIZE, Inventory.TOTAL_SIZE):
		if inventory.get_slot(i) == null:
			slot = i
			break
	if slot < 0:
		slot = inventory.first_empty_hotbar()
	if slot < 0:
		return false
	inventory.set_slot(slot, inst)
	_after_inventory_change()
	return true


func debug_secret_locked(id: String) -> bool:
	return room != null and room.secret_door_locked(id)


func debug_secret_broken(id: String) -> bool:
	return room != null and room.secret_door_broken(id)


# ---------------------------------------------------------------- v0.10.0 首领调试接口

func debug_prepare_boss_dog_shot(force_dog: bool = false) -> bool:
	## 探针用: 把狗警卫放到殿堂东侧面向玩家, 拉高警戒开始举枪或狗形态冲刺.
	if _dog_boss == null or not is_instance_valid(_dog_boss):
		return false
	debug_reset_alert()
	_dog_boss.set_process(true)
	_dog_boss.global_position = Vector3(9.4, 0.0, 2.6)
	_dog_boss.rotation.y = deg_to_rad(90.0)
	_debug_hold_boss = true
	_dog_boss.engaged = true
	_dog_boss.set_player_target()
	_dog_boss.alert = 78.0
	_dog_boss.alert_tier = 2
	_dog_boss.alert_idle = 90.0
	_dog_boss._state = "chase"
	_dog_boss._phase_t = 0.0
	_dog_boss._shoot_cd = 0.0
	_dog_boss._melee_cd = 1.2
	_dog_boss._bite_cd = 0.0
	_dog_boss.charge_kind = ""
	if force_dog:
		_dog_boss.debug_set_hp(ActorTuning.DOG_BOSS_DOG_HP_THRESHOLD - 10.0)
		_dog_boss.force_dog_form()
		_dog_boss.alert = 95.0
	player.teleport(Vector3(5.0, 0.0, 2.6), -90.0, -2.0)
	return true


func debug_boss_dog_charging() -> bool:
	return _dog_boss != null and is_instance_valid(_dog_boss) and _dog_boss.charge_kind == "shoot"


func debug_boss_dog_form() -> String:
	if _dog_boss == null or not is_instance_valid(_dog_boss):
		return ""
	return _dog_boss.form


func debug_boss_dog_hp() -> float:
	if _dog_boss == null or not is_instance_valid(_dog_boss):
		return 0.0
	return _dog_boss.hp


func debug_boss_dog_pos() -> Vector3:
	if _dog_boss == null or not is_instance_valid(_dog_boss):
		return Vector3.ZERO
	return _dog_boss.global_position


func debug_prepare_manager_shot() -> bool:
	## 探针用: 店长进入二阶段并立即在玩家原位置头顶展开压击, 玩家退后看蓄力环.
	if _manager_boss == null or not is_instance_valid(_manager_boss):
		return false
	debug_reset_alert()
	_manager_boss.set_process(true)
	_manager_boss.global_position = Vector3(8.2, 0.0, 2.8)
	_manager_boss.rotation.y = deg_to_rad(-90.0)
	_manager_alert = 80.0
	_debug_hold_boss = true
	_manager_boss.alert = 80.0
	_manager_boss.alert_tier = 2
	_manager_boss.alert_idle = 90.0
	_manager_boss.engage_phase(2)
	_manager_boss.lock_to_player()
	_manager_lock_player = true
	_manager_lock_npc = null
	_no_eat_t = ActorTuning.MANAGER_PHASE2_LOCK_GRACE
	_manager_boss._slam_cd = 99.0
	_manager_boss._slam_active = false
	player.teleport(Vector3(8.2, 0.0, 2.8), -90.0, -2.0)
	_manager_boss.debug_force_slam()
	player.teleport(Vector3(4.8, 0.0, 2.8), -90.0, 14.0)
	return _manager_boss.debug_slam_active()


func debug_manager_phase() -> int:
	return _manager_boss.phase if (_manager_boss != null and is_instance_valid(_manager_boss)) else 0


func debug_manager_hp() -> float:
	if _manager_boss == null or not is_instance_valid(_manager_boss):
		return 0.0
	return _manager_boss.hp


func debug_manager_slam_active() -> bool:
	return _manager_boss != null and is_instance_valid(_manager_boss) and _manager_boss.debug_slam_active()


func debug_slam_point() -> Vector3:
	if _manager_boss == null or not is_instance_valid(_manager_boss):
		return Vector3.ZERO
	return Vector3(_manager_boss.global_position.x, 0.0, _manager_boss.global_position.z)


func debug_player_stun() -> float:
	return _stun_timer


func debug_force_boss_dog_hp(value: float) -> void:
	if _dog_boss != null and is_instance_valid(_dog_boss):
		_dog_boss.debug_set_hp(value)


func debug_force_manager_hp(value: float) -> void:
	if _manager_boss != null and is_instance_valid(_manager_boss):
		_manager_boss.hp = clampf(value, 1.0, _manager_boss.max_hp)


func debug_force_boss_dog_engage() -> void:
	_provoke_dog_boss(ActorTuning.DOG_BOSS_ENGAGE_ALERT)


func debug_force_manager_phase(p: int) -> void:
	if _manager_boss != null and is_instance_valid(_manager_boss):
		_manager_boss.engage_phase(p)


func debug_boss_dog_ammo() -> int:
	if _dog_boss == null or not is_instance_valid(_dog_boss):
		return -1
	return _dog_boss.debug_ammo()


func debug_eat_active() -> bool:
	return _eat_active


func debug_eat_progress() -> float:
	if not _eat_active:
		return -1.0
	return _eat_t / maxf(_eat_duration, 0.01)


func debug_begin_eat_first() -> bool:
	if not _seated or _eat_active:
		return false
	for d in _dishes:
		var dish: DishMesh = d
		if is_instance_valid(dish) and dish.bites > 0:
			_begin_eat_dish(dish)
			return _eat_active
	return false


func debug_prepare_pounce_shot() -> bool:
	## 探针用: 冻结全部角色, 只恢复一名巡逻警卫并拉到二档, 玩家站在 3m 外等他蓄力扑倒.
	if _guards.size() < 2:
		return false
	debug_reset_alert()
	for a in _actors:
		if is_instance_valid(a):
			a.set_process(false)
	player.teleport(Vector3(5.0, 0.0, 2.4), 0.0, -4.0)
	var guard: GuardActor = null
	for g in _guards:
		if g != _gate_guard and is_instance_valid(g):
			guard = g
			break
	if guard == null:
		return false
	guard.set_process(true)
	guard.global_position = Vector3(5.0, 0.0, 0.2)
	guard.alert = ActorTuning.GUARD_POUNCE_SWARM_ALERT
	guard.alert_tier = 2
	guard.alert_idle = 90.0
	guard.debug_force_state("chase", 0.0)
	for g in _guards:
		if is_instance_valid(g) and g != guard:
			g.alert = 20.0
			g.alert_tier = 0
	return true


func debug_pinned() -> bool:
	return _pinned_timer > 0.0


func debug_gate_hp() -> float:
	if _gate_guard == null or not is_instance_valid(_gate_guard):
		return 0.0
	return _gate_guard.hp


func debug_door_ram_cd() -> float:
	return _ram_cd


func debug_guard_count() -> int:
	return _guards.size()


func debug_diner_count() -> int:
	return _diners.size()


func debug_waiter_count() -> int:
	return _waiters.size()


func debug_gate_guard_alert() -> float:
	if _gate_guard == null or not is_instance_valid(_gate_guard):
		return 0.0
	return _gate_guard.alert


func debug_set_zone_rules(enabled: bool) -> void:
	## 探针用: 临时关闭区域警戒规则, 避免截图流程里被警卫围殴.
	_debug_zone_rules = enabled


func debug_interact_current() -> void:
	if not _current_target.is_empty():
		_do_interact(_current_target)


func debug_isolate_gate_for_steal() -> bool:
	## 探针用: 把其他员工全部挪到远处并清警戒, 只留大门警卫原地站岗, 方便稳定演示偷窃.
	if _gate_guard == null or not is_instance_valid(_gate_guard):
		return false
	debug_reset_alert()
	for s in _staff():
		if not is_instance_valid(s) or s == _gate_guard:
			continue
		s.global_position = Vector3(-6.0, 0.0, -12.3)
		s.alert = 0.0
		s.alert_tier = 0
	_gate_guard.global_position = Vector3(8.6, 0.0, 4.8)
	_gate_guard.rotation.y = 0.0
	_gate_guard.alert = 0.0
	_gate_guard.alert_tier = 0
	_gate_guard.set_process(true)
	_loiter_t = 0.0
	return true