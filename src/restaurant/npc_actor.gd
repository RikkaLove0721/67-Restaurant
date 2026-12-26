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


func _process(delta: float) -> void:
	_tick_common(delta)


func _tick_common(delta: float) -> void:
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - delta)
	if _hit_t > 0.0:
		_hit_t = maxf(0.0, _hit_t - delta)
	if knock_vel.length_squared() > 0.0001:
		global_position += knock_vel * delta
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


func _tier_for(value: float, prev: int) -> int:
	## 警戒档位换算, 降档带滞回避免在阈值边缘反复切行为.
	if value >= ActorTuning.ALERT_TIER2:
		return 2
	if prev >= 2 and value >= ActorTuning.ALERT_TIER2 - ActorTuning.ALERT_TIER_EXIT_HYST:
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
	alert = clampf(alert + amount, 0.0, ActorTuning.ALERT_MAX)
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
	global_position = goal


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


func take_hit(damage: float, stun: float, from_pos: Vector3 = Vector3.ZERO, knock: float = 0.0, silent: bool = false) -> Dictionary:
	## 通用受击: 扣血, 叠眩晕, 击退; 返回 {hit, died, hp}.
	if dead:
		return {"hit": false, "died": false, "hp": 0.0}
	hp = maxf(0.0, hp - damage)
	stun_timer = maxf(stun_timer, stun)
	if knock > 0.0:
		apply_knock(global_position - from_pos, knock)
	var died := hp <= 0.0
	if died:
		_die()
	_on_hit_react(from_pos, silent, died)
	if not died and model != null:
		_hit_t = 0.35
		model.play_hit()
	return {"hit": true, "died": died, "hp": hp}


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
	charge_kind = ""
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