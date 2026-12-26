class_name GuardActor
extends NpcActor

## 餐厅警卫: 复用通模 CharacterModel, 穿警卫套装 (Clothing.GUARD_LOOK), 体型略大于玩家小于狗警卫.
## 普通警卫随机 警棍 或 拳套, 概率携带一把暗门钥匙; 大门警卫固定 电棍, 额外携带大门钥匙, 300 血, 负责走到大门处蓄力上锁与解锁.
## 警戒一档: 追近后先短前摇挥击一次, 再蓄力扣押 (没收道具直接收进警卫自己的背包并原地禁足).
## 警戒二档: 蓄力扑倒, 命中硬控玩家, 其他警卫被拉高一拥而上.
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
var _state := "idle"  # idle / patrol / chase / windup / custody / pounce_windup / pounce_dash / pounce_pin / duty_walk / duty_charge
var _strike_t := 0.0
var _custody_t := 0.0
var _struck_once := false
# v0.9.1: 扣押概率判定冷却与追击无果计时
var _custody_roll_cd := 0.0
var _pursuit_t := 0.0
# v0.9.2: 一档刚进入警戒时先停步口头警告, 宽限结束才动手
var _warn_t := 0.0
var _warned := false
var _bob_t := 800.0
var _base_yaw := 0.0
# 扑倒
var _pounce_t := 0.0
var _pounce_cd := 0.0
var _pounce_dir := Vector3.ZERO
var _pounce_hit := false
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
	_custody_roll_cd = 0.0
	_pursuit_t = 0.0
	_warn_t = 0.0
	_warned = true


func charge_progress() -> float:
	if _state == "windup":
		return clampf(_strike_t / ActorTuning.GUARD_STRIKE_TIME, 0.0, 1.0)
	if _state == "custody":
		return clampf(_custody_t / ActorTuning.GUARD_CUSTODY_TIME, 0.0, 1.0)
	if _state == "pounce_windup":
		return clampf(_pounce_t / ActorTuning.GUARD_POUNCE_WINDUP, 0.0, 1.0)
	if _state == "duty_charge":
		return clampf(_duty_t / ActorTuning.DOOR_DUTY_CHARGE_TIME, 0.0, 1.0)
	return -1.0


func _process(delta: float) -> void:
	super._process(delta)
	if model == null or dead:
		return
	# 倒地的大门警卫无法继续履行职责, 主控会据此提示改走撞门
	if stun_timer <= 0.0 and game_ref != null and is_instance_valid(game_ref) and game_ref.has_method("guard_collect_contraband"):
		_pickup_t -= delta
		if _pickup_t <= 0.0:
			_pickup_t = ActorTuning.GUARD_PICKUP_INTERVAL
			game_ref.guard_collect_contraband(self)
	if _pounce_cd > 0.0:
		_pounce_cd = maxf(0.0, _pounce_cd - delta)
	if _custody_roll_cd > 0.0:
		_custody_roll_cd = maxf(0.0, _custody_roll_cd - delta)
	if _block_duty:
		_block_timer = maxf(0.0, _block_timer - delta)
		if _block_timer <= 0.0:
			_block_duty = false
		else:
			raise_alert_to(ActorTuning.ALERT_TIER1 + 2.0)
	if stun_timer > 0.0:
		charge_kind = ""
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
			var dir := flat / dist
			move_step(dir * ActorTuning.DOOR_DUTY_WALK_SPEED * delta)
			rotation.y = atan2(dir.x, dir.z)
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
			var bdir := back / back_dist
			move_step(bdir * ActorTuning.DOOR_DUTY_WALK_SPEED * delta)
			rotation.y = atan2(bdir.x, bdir.z)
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
	var dir := flat / dist
	move_step(dir * ActorTuning.GUARD_PATROL_SPEED * delta)
	rotation.y = atan2(dir.x, dir.z)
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
			var bdir := bp / bp.length()
			move_step(bdir * ActorTuning.GUARD_CHASE_SPEED * delta)
			rotation.y = atan2(bdir.x, bdir.z)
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
	if dist > 0.05 and _state != "pounce_pin":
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
				# 一档挥击后保持一档, 紧接着转入扣押
				raise_alert_to(maxf(alert, ActorTuning.ALERT_TIER1 + 4.0))
				_state = "chase"
			return
		"custody":
			charge_kind = "custody"
			if dist > ActorTuning.GUARD_CUSTODY_BREAK_RANGE:
				charge_kind = ""
				_custody_t = 0.0
				_state = "chase"
				return
			model.position.y = 0.0
			model.set_pose("reach")
			_custody_t += delta
			if _custody_t >= ActorTuning.GUARD_CUSTODY_TIME:
				charge_kind = ""
				_custody_t = 0.0
				_pursuit_t = 0.0
				_custody_roll_cd = ActorTuning.GUARD_CUSTODY_DECISION_CD
				custody_player.emit(ActorTuning.GUARD_CUSTODY_CONFISCATE, self)
				alert = ActorTuning.GUARD_ALERT_AFTER_CUSTODY
				alert_idle = ActorTuning.ALERT_DECAY_DELAY
				alert_tier = _tier_for(alert, alert_tier)
				_state = "chase"
			return
		"pounce_windup":
			charge_kind = "pounce"
			if dist > ActorTuning.GUARD_POUNCE_RANGE * 1.45:
				charge_kind = ""
				_pounce_t = 0.0
				_state = "chase"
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
				_state = "pounce_dash"
				model.set_pose("run")
				model.play_attack(0.3)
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
			if _pounce_t >= ActorTuning.GUARD_POUNCE_DASH_TIME:
				_pounce_t = 0.0
				_pounce_cd = ActorTuning.GUARD_POUNCE_COOLDOWN
				_state = "chase"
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
				raise_alert_to(ActorTuning.GUARD_POUNCE_ALERT_AFTER)
				_state = "chase"
			return
	# 二档: 扑倒优先, 近身时高概率转扣押; 一档: 短挥击后转为低概率扣押判定
	if alert_tier >= 2:
		if _pounce_cd <= 0.0 and not player_pinned and dist <= ActorTuning.GUARD_POUNCE_RANGE:
			_state = "pounce_windup"
			_pounce_t = 0.0
			charge_kind = "pounce"
			model.set_pose("raise")
			return
		if dist > ActorTuning.GUARD_CUSTODY_RANGE and not player_pinned:
			_chase_move(target, dist, dir, ActorTuning.GUARD_CHASE_SPEED_T2, delta)
			return
		if dist <= ActorTuning.GUARD_CUSTODY_RANGE and not player_pinned and _roll_custody(2):
			_state = "custody"
			_custody_t = 0.0
			charge_kind = "custody"
			model.set_pose("reach")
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
	if dist <= ActorTuning.GUARD_CUSTODY_RANGE and _roll_custody(1):
		_state = "custody"
		_custody_t = 0.0
		charge_kind = "custody"
		model.set_pose("reach")
		return
	if dist <= ActorTuning.GUARD_STRIKE_RANGE:
		# 贴近但本次扣押判定未触发: 原地盯着目标, 冷却后再判定
		model.position.y = 0.0
		model.set_pose("idle")
		return
	_chase_move(target, dist, dir, ActorTuning.GUARD_CHASE_SPEED, delta)


func _roll_custody(tier: int) -> bool:
	## v0.9.1: 扣押概率判定, 一档概率小, 二档概率大; 判定后有冷却避免每帧重掷.
	if _custody_roll_cd > 0.0:
		return false
	_custody_roll_cd = ActorTuning.GUARD_CUSTODY_DECISION_CD
	var chance := ActorTuning.GUARD_TIER2_CUSTODY_CHANCE if tier >= 2 else ActorTuning.GUARD_TIER1_CUSTODY_CHANCE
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
	var step := goal - global_position
	step.y = 0.0
	var step_len := step.length()
	if step_len > 0.06:
		var step_dir := step / step_len
		move_step(step_dir * minf(speed * delta, step_len))
	else:
		move_step(dir * speed * delta)
	_bob_t += delta
	model.position.y = 0.0
	model.set_pose("run")


func _on_hit_react(_from_pos: Vector3, silent: bool, died: bool) -> void:
	if died or silent:
		return
	# 被攻击时立刻结束警告宽限转入反击
	_warned = true
	_warn_t = 0.0
	add_alert(ActorTuning.ALERT_VIOLENCE_SEEN + 6.0)


func _die() -> void:
	super._die()
	_duty_action = ""
	_duty_phase = ""
	charge_kind = ""
	_block_duty = false
	_block_timer = 0.0
	_warn_t = 0.0
	_state = "dead"