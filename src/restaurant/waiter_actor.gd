class_name WaiterActor
extends NpcActor

## 上菜服务员: 与玩家同模, 穿服务员制服. 在出餐口和指定餐桌之间按固定过道路线往返:
## 端起菜品 -> 沿过道走到桌北侧 -> 把盘子摆到桌上的摆位 -> 原路返回出餐口.
## 玩家桌的第一道菜会先端着在桌边等, 等玩家落座 (release_hold) 再摆上桌.
## v0.6.0: 警戒一档停止上菜并跟着监督玩家, 二档靠近后蓄力强行喂饭; v0.8.0 二档改为蓄力投掷餐盘,
## 一档监督会按玩家走向提前抢位阻拦, 二档投掷会按玩家速度预判落点并保持投掷距离.

signal placed(table_idx: int, slot: int, kind: String, dish: DishMesh)
signal throw_plate(thrower: NpcActor, from_pos: Vector3, target_pos: Vector3, flight_time: float, damage: float, stun: float, knock: float)

const SPEED := 1.9
const HAND_LOCAL := Vector3(0.0, 1.30, 0.47)

var room: RestaurantRoom
var home_pos := RestaurantRoom.PICKUP_A
var wait_for_seat := false
var dish_glow := true
var throws_done := 0

var _queue: Array = []
var _state := "idle"
var _active: Dictionary = {}
var _path: Array = []
var _path_i := 0
var _timer := 0.0
var _carried: DishMesh
var _returning := false
var _place_from := Vector3.ZERO
var _place_to := Vector3.ZERO
var _place_t := 0.0
var _place_dur := 0.5
var _bob_t := 900.0
var _table_idx := -1
var _slot := 0
var _kind := ""

# 警戒行为
var _alert_mode := false
var _saved_state := "idle"
var _throwing := false
var _throw_t := 0.0
var _throw_cd := 0.0
var _was_conflict := false


func alert_gain_scale() -> float:
	## v0.13.0: 降低服务员常规警戒提升速度.
	return ActorTuning.WAITER_ALERT_GAIN_SCALE


func tier2_value() -> float:
	## v0.13.0: 提高服务员二阶段门槛.
	return ActorTuning.WAITER_TIER2_ALERT


func setup(p_room: RestaurantRoom, start_pos: Vector3 = RestaurantRoom.PICKUP) -> void:
	room = p_room
	home_pos = start_pos
	display_label = "服务员"
	max_hp = ActorTuning.NPC_MAX_HP
	hp = max_hp
	global_position = start_pos
	rotation.y = 0.0
	model = CharacterModel.new()
	model.name = "Model"
	add_child(model)
	model.set_look(DinerLooks.WAITER_LOOK)
	model.set_pose("carry_idle")


func deliver(table_idx: int, slot: int, kind: String) -> void:
	_queue.append({"table": table_idx, "slot": slot, "kind": kind})
	if _state == "idle" and not _alert_mode:
		_start_next()


func release_hold() -> void:
	wait_for_seat = false
	if _state == "waiting":
		_begin_placing()


func is_idle() -> bool:
	return _state == "idle"


func is_alert_mode() -> bool:
	return _alert_mode


func current_state() -> String:
	return _state


func cancel_all() -> void:
	_queue.clear()
	if _carried != null:
		_carried.queue_free()
		_carried = null
	_active = {}
	_returning = false
	_alert_mode = false
	_throwing = false
	_throw_t = 0.0
	_throw_cd = 0.0
	charge_kind = ""
	_state = "idle"
	global_position = home_pos
	rotation.y = 0.0
	model.position.y = 0.0
	model.set_pose("carry_idle")


func charge_progress() -> float:
	if charge_kind == "throw":
		return clampf(_throw_t / ActorTuning.WAITER_THROW_WINDUP, 0.0, 1.0)
	return -1.0


func _process(delta: float) -> void:
	super._process(delta)
	if model == null:
		return
	if dead:
		return
	if conflict_busy:
		_was_conflict = true
		_throwing = false
		_throw_t = 0.0
		charge_kind = ""
		model.position.y = 0.0
		return
	if retaliating:
		return
	if _was_conflict:
		_was_conflict = false
		if _state == "walking":
			_build_path_to_table()
		elif _state == "returning":
			_path = room.route_from_table(_table_idx)
			_path_i = 0
	if _throw_cd > 0.0:
		_throw_cd = maxf(0.0, _throw_cd - delta)
	_sync_alert_mode()
	if stun_timer > 0.0:
		_throwing = false
		_throw_t = 0.0
		charge_kind = ""
		return
	if _alert_mode:
		_process_alert(delta)
		return
	_bob_t += delta
	if _state == "waiting" or _state == "pausing":
		_rest_pose()
	match _state:
		"idle":
			_rest_pose()
			if not _queue.is_empty():
				_start_next()
		"walking":
			_walk(delta, false)
		"returning":
			_walk(delta, true)
		"waiting":
			if not wait_for_seat:
				_begin_placing()
		"placing":
			_place_t += delta / _place_dur
			_update_place(minf(_place_t, 1.0))
			if _place_t >= 1.0:
				_finish_placing()
		"pausing":
			_timer -= delta
			if _timer <= 0.0:
				_start_next()


func _sync_alert_mode() -> void:
	var want := alert_tier >= 1 and not dead
	if want and not _alert_mode:
		_alert_mode = true
		_saved_state = _state
		_state = "alerted"
		_throwing = false
		_throw_t = 0.0
		charge_kind = ""
		_rest_pose()
	elif not want and _alert_mode:
		_alert_mode = false
		_leave_alert_mode()


func _rest_pose() -> void:
	model.set_pose("carry_idle" if _carried != null else "idle")


func _leave_alert_mode() -> void:
	charge_kind = ""
	_throwing = false
	_throw_t = 0.0
	model.position.y = 0.0
	match _saved_state:
		"walking":
			_path = room.route_to_table(_table_idx)
			_path_i = 0
			_state = "walking"
		"returning":
			_path = room.route_from_table(_table_idx)
			_path_i = 0
			_returning = true
			_state = "returning"
		"placing":
			_begin_placing()
		"waiting":
			_state = "waiting"
		"pausing":
			_state = "pausing"
		_:
			_state = "idle"
	_rest_pose()


func _process_alert(delta: float) -> void:
	var target := player_ref
	if target == null:
		return
	var flat := target.global_position - global_position
	flat.y = 0.0
	var dist := flat.length()
	var dir := flat / maxf(dist, 0.001)
	if dist > 0.05:
		rotation.y = atan2(dir.x, dir.z)
	if alert_tier >= 2:
		_process_throw(delta, dist, dir)
		return
	# 一档: 保持一段距离监督, 太近会后退, 玩家走远才远远跟上
	_throwing = false
	_throw_t = 0.0
	charge_kind = ""
	if dist < ActorTuning.WAITER_SUPERVISE_NEAR:
		nav_step(global_position - dir * 2.0 + Vector3(0.0, global_position.y, 0.0), ActorTuning.WAITER_ALERT_SPEED, delta)
		model.set_pose("carry" if _carried != null else "run")
		return
	if dist > ActorTuning.WAITER_SUPERVISE_FAR:
		var goal := path_block_point(ActorTuning.WAITER_ALERT_SPEED, ActorTuning.WAITER_SUPERVISE_LEAD)
		var gd := goal - global_position
		gd.y = 0.0
		var gdist := gd.length()
		if gdist > 0.15:
			nav_step(goal, ActorTuning.WAITER_ALERT_SPEED, delta)
			model.set_pose("carry" if _carried != null else "run")
			return
	model.position.y = 0.0
	_rest_pose()


func _process_throw(delta: float, dist: float, dir: Vector3) -> void:
	## 二档: 保持投掷距离, 蓄力后朝预判落点扔出餐盘.
	if _throw_cd > 0.0:
		_throwing = false
		_throw_t = 0.0
		charge_kind = ""
		model.position.y = 0.0
		if dist < ActorTuning.WAITER_THROW_RANGE_MIN:
			# 被贴脸时沿寻路后撤拉开距离
			nav_step(global_position - dir * 2.4 + Vector3(0.0, global_position.y, 0.0), ActorTuning.WAITER_ALERT_SPEED, delta)
			model.set_pose("carry" if _carried != null else "run")
		else:
			# 冷却期间侧移卡位, 保持在玩家前路上
			var kp := path_block_point(ActorTuning.WAITER_ALERT_SPEED, 0.4)
			var kd := kp - global_position
			kd.y = 0.0
			if kd.length() > 0.6:
				nav_step(kp, ActorTuning.WAITER_ALERT_SPEED, delta)
				model.set_pose("carry" if _carried != null else "run")
			else:
				_rest_pose()
		return
	if not _throwing:
		charge_kind = ""
		if dist < ActorTuning.WAITER_THROW_RANGE_MIN:
			nav_step(global_position - dir * 2.4 + Vector3(0.0, global_position.y, 0.0), ActorTuning.WAITER_ALERT_SPEED, delta)
			model.set_pose("carry" if _carried != null else "run")
			return
		if dist > ActorTuning.WAITER_THROW_RANGE_MAX:
			var ip := intercept_point(ActorTuning.WAITER_ALERT_SPEED, 1.5)
			var id := ip - global_position
			id.y = 0.0
			if id.length() > 0.2:
				nav_step(ip, ActorTuning.WAITER_ALERT_SPEED, delta)
				model.set_pose("carry" if _carried != null else "run")
			return
		# 进入投掷距离: 站定抬臂蓄力
		_throwing = true
		_throw_t = 0.0
		charge_kind = "throw"
		model.position.y = 0.0
		model.set_pose("raise")
		return
	charge_kind = "throw"
	model.position.y = 0.0
	model.set_pose("raise")
	_throw_t += delta
	if _throw_t >= ActorTuning.WAITER_THROW_WINDUP:
		_throwing = false
		charge_kind = ""
		_throw_t = 0.0
		_throw_cd = ActorTuning.WAITER_THROW_COOLDOWN
		model.set_pose("idle")
		model.play_attack(0.28)
		var flight := clampf(ActorTuning.WAITER_THROW_FLIGHT_BASE + dist * ActorTuning.WAITER_THROW_FLIGHT_PER_M, 0.26, ActorTuning.WAITER_THROW_FLIGHT_MAX)
		var tgt := predict_player_pos(flight * ActorTuning.WAITER_THROW_LEAD)
		tgt.y = 1.05
		var from := global_position + Vector3(0.0, 1.45, 0.0) + forward_flat() * 0.36
		throws_done += 1
		throw_plate.emit(self, from, tgt, flight, ActorTuning.WAITER_THROW_DAMAGE, ActorTuning.WAITER_THROW_STUN, ActorTuning.WAITER_THROW_KNOCK)
		alert = ActorTuning.WAITER_THROW_ALERT_AFTER
		alert_idle = ActorTuning.ALERT_DECAY_DELAY
		alert_tier = _tier_for(alert, alert_tier)


func _alert_walk(dir: Vector3, delta: float) -> void:
	move_step(dir * ActorTuning.WAITER_ALERT_SPEED * delta)
	_bob_t += delta
	model.position.y = 0.0


func _on_hit_react(_from_pos: Vector3, _silent: bool, died: bool) -> void:
	## v0.14.0: 服务员被攻击只触发通用仇恨回击一次, 不因此提升警戒.
	if died:
		return


func _start_next() -> void:
	if _queue.is_empty():
		_state = "idle"
		return
	_active = _queue.pop_front()
	_table_idx = int(_active["table"])
	_slot = int(_active["slot"])
	_kind = str(_active["kind"])
	_carried = DishMesh.make(_kind, dish_glow)
	_carried.position = HAND_LOCAL
	add_child(_carried)
	_returning = false
	model.set_pose("carry")
	_build_path_to_table()


func _build_path_to_table() -> void:
	_path = []
	var pickup_pos := room.pickup_for_table(_table_idx)
	var cur := global_position
	if Vector2(cur.x, cur.z).distance_to(Vector2(pickup_pos.x, pickup_pos.z)) > 0.25:
		_path.append(Vector3(cur.x, 0.0, cur.z))
		_path.append(pickup_pos)
	var route: Array = room.route_to_table(_table_idx)
	for i in route.size():
		if i == 0 and _path.size() > 0:
			continue
		_path.append(route[i])
	_path_i = 0
	_state = "walking"


func _walk(delta: float, returning: bool) -> void:
	if _path_i >= _path.size():
		_on_path_done(returning)
		return
	var target: Vector3 = _path[_path_i]
	var pos := global_position
	var flat := Vector3(target.x, pos.y, target.z)
	var to := flat - pos
	var dist := to.length()
	if dist < 0.07:
		_path_i += 1
		if _path_i >= _path.size():
			_on_path_done(returning)
		return
	var step := minf(SPEED * delta, dist)
	move_step(to / dist * step)
	if absf(to.x) + absf(to.z) > 0.001:
		rotation.y = atan2(to.x, to.z)
	model.position.y = 0.0
	model.set_pose("carry" if _carried != null else "walk")


func _on_path_done(returning: bool) -> void:
	model.position.y = 0.0
	if returning:
		_state = "pausing"
		_timer = 0.45
		_rest_pose()
		return
	# 到达桌北侧的上菜位, 转向桌子
	var p: Vector3 = room.table_pos(_table_idx)
	var to := p - global_position
	rotation.y = atan2(to.x, to.z)
	_path_i = 0
	if wait_for_seat:
		_state = "waiting"
		model.set_pose("carry_idle")
	else:
		_begin_placing()


func _begin_placing() -> void:
	_state = "placing"
	_place_t = 0.0
	model.set_pose("carry_idle")
	_place_to = room.slot_position(_table_idx, _slot)
	if _carried != null:
		_place_from = _carried.global_position
		var parent := _carried.get_parent()
		if parent != null:
			parent.remove_child(_carried)
		room.dishes_root.add_child(_carried)
		_carried.global_position = _place_from
		_carried.rotation = Vector3.ZERO
	else:
		_place_from = global_position + Vector3(0.0, 1.1, 0.3)


func _update_place(t: float) -> void:
	if _carried == null:
		return
	var e := t * t * (3.0 - 2.0 * t)
	var pos := _place_from.lerp(_place_to, e)
	pos.y += 0.12 * sin(PI * t)
	_carried.global_position = pos


func _finish_placing() -> void:
	if _carried != null:
		_carried.global_position = _place_to
		_carried.rotation = Vector3.ZERO
		var dish := _carried
		_carried = null
		placed.emit(_table_idx, _slot, _kind, dish)
	# 原路返回: 沿来时的路线回到对应出餐口
	_path = room.route_from_table(_table_idx)
	_path_i = 0
	_returning = true
	_state = "returning"
	model.set_pose("walk")