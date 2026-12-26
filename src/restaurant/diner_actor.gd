class_name DinerActor
extends NpcActor

## 餐厅食客: 复用玩家同一套低模通模 (CharacterModel), 只换上一套从 DinerLooks 外观池抽出来的随机搭配, 默认坐姿用餐.
## 有初始道具, 会被偷 / 被打; 仇恨到阈值会起身追打玩家, 被打几下或玩家跑远后回座.

const SIT_DROP := -0.30
const WALK_SPEED := ActorTuning.DINER_CHASE_SPEED
const ATTACK_DAMAGE := ActorTuning.NPC_ATTACK_DAMAGE
const ATTACK_RANGE := ActorTuning.NPC_ATTACK_RANGE

var _state := "seated"  # seated / chasing / returning
var _home_pos := Vector3.ZERO
var _home_yaw := 0.0
var _atk_cd := 0.0
var _bob_t := 0.0
var _pursuit_t := 0.0  # v0.9.1: 持续追击但打不到目标的累计时间
# v0.12.0: 食客自己的饱食与吃饭, 以及反派对该食客的个人警戒值
var hunger := 0.0
var meal_dish: DishMesh = null
var eating_started := false
var stuffed := false
var meal_finished := false
var staff_alert := 0.0
var staff_alert_idle := 0.0
var staff_alert_tier := 0
var confront_cd := 0.0
var _eat_timer := 0.0
var _overflow_damage_taken := 0.0
var pending_dishes: Array = []
## v0.14.0: 食客自保与干扰逻辑, 以及太久没吃东西计时 (店长二阶段锁定依据).
var no_eat_t := 0.0
var escaped := false
var _decision_cd := 1.5
var _sabotage_done := false
var _sabotage_cd := 0.0
var _wants_escape_after_conflict := false
var _escape_t := 0.0
var _escape_nag_cd := 0.0


func uses_retaliation() -> bool:
	## 食客保留自己的仇恨追打状态机, 不使用通用的回击状态.
	return false


func _tick_common(delta: float) -> void:
	super._tick_common(delta)
	if dead or escaped:
		return
	if eating_started and not meal_finished:
		no_eat_t += delta
		if staff_alert_idle > 0.0:
			staff_alert_idle = maxf(0.0, staff_alert_idle - delta)
		elif staff_alert > 0.0:
			staff_alert = maxf(0.0, staff_alert - ActorTuning.ALERT_DECAY * delta)
		staff_alert_tier = _tier_for(staff_alert, staff_alert_tier)


func setup(look: Dictionary) -> void:
	display_label = "食客"
	max_hp = ActorTuning.NPC_MAX_HP
	hp = max_hp
	model = CharacterModel.new()
	model.name = "Model"
	model.position = Vector3(0.0, SIT_DROP, 0.0)
	add_child(model)
	model.set_look(look)
	model.set_pose("sit")
	if inventory == null:
		inventory = Inventory.new()
	_home_pos = global_position
	_home_yaw = rotation.y


func assign_meal(dish: DishMesh) -> void:
	## v0.12.0: 绑定摆在该食客面前的菜, 登记后开始按口进食.
	meal_dish = dish
	_eat_timer = ActorTuning.DINER_FIRST_BITE_DELAY


func begin_meal(hunger_start: float, first_delay: float = ActorTuning.DINER_FIRST_BITE_DELAY) -> void:
	eating_started = true
	hunger = clampf(hunger_start, 0.0, ActorTuning.HUNGER_MAX)
	stuffed = false
	meal_finished = false
	escaped = false
	no_eat_t = 0.0
	_sabotage_done = false
	_sabotage_cd = 0.0
	_wants_escape_after_conflict = false
	_decision_cd = 1.2
	_eat_timer = maxf(0.2, first_delay)


func is_wasting() -> bool:
	## 已经吃不下但盘子里还有剩菜 (含后来补上的菜).
	if dead or not stuffed:
		return false
	return leftover_bites() > 0


func add_extra_meal(dish: DishMesh) -> void:
	## v0.13.0: 跑堂补上的新菜也进入该食客的待吃队列.
	if dish == null or not is_instance_valid(dish):
		return
	if meal_dish == null or not is_instance_valid(meal_dish) or meal_dish.bites <= 0:
		meal_dish = dish
		meal_finished = false
	else:
		pending_dishes.append(dish)


func _next_pending_meal() -> bool:
	while not pending_dishes.is_empty():
		var d = pending_dishes.pop_front()
		if d != null and is_instance_valid(d) and d.bites > 0:
			meal_dish = d
			meal_finished = false
			return true
	return false


func leftover_bites() -> int:
	var total := 0
	if meal_dish != null and is_instance_valid(meal_dish):
		total += maxi(0, meal_dish.bites)
	for d in pending_dishes:
		if d != null and is_instance_valid(d):
			total += maxi(0, d.bites)
	return total


func is_meal_unfinished() -> bool:
	## v0.14.0: 还没吃完 (仍有菜或尚未开始/完成); 已经逃出大门的食客不再计入.
	return not dead and not escaped and not meal_finished and leftover_bites() > 0


func is_trying_to_escape() -> bool:
	return not dead and not escaped and (_state == "escaping" or _wants_escape_after_conflict or (_state != "seated" and is_meal_unfinished()))


func is_escaped() -> bool:
	return escaped


func begin_escape() -> void:
	## 吃不完 / 快到时限时起身往大门跑; 门锁着就在门内等机会.
	if dead or escaped:
		return
	_state = "escaping"
	_wants_escape_after_conflict = false
	nav_reset()
	_escape_t = 0.0
	_escape_nag_cd = 0.0
	model.position.y = 0.0
	model.set_pose("run")
	say("吃不完了，我得赶紧走！", 1.7)


func _process_escape(delta: float) -> void:
	var rm := _nav_room()
	var locked := false
	if rm != null and rm.get("door_locked") != null:
		locked = bool(rm.get("door_locked"))
	if rm != null and rm.get("door_broken") != null and bool(rm.get("door_broken")):
		locked = false
	if not locked:
		nav_step(ActorTuning.GATE_ESCAPE_OUT_POS, ActorTuning.DINER_ESCAPE_SPEED, delta)
		model.position.y = 0.0
		model.set_pose("run")
		if global_position.z >= ActorTuning.GATE_ESCAPE_OUT_POS.z - 0.45:
			_escape_through_gate()
		return
	# 主门还锁着: 先跑到大厅门前, 拍门等待机会 (结账开门或被撞破后立刻冲出去).
	var wait_pos := ActorTuning.GATE_ESCAPE_WAIT_POS
	nav_step(wait_pos, ActorTuning.DINER_ESCAPE_SPEED, delta)
	model.position.y = 0.0
	var flat := wait_pos - global_position
	flat.y = 0.0
	if flat.length() > 0.55:
		model.set_pose("run")
	else:
		model.set_pose("idle")
		rotation.y = lerp_angle(rotation.y, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		_escape_t += delta
		_escape_nag_cd -= delta
		if _escape_nag_cd <= 0.0 and _escape_t > 2.0:
			_escape_nag_cd = 5.0
			say("门怎么锁了！快开门！", 1.8)


func _escape_through_gate() -> void:
	escaped = true
	conflict_active = false
	conflict_target = null
	conflict_busy = false
	_wants_escape_after_conflict = false
	_state = "escaped"
	charge_kind = ""
	global_position = ActorTuning.GATE_ESCAPE_OUT_POS + Vector3(0.0, 0.0, 1.2)
	visible = false
	hide_speech()


func add_staff_alert(amount: float) -> void:
	## v0.12.0: 反派对该食客的个人警戒, 与玩家无关.
	if dead or amount <= 0.0:
		return
	staff_alert = clampf(staff_alert + amount, 0.0, ActorTuning.ALERT_MAX)
	staff_alert_idle = ActorTuning.ALERT_DECAY_DELAY
	staff_alert_tier = _tier_for(staff_alert, staff_alert_tier)


func give_items(list: Array) -> void:
	if inventory == null:
		inventory = Inventory.new()
	for inst in list:
		inventory.add_instance(inst)


func get_look() -> Dictionary:
	if model == null:
		return {}
	return model.get_look()


func is_seated_at_table() -> bool:
	return _state == "seated"


func aim_center() -> Vector3:
	if dead:
		return global_position + Vector3(0.0, 0.30, 0.0)
	if _state == "seated" and model != null:
		return global_position + global_transform.basis.y * 0.86
	return global_position + global_transform.basis.y * 1.02


func _process(delta: float) -> void:
	super._process(delta)
	if model == null or dead or escaped:
		return
	if conflict_busy:
		if _state == "seated":
			_state = "chasing"
			_pursuit_t = 0.0
			model.position.y = 0.0
		return
	if _wants_escape_after_conflict and not conflict_active:
		begin_escape()
	if _state == "escaping":
		_process_escape(delta)
		return
	if stun_timer > 0.0:
		return
	if _atk_cd > 0.0:
		_atk_cd -= delta
	if confront_cd > 0.0:
		confront_cd = maxf(0.0, confront_cd - delta)
	if _sabotage_cd > 0.0:
		_sabotage_cd = maxf(0.0, _sabotage_cd - delta)
	match _state:
		"seated":
			_process_eating(delta)
			if hatred >= ActorTuning.HATRED_TRIGGER:
				_stand_up()
			else:
				_process_coping(delta)
		"chasing":
			_chase(delta)
		"returning":
			_return_home(delta)


func _process_coping(delta: float) -> void:
	## v0.14.0: 吃不完的食客不再坐以待毙: 先尝试干扰同桌以外的其他食客, 再趁乱逃向大门.
	if not eating_started or meal_finished or stuffed:
		if stuffed and leftover_bites() > 0:
			pass
		else:
			return
	_decision_cd -= delta
	if _decision_cd > 0.0:
		return
	_decision_cd = 2.0
	if not stuffed and meal_left > ActorTuning.DINER_PANIC_TIME and not overdue:
		return
	if not _sabotage_done and _sabotage_cd <= 0.0 and _try_start_sabotage():
		return
	begin_escape()


func _try_start_sabotage() -> bool:
	## 干扰别人: 挑一个快吃完的食客冲过去推搡一次, 引发冲突把场面搅乱, 随后趁乱逃向大门.
	var best: DinerActor = null
	var best_score := -9999.0
	for d in _rivals():
		var dist: float = d.global_position.distance_to(global_position)
		if dist > 16.0:
			continue
		var score: float = 12.0 - float(d.leftover_bites()) - dist * 0.25
		if score > best_score:
			best_score = score
			best = d
	if best == null:
		return false
	if randf() > ActorTuning.DINER_SABOTAGE_CHANCE:
		return false
	_sabotage_done = true
	_sabotage_cd = ActorTuning.DINER_SABOTAGE_CD
	_wants_escape_after_conflict = true
	_stand_up()
	say("凭什么他能吃完！", 1.6)
	start_conflict(best, false, ActorTuning.DINER_SABOTAGE_DURATION)
	return true


func _rivals() -> Array:
	var out: Array = []
	if game_ref == null or not is_instance_valid(game_ref) or not game_ref.has_method("_diner_actors"):
		return out
	for d in game_ref.call("_diner_actors"):
		if d == null or not is_instance_valid(d) or d == self:
			continue
		var other: DinerActor = d
		if other.dead or other.escaped or other.meal_finished:
			continue
		if other._state == "escaping":
			continue
		out.append(other)
	return out


func _process_eating(delta: float) -> void:
	## v0.12.0: 坐姿食客按间隔吃自己面前的菜, 饱食达到上限就停下留下剩菜.
	if not eating_started or stuffed or meal_finished:
		return
	if meal_dish == null or not is_instance_valid(meal_dish) or meal_dish.bites <= 0:
		if _next_pending_meal():
			_eat_timer = maxf(0.4, _eat_timer)
			return
		meal_finished = true
		return
	_eat_timer -= delta
	if _eat_timer > 0.0:
		return
	_eat_timer = ActorTuning.DINER_EAT_INTERVAL
	if hunger >= ActorTuning.DINER_FULL_AT:
		_become_stuffed()
		return
	var gain := ActorTuning.BITE_HUNGER
	var dmg := RestaurantGame.hunger_overflow_damage(hunger, gain)
	hunger = minf(ActorTuning.HUNGER_MAX, hunger + gain)
	if dmg > 0.0:
		_overflow_damage_taken += dmg
		hp = maxf(0.0, hp - dmg)
		if hp <= 0.0:
			_die()
			return
	meal_dish.eat_bite()
	no_eat_t = 0.0
	if meal_dish.bites <= 0:
		if _next_pending_meal():
			return
		meal_finished = true
		say("吃完了，真不错！", 1.6)
		return
	if hunger >= ActorTuning.DINER_FULL_AT:
		_become_stuffed()


func _become_stuffed() -> void:
	if stuffed:
		return
	stuffed = true
	eating_started = false
	say("吃不下了……", 1.8)


func _stand_up() -> void:
	_state = "chasing"
	_pursuit_t = 0.0
	model.position.y = 0.0
	model.set_pose("idle")
	_atk_cd = 0.45


func _sit_down() -> void:
	_state = "seated"
	model.position.y = SIT_DROP
	model.set_pose("sit")


func _go_home() -> void:
	if _state != "returning":
		_state = "returning"
	_pursuit_t = 0.0


func _chase(delta: float) -> void:
	var target := player_ref
	if target == null:
		return
	var to_player := target.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	# v0.9.1: 仇恨被安抚或衰减到触发线以下就收手回座
	if dist > ActorTuning.HATRED_LEAVE_DIST or hatred < ActorTuning.HATRED_TRIGGER:
		_go_home()
		return
	# v0.9.1: 持续追击却迟迟打不到目标, 逐步消气
	_pursuit_t += delta
	if _pursuit_t > ActorTuning.PURSUIT_NO_HIT_TIME:
		hatred = maxf(0.0, hatred - ActorTuning.DINER_PURSUIT_HATRED_DROP * delta)
		hatred_idle = 0.0
		if hatred < ActorTuning.HATRED_TRIGGER:
			_go_home()
			return
	if dist < 0.01:
		return
	var dir_p := to_player / dist
	rotation.y = atan2(dir_p.x, dir_p.z)
	if dist > ATTACK_RANGE * 0.9:
		# v0.8: 不追脚印, 朝玩家速度外推的拦截点跑, 玩家绕行时会被抄前路拦住
		var goal := intercept_point(WALK_SPEED, ActorTuning.DINER_LEAD_TIME)
		var step := goal - global_position
		step.y = 0.0
		var step_len := step.length()
		if step_len < 0.05:
			step = to_player
			step_len = dist
		var step_dir := step / maxf(step_len, 0.001)
		nav_step(goal, WALK_SPEED, delta)
		if absf(step_dir.dot(dir_p)) > 0.85:
			rotation.y = atan2(step_dir.x, step_dir.z)
		_bob_t += delta
		model.set_pose("run")
		model.position.y = 0.0
	else:
		model.position.y = 0.0
		model.set_pose("idle")
		if _atk_cd <= 0.0:
			_atk_cd = ActorTuning.NPC_ATTACK_COOLDOWN
			model.play_attack(0.32)
			strike_player.emit(ATTACK_DAMAGE, 0.0, global_position, ActorTuning.NPC_ATTACK_KNOCK)
			# v0.9.1: 打完这一下仇恨下降一截, 跌回触发线以下就消气回座
			_pursuit_t = 0.0
			hatred = maxf(0.0, hatred - ActorTuning.HATRED_AFTER_ATTACK_DROP)
			hatred_idle = ActorTuning.HATRED_DECAY_DELAY
			if hatred < ActorTuning.HATRED_TRIGGER:
				_go_home()


func _return_home(delta: float) -> void:
	if hatred >= ActorTuning.HATRED_TRIGGER:
		_stand_up()
		return
	var flat := _home_pos - global_position
	flat.y = 0.0
	var dist := flat.length()
	if dist < 0.08:
		global_position = _home_pos
		rotation.y = _home_yaw
		knock_vel = Vector3.ZERO
		_sit_down()
		return
	var dir := flat / dist
	nav_step(_home_pos, WALK_SPEED, delta)
	_bob_t += delta
	model.set_pose("walk")
	model.position.y = 0.0


func _on_hit_react(_from_pos: Vector3, silent: bool, died: bool) -> void:
	if died or escaped:
		return
	# 被其他 NPC (服务员/警卫/冲突对象) 打到时, 由冲突系统处理, 不把这笔账算到玩家头上
	if last_attacker != null and last_attacker != player_ref:
		if _state == "seated":
			_stand_up()
		return
	# v0.14.0: 被玩家攻击一律引发仇恨: 坐下/逃跑/发呆都立刻起身回击一次, 打完再按规则降仇.
	if silent:
		return
	hatred = maxf(hatred, ActorTuning.HATRED_TRIGGER + ActorTuning.HATRED_HIT_PROVOKE)
	hatred_idle = ActorTuning.HATRED_DECAY_DELAY
	_wants_escape_after_conflict = false
	if _state != "chasing":
		_stand_up()
	else:
		model.position.y = 0.0
		_atk_cd = minf(_atk_cd, 0.35)