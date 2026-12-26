class_name NpcActor
extends Node3D

## 食客, 服务员与警卫的公共父类: 生命, 眩晕, 倒地, 击退, 仇恨与警戒的通用数值与接口.
## 子类负责各自的移动与状态机; 蓄力行为 (投掷 / 扣押 / 挥击) 用 charge_kind 暴露给主控用于进度环与打断.
## v0.8.0: 受击带击退速度与受击动作反馈; 新增按玩家速度预判拦截点的工具函数.

signal strike_player(damage: float, stun: float, from_pos: Vector3, knock: float)
signal knocked_items(count: int)
signal custody_player(confiscate: int, collector: NpcActor)
signal pounce_player(guard: NpcActor)
signal fed_player(hunger_gain: float)

var model: Node3D
var inventory: Inventory
var player_ref: Node3D
var game_ref: Node = null
var display_label := "NPC"
var max_hp := ActorTuning.NPC_MAX_HP
var hp := ActorTuning.NPC_MAX_HP
var dead := false
var stun_timer := 0.0
var knock_vel := Vector3.ZERO
var hatred := 0.0
var hatred_idle := 0.0
var alert := 0.0
var alert_idle := 0.0
var alert_tier := 0
var charge_kind := ""
var _fall_t := 0.0
var _hit_t := 0.0
var _speech_bubble: SpeechBubble = null
# v0.11.0: 用餐倒计时与 NPC 间冲突 (被追击 / 被误伤后的反抗或逃跑)
var meal_limit := 0.0
var meal_left := 0.0
var overdue := false
var conflict_active := false
var conflict_target: Node3D = null
var conflict_fleeing := false
var conflict_timer := 0.0
var conflict_busy := false
var _conflict_atk_cd := 0.0
var last_attacker: NpcActor = null
var _conflict_say_cd := 0.0
# v0.13.0: 寻路路点与偷窃呼叫后回头观察
var _nav_path: Array = []
var _nav_i := 0
var _nav_goal := Vector3.ZERO
var _nav_repath_t := 0.0
var _nav_stuck_t := 0.0
var _nav_last_pos := Vector3.ZERO
var _alarm_turn_t := 0.0
var _alarm_turn_pos := Vector3.ZERO
## v0.14.0: 通用一次性回击. 所有角色受击或偷窃被发现后都可以跑来打玩家一下, 打完仇恨下降.
var retaliating := false
var _retaliate_hits := 0
var _retaliate_phase := 0
var _retaliate_windup := 0.0
var _retaliate_t := 0.0
var _retaliate_cd := 0.0


func alert_gain_scale() -> float:
	## 子类可覆写: 服务员对普通警戒刺激更迟钝.
	return 1.0


func tier2_value() -> float:
	## 子类可覆写二阶段警戒阈值.
	return ActorTuning.ALERT_TIER2


func nav_reset() -> void:
	_nav_path = []
	_nav_i = 0
	_nav_goal = Vector3.ZERO
	_nav_repath_t = 0.0
	_nav_stuck_t = 0.0


func _nav_room() -> Node:
	if game_ref != null and is_instance_valid(game_ref) and game_ref.get("room") != null:
		return game_ref.room
	return null


func nav_step(goal: Vector3, speed: float, delta: float) -> bool:
	## v0.13.0: 带线路参考的寻路移动. 返回是否已到达目标附近.
	var g := Vector3(goal.x, 0.0, goal.z)
	var to_goal := g - global_position
	to_goal.y = 0.0
	var gdist := to_goal.length()
	if gdist < 0.10:
		global_position = Vector3(g.x, global_position.y, g.z)
		return true
	var room_n := _nav_room()
	if room_n == null or not room_n.has_method("find_npc_path"):
		var d0 := to_goal / gdist
		move_step(d0 * minf(speed * delta, gdist))
		rotation.y = atan2(d0.x, d0.z)
		return gdist <= 0.35
	_nav_repath_t -= delta
	if _nav_path.is_empty() or _nav_goal.distance_to(g) > 1.1 or _nav_repath_t <= 0.0:
		_nav_goal = g
		_nav_path = room_n.find_npc_path(global_position, g)
		_nav_i = 0
		_nav_repath_t = 0.55
		_nav_stuck_t = 0.0
		_nav_last_pos = global_position
	if _nav_i >= _nav_path.size():
		_nav_path = [g]
		_nav_i = 0
	var wp: Vector3 = _nav_path[_nav_i]
	var to_wp := wp - global_position
	to_wp.y = 0.0
	var wd := to_wp.length()
	if wd < 0.34:
		_nav_i += 1
		if _nav_i >= _nav_path.size():
			_nav_path = [g]
			_nav_i = 0
		wp = _nav_path[_nav_i]
		to_wp = wp - global_position
		to_wp.y = 0.0
		wd = to_wp.length()
	if wd > 0.001:
		var dir := to_wp / wd
		move_step(dir * minf(speed * delta, wd))
		rotation.y = atan2(dir.x, dir.z)
	# 卡住检测: 持续想走却没移动时强制重新寻路并换一个切向偏移.
	_nav_stuck_t += delta
	if _nav_stuck_t >= 0.7:
		if global_position.distance_to(_nav_last_pos) < 0.12:
			_nav_repath_t = 0.0
			_nav_path = []
			var side := Vector3(-to_goal.z, 0.0, to_goal.x)
			if side.length() > 0.01:
				move_step(side.normalized() * 0.35)
		_nav_stuck_t = 0.0
		_nav_last_pos = global_position
	return gdist <= 0.42


func alert_turn_to(pos: Vector3, seconds: float = 2.2) -> void:
	## v0.13.0: 被呼叫后暂停手头朝向, 扭头看向目标点.
	_alarm_turn_pos = Vector3(pos.x, global_position.y, pos.z)
	_alarm_turn_t = maxf(_alarm_turn_t, seconds)


func is_alarm_turning() -> bool:
	return _alarm_turn_t > 0.0


func body_radius() -> float:
	## 碰撞用脚底半径; 警卫与首领会覆写为更宽的数值.
	return 0.30


func body_weight() -> float:
	## NPC 之间挤压时的重量比, 越大越不容易被推开.
	return 1.0


func _resolve_ground(pos: Vector3) -> Vector3:
	if game_ref != null and is_instance_valid(game_ref) and game_ref.has_method("resolve_npc_position"):
		return game_ref.resolve_npc_position(pos, body_radius())
	return pos


func _process(delta: float) -> void:
	_tick_common(delta)
	_process_conflict(delta)
	if _retaliate_cd > 0.0:
		_retaliate_cd = maxf(0.0, _retaliate_cd - delta)
	if retaliating and not conflict_busy:
		_process_retaliation(delta)


func uses_retaliation() -> bool:
	## 食客有自己的仇恨追打状态机, 其余角色使用通用一次性回击.
	return true


func retaliate_speed() -> float:
	return 3.1


func is_retaliating() -> bool:
	return retaliating


func provoke_retaliation(hits: int = 1) -> void:
	## 被玩家攻击或偷窃当场发现时调用: 抬到仇恨触发线并安排一次回击.
	if dead or not uses_retaliation():
		return
	hatred = maxf(hatred, ActorTuning.HATRED_TRIGGER + ActorTuning.HATRED_HIT_PROVOKE)
	hatred_idle = ActorTuning.HATRED_DECAY_DELAY
	begin_retaliation(hits)


func begin_retaliation(hits: int = 1) -> void:
	if dead:
		return
	_retaliate_hits = maxi(_retaliate_hits, hits)
	_retaliate_phase = 0
	_retaliate_windup = 0.0
	_retaliate_t = 0.0
	retaliating = true
	nav_reset()


func _stop_retaliation(calm_drop: float = 0.0) -> void:
	retaliating = false
	charge_kind = ""
	_retaliate_hits = 0
	_retaliate_phase = 0
	_retaliate_windup = 0.0
	_retaliate_t = 0.0
	_retaliate_cd = 1.2
	nav_reset()
	if calm_drop > 0.0:
		hatred = maxf(0.0, hatred - calm_drop)
	hatred_idle = ActorTuning.HATRED_DECAY_DELAY


func _process_retaliation(_delta: float) -> void:
	## 通用回击: 跑向玩家, 出手一次, 命中后仇恨下降一段并恢复原状态机.
	var delta := _delta
	if player_ref == null or not is_instance_valid(player_ref) or _retaliate_hits <= 0:
		_stop_retaliation()
		return
	if stun_timer > 0.0:
		return
	if _retaliate_phase == 1:
		_face_to(player_ref.global_position)
		_retaliate_windup += delta
		charge_kind = "retaliate"
		if model != null:
			model.set_pose("raise")
		if _retaliate_windup >= ActorTuning.RETALIATE_WINDUP:
			if model != null:
				model.play_attack(0.26)
			strike_player.emit(ActorTuning.RETALIATE_DAMAGE, ActorTuning.RETALIATE_STUN, global_position, ActorTuning.RETALIATE_KNOCK)
			_retaliate_hits -= 1
			hatred = maxf(0.0, hatred - ActorTuning.HATRED_AFTER_ATTACK_DROP)
			_retaliate_phase = 0
			_retaliate_windup = 0.0
			if _retaliate_hits <= 0:
				_stop_retaliation()
		return
	var flat := player_ref.global_position - global_position
	flat.y = 0.0
	var dist := flat.length()
	if dist > ActorTuning.RETALIATE_GIVEUP_DIST or _retaliate_t > ActorTuning.RETALIATE_MAX_TIME:
		_stop_retaliation(6.0)
		return
	_retaliate_t += delta
	charge_kind = ""
	if dist <= ActorTuning.RETALIATE_RANGE:
		_face_to(player_ref.global_position)
		nav_reset()
		_retaliate_phase = 1
		_retaliate_windup = 0.0
		return
	nav_step(player_ref.global_position, retaliate_speed(), delta)
	if model != null:
		model.set_pose("run")


func _face_to(pos: Vector3) -> void:
	var flat := pos - global_position
	flat.y = 0.0
	if flat.length_squared() > 0.0001:
		rotation.y = atan2(flat.x, flat.z)


func _tick_common(delta: float) -> void:
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
	if _hit_t > 0.0:
		_hit_t = maxf(0.0, _hit_t - delta)
	if knock_vel.length_squared() > 0.0001:
		var knock_step := knock_vel * delta
		var chunks := maxi(1, int(ceil(knock_step.length() / 0.22)))
		for _i in chunks:
			global_position = _resolve_ground(global_position + knock_step / float(chunks))
		knock_vel = knock_vel.move_toward(Vector3.ZERO, ActorTuning.KNOCK_FRICTION * delta)
		# 被击退滑行时模型略微后仰抖动, 给出明确的击退反馈
		if model != null and not dead and _hit_t <= 0.0:
			var sway := clampf(knock_vel.length() * 0.035, 0.0, 0.2)
			model.rotation.z = sin(Time.get_ticks_msec() * 0.03) * sway * 0.5
	elif model != null and not dead and _hit_t <= 0.0 and absf(model.rotation.z) > 0.0001:
		model.rotation.z = move_toward(model.rotation.z, 0.0, delta * 2.0)
	if dead:
		if model != null and _fall_t < 1.0:
			_fall_t = minf(1.0, _fall_t + delta * 3.2)
			model.rotation.z = -deg_to_rad(84.0) * _fall_t
		return
	if hatred_idle > 0.0:
		hatred_idle = maxf(0.0, hatred_idle - delta)
	elif hatred > 0.0:
		hatred = maxf(0.0, hatred - ActorTuning.HATRED_DECAY * delta)
	if alert_idle > 0.0:
		alert_idle = maxf(0.0, alert_idle - delta)
	elif alert > 0.0:
		alert = maxf(0.0, alert - ActorTuning.ALERT_DECAY * delta)
	alert_tier = _tier_for(alert, alert_tier)
	if _alarm_turn_t > 0.0:
		_alarm_turn_t = maxf(0.0, _alarm_turn_t - delta)
		var look := _alarm_turn_pos - global_position
		look.y = 0.0
		if look.length() > 0.05 and model != null and not dead and stun_timer <= 0.0:
			rotation.y = lerp_angle(rotation.y, atan2(look.x, look.z), clampf(delta * 9.0, 0.0, 1.0))


func _tier_for(value: float, prev: int) -> int:
	## 警戒档位换算, 降档带滞回避免在阈值边缘反复切行为.
	var t2 := tier2_value()
	if value >= t2:
		return 2
	if prev >= 2 and value >= t2 - ActorTuning.ALERT_TIER_EXIT_HYST:
		return 2
	if value >= ActorTuning.ALERT_TIER1:
		return 1
	if prev >= 1 and value >= ActorTuning.ALERT_TIER1 - ActorTuning.ALERT_TIER_EXIT_HYST:
		return 1
	return 0


func is_stunned() -> bool:
	return stun_timer > 0.0


func is_incapacitated() -> bool:
	return dead or stun_timer > 0.0


func is_charging() -> bool:
	return charge_kind != ""


func forward_flat() -> Vector3:
	## 通模默认面向 +Z, 节点的 +Z 轴就是角色的正前方.
	var f := global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.001:
		return Vector3(0.0, 0.0, 1.0)
	return f.normalized()


func aim_center() -> Vector3:
	if dead:
		return global_position + Vector3(0.0, 0.30, 0.0)
	return global_position + global_transform.basis.y * 1.02


func add_alert(amount: float) -> void:
	if dead or amount <= 0.0:
		return
	alert = clampf(alert + amount * alert_gain_scale(), 0.0, ActorTuning.ALERT_MAX)
	alert_idle = ActorTuning.ALERT_DECAY_DELAY
	alert_tier = _tier_for(alert, alert_tier)


func raise_alert_to(value: float) -> void:
	## 把警戒直接抬到至少 value (立即进入对应档位), 用于安保区, 撞门等强刺激.
	if dead:
		return
	alert = clampf(maxf(alert, value), 0.0, ActorTuning.ALERT_MAX)
	alert_idle = ActorTuning.ALERT_DECAY_DELAY
	alert_tier = _tier_for(alert, alert_tier)


func has_item_kind(kind: String) -> bool:
	## 背包或快捷栏里是否带有某类道具 (如 key).
	var inst = first_item_of_kind(kind)
	return inst != null


func first_item_of_kind(kind: String) -> Variant:
	if inventory == null:
		return null
	for i in Inventory.TOTAL_SIZE:
		var inst = inventory.get_slot(i)
		if inst != null and str(Items.def(str(inst.get("id", ""))).get("kind", "")) == kind:
			return inst
	return null


func has_item_id(id: String) -> bool:
	if inventory == null:
		return false
	for i in Inventory.TOTAL_SIZE:
		var inst = inventory.get_slot(i)
		if inst != null and str(inst.get("id", "")) == id:
			return true
	return false


func move_step(step: Vector3) -> void:
	## 带障碍绕行的位移: 对餐桌圆形障碍做切向滑动, 避免 NPC 直接穿过桌子.
	var p := global_position
	var flat := Vector3(step.x, 0.0, step.z)
	if flat.length_squared() < 0.0000001:
		return
	var goal := Vector3(p.x + flat.x, p.y, p.z + flat.z)
	if game_ref != null and is_instance_valid(game_ref) and game_ref.has_method("obstacle_circles"):
		var circles: Array = game_ref.obstacle_circles()
		for c in circles:
			var center: Vector3 = c["pos"]
			var r: float = float(c["r"]) + ActorTuning.TABLE_BODY_RADIUS
			var rel := Vector3(goal.x - center.x, 0.0, goal.z - center.z)
			if rel.length() >= r:
				continue
			var from_rel := Vector3(p.x - center.x, 0.0, p.z - center.z)
			if from_rel.length() < 0.01:
				from_rel = Vector3(1.0, 0.0, 0.0)
			var n := from_rel.normalized()
			var tangent := Vector3(-n.z, 0.0, n.x)
			if tangent.dot(flat) < 0.0:
				tangent = -tangent
			var along := maxf(flat.dot(tangent), flat.length() * 0.65)
			goal = Vector3(p.x + tangent.x * along, p.y, p.z + tangent.z * along)
			rel = Vector3(goal.x - center.x, 0.0, goal.z - center.z)
			if rel.length() < r:
				if rel.length() < 0.01:
					rel = n * r
				else:
					rel = rel.normalized() * r
				goal = Vector3(center.x + rel.x, p.y, center.z + rel.z)
	global_position = _resolve_ground(goal)


func add_hatred(amount: float) -> void:
	if dead or amount <= 0.0:
		return
	hatred = clampf(hatred + amount, 0.0, ActorTuning.HATRED_MAX)
	hatred_idle = ActorTuning.HATRED_DECAY_DELAY


func reduce_hatred(amount: float) -> void:
	## v0.9.1: 安抚周围食客, 瞬间降低一截仇恨值.
	if dead or amount <= 0.0:
		return
	hatred = clampf(hatred - amount, 0.0, ActorTuning.HATRED_MAX)


func say(text: String, seconds: float = 2.4) -> void:
	## v0.9.1: 在头顶弹出对话框, 用于替代底部大段系统对白表现 NPC 喊话.
	if dead or text == "":
		return
	if _speech_bubble == null or not is_instance_valid(_speech_bubble):
		_speech_bubble = SpeechBubble.new()
		_speech_bubble.name = "SpeechBubble"
		add_child(_speech_bubble)
		_speech_bubble.position = Vector3(0.0, 2.12, 0.0)
	_speech_bubble.show_text(text, seconds)


func hide_speech() -> void:
	if _speech_bubble != null and is_instance_valid(_speech_bubble):
		_speech_bubble.visible = false


func apply_knock(dir: Vector3, power: float) -> void:
	## 朝 dir 方向给一个击退速度, 与已有击退叠加; 视觉上触发受击动作.
	if power <= 0.0:
		return
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length() < 0.001:
		return
	knock_vel += d.normalized() * power
	var cap := 14.0
	if knock_vel.length() > cap:
		knock_vel = knock_vel.normalized() * cap
	_hit_t = 0.35
	if model != null and not dead:
		# 受到新的一次击退时先清掉上一次滑行留下的侧倾, 让受击动作接管
		model.rotation.z = 0.0
		model.play_hit()


func take_hit(damage: float, stun: float, from_pos: Vector3 = Vector3.ZERO, knock: float = 0.0, silent: bool = false, attacker: NpcActor = null) -> Dictionary:
	## 通用受击: 扣血, 叠眩晕, 击退; 返回 {hit, died, hp}.
	if dead:
		return {"hit": false, "died": false, "hp": 0.0}
	if attacker != null and is_instance_valid(attacker) and attacker != self:
		last_attacker = attacker
	else:
		last_attacker = null
	hp = maxf(0.0, hp - damage)
	stun_timer = maxf(stun_timer, stun)
	if knock > 0.0:
		apply_knock(global_position - from_pos, knock)
	var died := hp <= 0.0
	if died:
		_die()
	# v0.14.0: 玩家攻击 (attacker 为空) 统一计入仇恨; 非食客角色安排一次回击, 食客由自己的追打状态机处理.
	if attacker == null and not died:
		if silent:
			add_hatred(ActorTuning.HATRED_VIOLENCE_SEEN + 8.0)
		else:
			hatred = maxf(hatred, ActorTuning.HATRED_TRIGGER + ActorTuning.HATRED_HIT_PROVOKE)
			hatred_idle = ActorTuning.HATRED_DECAY_DELAY
			if uses_retaliation():
				begin_retaliation(1)
	_on_hit_react(from_pos, silent, died)
	if not died and model != null:
		_hit_t = 0.35
		model.play_hit()
	if attacker != null and is_instance_valid(attacker) and attacker != self:
		if game_ref != null and is_instance_valid(game_ref) and game_ref.has_method("on_npc_hurt_npc"):
			game_ref.on_npc_hurt_npc(self, attacker)
	return {"hit": true, "died": died, "hp": hp}


func start_conflict(target: Node3D, flee: bool, duration: float = 8.0) -> void:
	## v0.11.0: 进入 NPC 间冲突: 反抗 (追打对方) 或逃跑. 被倒计时暴走追击时由主控调用.
	if dead or target == null or not is_instance_valid(target) or target == self:
		return
	if target is NpcActor and (target as NpcActor).dead:
		return
	conflict_active = true
	conflict_target = target
	conflict_fleeing = flee
	conflict_timer = maxf(conflict_timer, duration)
	_conflict_atk_cd = minf(_conflict_atk_cd, 0.35)


func _process_conflict(delta: float) -> void:
	if not conflict_active:
		conflict_busy = false
		return
	if dead or conflict_target == null or not is_instance_valid(conflict_target) or (conflict_target is NpcActor and (conflict_target as NpcActor).dead):
		conflict_active = false
		conflict_target = null
		conflict_busy = false
		if overdue and game_ref != null and is_instance_valid(game_ref) and game_ref.has_method("assign_overdue_target"):
			game_ref.assign_overdue_target(self)
		return
	if stun_timer > 0.0:
		conflict_busy = true
		return
	if not overdue:
		conflict_timer -= delta
		if conflict_timer <= 0.0:
			conflict_active = false
			conflict_target = null
			conflict_busy = false
			return
	conflict_busy = true
	if _conflict_atk_cd > 0.0:
		_conflict_atk_cd = maxf(0.0, _conflict_atk_cd - delta)
	if _conflict_say_cd > 0.0:
		_conflict_say_cd = maxf(0.0, _conflict_say_cd - delta)
	var to := conflict_target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var dir := to / maxf(dist, 0.001)
	if conflict_fleeing:
		if _conflict_say_cd <= 0.0 and not overdue:
			_conflict_say_cd = 4.0
			say("别过来！", 1.4)
		var flee_dir := -dir if dist > 0.05 else forward_flat()
		var flee_goal := global_position + flee_dir * 4.2
		nav_step(flee_goal, ActorTuning.NPC_CONFLICT_FLEE_SPEED, delta)
		model.position.y = 0.0
		model.set_pose("run")
		if dist > 10.0 and not overdue:
			conflict_active = false
			conflict_target = null
			conflict_busy = false
			nav_reset()
		return
	if dist > 0.05 and not is_alarm_turning():
		rotation.y = atan2(dir.x, dir.z)
	if dist > ActorTuning.NPC_CONFLICT_ATTACK_RANGE * 0.9:
		# 按狗警卫逻辑: 有视野高速追击, 无视野低速嗅探靠近, 全图锁定并沿寻路路线绕开墙体与餐桌
		var in_vision := dist <= ActorTuning.NPC_CONFLICT_VISION_RANGE and (dist < 4.5 or forward_flat().dot(dir) > -0.25)
		var speed := ActorTuning.NPC_CONFLICT_RUN_SPEED if in_vision else ActorTuning.NPC_CONFLICT_SNIFF_SPEED
		var chase_goal: Vector3 = conflict_target.global_position
		if conflict_target == player_ref:
			chase_goal = intercept_point(speed, 0.9)
		nav_step(chase_goal, speed, delta)
		if not is_alarm_turning():
			rotation.y = atan2(dir.x, dir.z)
		model.position.y = 0.0
		model.set_pose("run" if in_vision else "walk")
		return
	nav_reset()
	model.position.y = 0.0
	model.set_pose("idle")
	if _conflict_atk_cd > 0.0:
		return
	_conflict_atk_cd = ActorTuning.NPC_CONFLICT_COOLDOWN
	model.play_attack(0.30)
	if conflict_target == player_ref:
		strike_player.emit(ActorTuning.NPC_CONFLICT_DAMAGE, ActorTuning.NPC_CONFLICT_STUN, global_position, ActorTuning.NPC_CONFLICT_KNOCK)
		if game_ref != null and is_instance_valid(game_ref) and game_ref.has_method("on_npc_conflict_strike_player"):
			game_ref.on_npc_conflict_strike_player(self)
	elif conflict_target is NpcActor:
		var victim := conflict_target as NpcActor
		victim.take_hit(ActorTuning.NPC_CONFLICT_DAMAGE, ActorTuning.NPC_CONFLICT_STUN, global_position, ActorTuning.NPC_CONFLICT_KNOCK, false, self)


func charge_progress() -> float:
	## 正在蓄力时返回 0..1, 未蓄力返回 -1.
	return -1.0


func player_velocity_flat() -> Vector3:
	if player_ref == null or not is_instance_valid(player_ref):
		return Vector3.ZERO
	if player_ref is CharacterBody3D:
		var v: Vector3 = (player_ref as CharacterBody3D).velocity
		v.y = 0.0
		if v.length() > 7.5:
			v = v.normalized() * 7.5
		return v
	return Vector3.ZERO


func predict_player_pos(lead: float) -> Vector3:
	## 按玩家当前水平速度外推 lead 秒后的位置 (y 归零).
	if player_ref == null or not is_instance_valid(player_ref):
		return global_position
	var p: Vector3 = player_ref.global_position
	var v := player_velocity_flat()
	return Vector3(p.x + v.x * lead, 0.0, p.z + v.z * lead)


func intercept_point(self_speed: float, max_lead: float = ActorTuning.INTERCEPT_MAX_LEAD) -> Vector3:
	## 预判拦截点: 迭代求解"我以 self_speed 赶到时, 玩家会到哪", 供追击与阻拦时瞄准.
	if player_ref == null or not is_instance_valid(player_ref):
		return global_position
	var p: Vector3 = player_ref.global_position
	var v := player_velocity_flat()
	if v.length() < 0.25:
		return Vector3(p.x, 0.0, p.z)
	var t := 0.0
	var out := Vector3(p.x, 0.0, p.z)
	for i in ActorTuning.INTERCEPT_ITER:
		out = Vector3(p.x + v.x * t, 0.0, p.z + v.z * t)
		var d := out - global_position
		d.y = 0.0
		t = clampf(d.length() / maxf(self_speed, 0.5), 0.0, max_lead)
	return out


func path_block_point(self_speed: float, lead: float = 0.5) -> Vector3:
	## 抄到玩家前方: 在预期轨迹上取一个比玩家更靠前的位置, 用于卡位阻拦.
	var base := predict_player_pos(lead)
	var v := player_velocity_flat()
	if v.length() < 0.25:
		return base
	var d := base - global_position
	d.y = 0.0
	var dist := d.length()
	if dist < 0.01:
		return base
	var ahead := clampf(dist / maxf(self_speed, 0.5), 0.0, lead)
	return Vector3(base.x + v.x * ahead, 0.0, base.z + v.z * ahead)


func _on_hit_react(_from_pos: Vector3, _silent: bool, _died: bool) -> void:
	pass


func _die() -> void:
	dead = true
	hp = 0.0
	retaliating = false
	charge_kind = ""
	conflict_active = false
	conflict_target = null
	conflict_busy = false
	knock_vel = Vector3.ZERO
	stun_timer = 0.0
	_fall_t = 0.0
	_hit_t = 0.0
	hide_speech()
	if model != null:
		model.set_pose("idle")
		model.animate_idle = false
		model.position = Vector3.ZERO
		model.rotation = Vector3.ZERO