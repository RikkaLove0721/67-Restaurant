class_name GuardActor
extends NpcActor

## 餐厅警卫: 复用通模 CharacterModel, 穿警卫套装 (Clothing.GUARD_LOOK), 体型略大于玩家小于狗警卫.
## 普通警卫随机 警棍 或 拳套, 概率携带一把暗门钥匙; 大门警卫固定 电棍, 额外携带大门钥匙, 300 血, 负责走到大门处蓄力上锁与解锁.
## 警戒一档: 追近后先短前摇挥击一次, 之后低概率蓄力扑倒; 警戒二档: 高频蓄力扑倒, 命中硬控玩家, 其他警卫被拉高一拥而上.
## v0.11.0: 取消扣押, 统一改为带前摇, 冲刺与落地后摇的扑倒; 扑倒也能误伤其他 NPC 并引发仇恨.
## 警卫路过会自动拾取地上的违禁物 (武器与钥匙). 所有行为都可被眩晕或离开距离打断.

const WEAPON_BLOCK := {"baton": {"damage": 15.0, "stun": 1.0}, "glove": {"damage": 11.0, "stun": 0.4}, "stun_baton": {"damage": 20.0, "stun": 2.2}}

signal door_duty_done(action: String)

var role := ActorTuning.GUARD_ROLE
var rng: RandomNumberGenerator

var _weapon_damage := 12.0
var _weapon_stun := 0.8
var _waypoints: Array = []
var _wp_i := 0
var _wait_t := 0.0
var _state := "idle"  # idle / patrol / chase / windup / pounce_windup / pounce_dash / pounce_settle / pounce_pin / pounce_recover / duty_walk / duty_charge
var _strike_t := 0.0
var _struck_once := false
# v0.11.0: 一档扑倒概率判定冷却与追击无果计时
var _pounce_roll_cd := 0.0
var _pursuit_t := 0.0
# v0.9.2: 一档刚进入警戒时先停步口头警告, 宽限结束才动手
var _warn_t := 0.0
var _warned := false
var _bob_t := 800.0
var _base_yaw := 0.0
# 扑倒
var _pounce_t := 0.0
var _pounce_cd := 0.0
var _pounce_recover_t := 0.0
var _pounce_dir := Vector3.ZERO
var _pounce_hit := false
var _pounce_hit_npcs: Array = []
var _pin_t := 0.0
# 堵门职责
var _block_duty := false
var _block_timer := 0.0
var _block_point := Vector3.ZERO
# 大门职责: 走到大门处蓄力上锁 / 解锁
var _duty_action := ""
var _duty_phase := ""
var _duty_t := 0.0
# 自动拾取
var _pickup_t := 0.0


func setup(p_role: String, waypoints: Array, p_rng: RandomNumberGenerator) -> void:
	role = p_role
	rng = p_rng
	display_label = "大门警卫" if role == ActorTuning.GUARD_GATE_ROLE else "警卫"
	max_hp = ActorTuning.GUARD_GATE_HP if role == ActorTuning.GUARD_GATE_ROLE else ActorTuning.GUARD_MAX_HP
	hp = max_hp
	_waypoints = waypoints.duplicate()
	model = CharacterModel.new()
	model.name = "Model"
	add_child(model)
	model.set_look(Clothing.GUARD_LOOK)
	model.set_pose("idle")
	var sc := ActorTuning.GUARD_GATE_SCALE if role == ActorTuning.GUARD_GATE_ROLE else ActorTuning.GUARD_SCALE
	scale = Vector3(sc, sc, sc)
	inventory = Inventory.new()
	for inst in Items.guard_loadout(role, rng):
		inventory.add_instance(inst)
	for key_inst in Items.guard_keys(role, rng):
		inventory.add_instance(key_inst)
	var first = inventory.get_slot(0)
	if first != null:
		var wid := str(first.get("id", ""))
		if WEAPON_BLOCK.has(wid):
			_weapon_damage = float(WEAPON_BLOCK[wid]["damage"])
			_weapon_stun = float(WEAPON_BLOCK[wid]["stun"])
	_base_yaw = rotation.y
	_wp_i = 0
	_state = "patrol" if _waypoints.size() > 1 else "idle"


func is_gate_guard() -> bool:
	return role == ActorTuning.GUARD_GATE_ROLE


func tier2_value() -> float:
	## v0.13.0: 警卫二阶段阈值提高, 需要更严重的刺激才会进入二档.
	return ActorTuning.GUARD_TIER2_ALERT


func body_radius() -> float:
	return 0.34 if is_gate_guard() else 0.31


func body_weight() -> float:
	return 1.35 if is_gate_guard() else 1.18


func weapon_damage() -> float:
	return _weapon_damage


func weapon_stun() -> float:
	return _weapon_stun


func is_pinning() -> bool:
	return _state == "pounce_pin"


func is_on_door_duty() -> bool:
	return _duty_action != ""


func order_door_duty(action: String) -> void:
	## 大门警卫专属: 走到大门前蓄力执行 lock / unlock.
	if dead:
		return
	_duty_action = action
	_duty_phase = "walk"
	_duty_t = 0.0
	_state = "duty_walk"
	charge_kind = ""
	_block_duty = false
	_block_timer = 0.0


func assign_block_duty(point: Vector3, seconds: float = ActorTuning.DOOR_RAM_BLOCK_HOLD) -> void:
	## 撞门后去门口堵门, 期间保持至少一档警戒.
	if dead:
		return
	_block_point = point
	_block_timer = seconds
	_block_duty = true
	_warned = true
	_warn_t = 0.0


func clear_block_duty() -> void:
	_block_duty = false
	_block_timer = 0.0


func cancel_door_duty() -> void:
	## 探针或异常中断时取消大门执勤.
	_duty_action = ""
	_duty_phase = ""
	_duty_t = 0.0
	charge_kind = ""


func debug_force_state(state: String, alert_value: float = 0.0) -> void:
	## 仅探针使用: 强制警卫进入指定状态.
	if alert_value > 0.0:
		raise_alert_to(alert_value)
	_state = state
	charge_kind = ""
	_block_duty = false
	_block_timer = 0.0
	_pounce_roll_cd = 0.0
	_pursuit_t = 0.0
	_warn_t = 0.0
	_warned = true


func charge_progress() -> float:
	if _state == "windup":
		return clampf(_strike_t / ActorTuning.GUARD_STRIKE_TIME, 0.0, 1.0)
	if _state == "pounce_windup":
		return clampf(_pounce_t / ActorTuning.GUARD_POUNCE_WINDUP, 0.0, 1.0)
	if _state == "duty_charge":
		return clampf(_duty_t / ActorTuning.DOOR_DUTY_CHARGE_TIME, 0.0, 1.0)
	return -1.0


func _process(delta: float) -> void:
	super._process(delta)
	if model == null or dead:
		return
	if conflict_busy:
		charge_kind = ""
		if _state in ["pounce_windup", "pounce_dash", "pounce_settle", "pounce_pin", "pounce_recover"]:
			_state = "chase"
			_pounce_t = 0.0
			_pounce_recover_t = 0.0
			_pounce_hit = false
			_pin_t = 0.0
		return
	if retaliating:
		return
	# 倒地的大门警卫无法继续履行职责, 主控会据此提示改走撞门
	if stun_timer <= 0.0 and game_ref != null and is_instance_valid(game_ref) and game_ref.has_method("guard_collect_contraband"):
		_pickup_t -= delta
		if _pickup_t <= 0.0:
			_pickup_t = ActorTuning.GUARD_PICKUP_INTERVAL
			game_ref.guard_collect_contraband(self)
	if _pounce_cd > 0.0:
		_pounce_cd = maxf(0.0, _pounce_cd - delta)
	if _pounce_roll_cd > 0.0:
		_pounce_roll_cd = maxf(0.0, _pounce_roll_cd - delta)
	if _block_duty:
		_block_timer = maxf(0.0, _block_timer - delta)
		if _block_timer <= 0.0:
			_block_duty = false
		else:
			raise_alert_to(ActorTuning.ALERT_TIER1 + 2.0)
	if stun_timer > 0.0:
		charge_kind = ""
		if _state in ["windup", "pounce_windup", "pounce_dash", "pounce_pin", "pounce_recover"]:
			_state = "chase"
			_strike_t = 0.0
			_pounce_t = 0.0
			_pounce_recover_t = 0.0
			_pounce_hit = false
			_pin_t = 0.0
		return
	if _duty_action != "":
		_process_duty(delta)
		return
	if alert_tier >= 1:
		if alert_tier >= 2:
			_warned = true
			_warn_t = 0.0
		elif not _warned:
			_warned = true
			_warn_t = ActorTuning.GUARD_ARRIVE_WARN_TIME
			if not _block_duty:
				say("站住！再闹事我就不客气了！", 2.0)
		_process_alert(delta)
	else:
		_warned = false
		_warn_t = 0.0
		_struck_once = false
		_pursuit_t = 0.0
		charge_kind = ""
		_state = "idle"
		_process_patrol(delta)


func _process_duty(delta: float) -> void:
	## 大门警卫走向大门, 停下蓄力, 完成后通知主控真正上锁 / 解锁.
	var target := ActorTuning.GATE_DUTY_POS
	if _duty_phase == "walk":
		_state = "duty_walk"
		charge_kind = ""
		var flat := target - global_position
		flat.y = 0.0
		var dist := flat.length()
		if dist > 0.28:
			nav_step(target, ActorTuning.DOOR_DUTY_WALK_SPEED, delta)
			model.position.y = 0.0
			model.set_pose("walk")
			return
		_duty_phase = "charge"
		_duty_t = 0.0
		rotation.y = 0.0
	_state = "duty_charge"
	charge_kind = "door_unlock" if _duty_action == "unlock" else "door_lock"
	model.position.y = 0.0
	model.set_pose("reach")
	_duty_t += delta
	if _duty_t >= ActorTuning.DOOR_DUTY_CHARGE_TIME:
		var act := _duty_action
		_duty_action = ""
		_duty_phase = ""
		_duty_t = 0.0
		charge_kind = ""
		_state = "idle"
		model.set_pose("idle")
		model.play_attack(0.3)
		door_duty_done.emit(act)


func _process_patrol(delta: float) -> void:
	if _waypoints.is_empty():
		_state = "idle"
		model.position.y = 0.0
		model.set_pose("idle")
		rotation.y = lerp_angle(rotation.y, _base_yaw, clampf(delta * 2.2, 0.0, 1.0))
		return
	if _waypoints.size() == 1:
		# 大门警卫完成后走回自己的岗位
		var post: Vector3 = _waypoints[0]
		var back := post - global_position
		back.y = 0.0
		var back_dist := back.length()
		if back_dist > 0.30:
			nav_step(post, ActorTuning.DOOR_DUTY_WALK_SPEED, delta)
			model.position.y = 0.0
			model.set_pose("walk")
			return
		_state = "idle"
		model.position.y = 0.0
		model.set_pose("idle")
		rotation.y = lerp_angle(rotation.y, _base_yaw, clampf(delta * 2.2, 0.0, 1.0))
		return
	_state = "patrol"
	if _wait_t > 0.0:
		_wait_t -= delta
		model.set_pose("idle")
		if rng != null:
			rotation.y += sin(_wait_t * 1.3) * delta * 0.5
		return
	var target: Vector3 = _waypoints[_wp_i]
	var flat := target - global_position
	flat.y = 0.0
	var dist := flat.length()
	if dist < ActorTuning.GUARD_WAYPOINT_DIST:
		_wp_i = (_wp_i + 1) % _waypoints.size()
		_wait_t = rng.randf_range(ActorTuning.GUARD_WAYPOINT_WAIT_MIN, ActorTuning.GUARD_WAYPOINT_WAIT_MAX) if rng != null else 2.0
		model.set_pose("idle")
		return
	nav_step(target, ActorTuning.GUARD_PATROL_SPEED, delta)
	_bob_t += delta
	model.position.y = 0.0
	model.set_pose("walk")


func _process_alert(delta: float) -> void:
	var target := player_ref
	if target == null:
		return
	var flat := target.global_position - global_position
	flat.y = 0.0
	var dist := flat.length()
	var dir := flat / maxf(dist, 0.001)
	var player_pinned: bool = game_ref != null and is_instance_valid(game_ref) and game_ref.has_method("is_player_pinned") and bool(game_ref.is_player_pinned())
	# 堵门职责: 玩家不在近前时守在门口, 不在近前不追出去
	if _block_duty and _block_timer > 0.0 and dist > 2.2:
		charge_kind = ""
		_state = "block"
		var bp := _block_point - global_position
		bp.y = 0.0
		if bp.length() > 0.25:
			nav_step(_block_point, ActorTuning.GUARD_CHASE_SPEED, delta)
			model.position.y = 0.0
			model.set_pose("run")
		else:
			model.set_pose("idle")
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 6.0, 0.0, 1.0))
		return
	# v0.9.2: 一档警告宽限期间保持距离并面向目标, 不挥击也不扣押
	if _warn_t > 0.0 and alert_tier == 1 and not _struck_once and not _block_duty:
		_warn_t = maxf(0.0, _warn_t - delta)
		_pursuit_t = 0.0
		charge_kind = ""
		_state = "warn"
		model.position.y = 0.0
		if dist < ActorTuning.GUARD_WARN_DIST - 0.15:
			move_step(-dir * ActorTuning.GUARD_WARN_BACK_SPEED * delta)
			model.set_pose("walk")
		elif dist > ActorTuning.GUARD_WARN_DIST + 1.1:
			move_step(dir * ActorTuning.GUARD_CHASE_SPEED * 0.75 * delta)
			model.set_pose("walk")
		else:
			model.set_pose("idle")
		return
	# v0.9.1: 持续追击却一直碰不到目标, 一段时间后警戒开始下滑, 跌出一档就不再追
	_pursuit_t += delta
	if _pursuit_t > ActorTuning.PURSUIT_NO_HIT_TIME and _state != "pounce_pin":
		var drop_rate := ActorTuning.GUARD_PURSUIT_ALERT_DROP_T2 if alert_tier >= 2 else ActorTuning.GUARD_PURSUIT_ALERT_DROP
		alert = maxf(0.0, alert - drop_rate * delta)
		alert_idle = 0.0
		alert_tier = _tier_for(alert, alert_tier)
		if alert_tier <= 0:
			charge_kind = ""
			_state = "idle"
			_struck_once = false
			_pursuit_t = 0.0
			return
	if dist > 0.05 and _state != "pounce_pin" and not is_alarm_turning():
		rotation.y = atan2(dir.x, dir.z)
	match _state:
		"windup":
			charge_kind = "strike"
			if dist > ActorTuning.GUARD_STRIKE_RANGE * 1.35:
				_state = "chase"
				charge_kind = ""
				return
			model.position.y = 0.0
			model.set_pose("raise")
			_strike_t += delta
			if _strike_t >= ActorTuning.GUARD_STRIKE_TIME:
				charge_kind = ""
				_strike_t = 0.0
				_struck_once = true
				_pursuit_t = 0.0
				model.set_pose("idle")
				model.play_attack(0.3)
				strike_player.emit(_weapon_damage, _weapon_stun, global_position, ActorTuning.GUARD_STRIKE_KNOCK)
				if ActorTuning.GUARD_STRIKE_KNOCK_ITEMS > 0:
					knocked_items.emit(ActorTuning.GUARD_STRIKE_KNOCK_ITEMS)
				# 挥击后保持一档, 之后按概率转扑倒
				raise_alert_to(maxf(alert, ActorTuning.ALERT_TIER1 + 4.0))
				_state = "chase"
			return
		"pounce_windup":
			charge_kind = "pounce"
			if dist > ActorTuning.GUARD_POUNCE_RANGE * 1.45:
				charge_kind = ""
				_pounce_t = 0.0
				_state = "chase"
				model.set_pose("idle")
				return
			model.position.y = 0.0
			model.set_pose("raise")
			_pounce_t += delta
			if _pounce_t >= ActorTuning.GUARD_POUNCE_WINDUP:
				charge_kind = ""
				_pounce_t = 0.0
				var pred := predict_player_pos(0.30)
				var dash := pred - global_position
				dash.y = 0.0
				if dash.length() < 0.05:
					dash = dir
				_pounce_dir = dash.normalized()
				_pounce_hit = false
				_pounce_hit_npcs.clear()
				_state = "pounce_dash"
				model.set_pose("run")
			return
		"pounce_dash":
			charge_kind = ""
			_pounce_t += delta
			move_step(_pounce_dir * ActorTuning.GUARD_POUNCE_SPEED * delta)
			rotation.y = atan2(_pounce_dir.x, _pounce_dir.z)
			model.position.y = 0.0
			model.set_pose("run")
			var now_flat := target.global_position - global_position
			now_flat.y = 0.0
			if not _pounce_hit and now_flat.length() <= ActorTuning.GUARD_POUNCE_HIT_RADIUS:
				_pounce_hit = true
				_pin_t = 0.0
				_pursuit_t = 0.0
				_state = "pounce_pin"
				model.set_pose("reach")
				pounce_player.emit(self)
				return
			# v0.11.0: 冲刺路径上的其他 NPC 也可能被扑倒误伤, 并因此恨上警卫
			_pounce_hit_other_npcs()
			if _pounce_t >= ActorTuning.GUARD_POUNCE_DASH_TIME:
				_pounce_t = 0.0
				_pounce_cd = ActorTuning.GUARD_POUNCE_COOLDOWN
				_pounce_recover_t = 0.0
				_state = "pounce_recover"
				model.set_pose("crouch")
			return
		"pounce_pin":
			charge_kind = ""
			var pflat := target.global_position - global_position
			pflat.y = 0.0
			if pflat.length() > 0.05:
				rotation.y = atan2(pflat.x, pflat.z)
			model.position.y = 0.0
			model.set_pose("reach")
			_pin_t += delta
			if _pin_t >= ActorTuning.GUARD_POUNCE_PIN_SECONDS or pflat.length() > 2.3:
				_pin_t = 0.0
				_pounce_cd = ActorTuning.GUARD_POUNCE_COOLDOWN
				_pounce_recover_t = 0.0
				raise_alert_to(ActorTuning.GUARD_POUNCE_ALERT_AFTER)
				_state = "pounce_recover"
				model.set_pose("crouch")
			return
		"pounce_recover":
			# 扑倒后的落地后摇, 不能立即接下一次扑倒或挥击
			charge_kind = ""
			model.position.y = 0.0
			model.set_pose("crouch")
			_pounce_recover_t += delta
			if _pounce_recover_t >= ActorTuning.GUARD_POUNCE_RECOVER:
				_pounce_recover_t = 0.0
				_state = "chase"
				model.set_pose("idle")
			return
	# v0.11.0: 取消扣押, 二档高频扑倒; 一档挥击一次后低概率扑倒
	if alert_tier >= 2:
		if _pounce_cd <= 0.0 and not player_pinned and dist <= ActorTuning.GUARD_POUNCE_RANGE:
			_begin_pounce()
			return
		if dist > ActorTuning.GUARD_STRIKE_RANGE * 0.9 and not player_pinned:
			_chase_move(target, dist, dir, ActorTuning.GUARD_CHASE_SPEED_T2, delta)
			return
		model.position.y = 0.0
		model.set_pose("idle")
		return
	# 一档
	if dist <= ActorTuning.GUARD_STRIKE_RANGE and not _struck_once:
		_state = "windup"
		_strike_t = 0.0
		charge_kind = "strike"
		model.set_pose("raise")
		return
	if dist <= ActorTuning.GUARD_POUNCE_RANGE and _pounce_cd <= 0.0 and not player_pinned and _roll_pounce(1):
		_begin_pounce()
		return
	if dist <= ActorTuning.GUARD_STRIKE_RANGE:
		# 贴近但本次扑倒判定未触发: 原地盯着目标, 冷却后再判定
		model.position.y = 0.0
		model.set_pose("idle")
		return
	_chase_move(target, dist, dir, ActorTuning.GUARD_CHASE_SPEED, delta)


func _begin_pounce() -> void:
	_state = "pounce_windup"
	_pounce_t = 0.0
	_pounce_hit = false
	_pounce_hit_npcs.clear()
	charge_kind = "pounce"
	model.position.y = 0.0
	model.set_pose("raise")
	if model.has_method("play_pounce"):
		model.play_pounce(ActorTuning.GUARD_POUNCE_WINDUP + ActorTuning.GUARD_POUNCE_DASH_TIME + ActorTuning.GUARD_POUNCE_RECOVER)


func _pounce_hit_other_npcs() -> void:
	if game_ref == null or not is_instance_valid(game_ref) or not game_ref.has_method("get_all_actors"):
		return
	for other in game_ref.get_all_actors():
		if other == self or not (other is NpcActor) or other.dead or _pounce_hit_npcs.has(other):
			continue
		var od: Vector3 = other.global_position - global_position
		od.y = 0.0
		if od.length() > ActorTuning.GUARD_POUNCE_HIT_RADIUS:
			continue
		_pounce_hit_npcs.append(other)
		other.take_hit(ActorTuning.GUARD_POUNCE_DAMAGE, ActorTuning.GUARD_POUNCE_PIN_SECONDS * 0.55, global_position, ActorTuning.GUARD_POUNCE_KNOCK * 0.75, false, self)


func _roll_pounce(tier: int) -> bool:
	## v0.11.0: 一档低概率扑倒, 二档由调用处直接触发; 判定带冷却避免每帧重掷.
	if _pounce_roll_cd > 0.0:
		return false
	_pounce_roll_cd = ActorTuning.GUARD_POUNCE_DECISION_CD
	var chance := ActorTuning.GUARD_TIER2_POUNCE_CHANCE if tier >= 2 else ActorTuning.GUARD_TIER1_POUNCE_CHANCE
	if rng != null:
		return rng.randf() < chance
	return chance >= 1.0


func _chase_move(_target: Node3D, dist: float, dir: Vector3, speed: float, delta: float) -> void:
	## 追击 (v0.8: 按玩家速度预判拦截点, 贴近后改为卡到玩家移动前方实施阻拦).
	_state = "chase"
	charge_kind = ""
	var pv := player_velocity_flat()
	var pp: Vector3 = _target.global_position
	var goal := Vector3(pp.x, 0.0, pp.z)
	if pv.length() > 0.4:
		var pdist := Vector2(pv.x, pv.z).length()
		if dist < ActorTuning.GUARD_BLOCK_DIST * 1.7:
			goal = Vector3(pp.x, 0.0, pp.z) + pv.normalized() * clampf(pdist * 0.32, 0.7, 1.8)
		else:
			goal = intercept_point(speed, ActorTuning.GUARD_LEAD_TIME)
	nav_step(goal, speed, delta)
	_bob_t += delta
	model.position.y = 0.0
	model.set_pose("run")


func _on_hit_react(_from_pos: Vector3, _silent: bool, died: bool) -> void:
	if died:
		return
	## v0.14.0: 警卫被玩家打不再自动拉高警戒追着不放, 只按通用仇恨回击一次.
	_warned = true
	_warn_t = 0.0
	if not retaliating:
		say("敢动手？", 1.2)


func _die() -> void:
	super._die()
	_duty_action = ""
	_duty_phase = ""
	charge_kind = ""
	_block_duty = false
	_block_timer = 0.0
	_warn_t = 0.0
	_state = "dead"