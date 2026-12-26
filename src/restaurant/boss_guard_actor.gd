class_name BossGuardActor
extends NpcActor

## v0.10.0 首领: 狗警卫. 300 血, 平时以人形态在警卫后勤处值守, 配 30 发手枪与电棍.
## 被激怒后追捕目标; 警戒过高或生命降到 200 以下进入二形态狗形态:
## 全图锁定目标, 有视野时高速贴近并高频撕咬, 无视野时低速嗅探靠近.

signal form_changed(form: String)
signal boss_provoked(boss: NpcActor)

const HOME_POS := Vector3(16.7, 0.0, 2.6)
const HOME_YAW := -90.0
const GUARD_ROOM_EXIT := Vector3(13.0, 0.0, 2.05)

var rng: RandomNumberGenerator
var form := Villains.GUARD_FORM_HUMAN
var engaged := false
var _state := "chase"
var _phase_t := 0.0
var _shoot_cd := 0.0
var _melee_cd := 0.0
var _bite_cd := 0.0
var _move_anim_t := 0.0
var _line_cd := 0.0


func setup(p_rng: RandomNumberGenerator) -> void:
	rng = p_rng
	display_label = "狗警卫"
	max_hp = ActorTuning.DOG_BOSS_HP
	hp = max_hp
	model = GuardDogModel.new()
	model.name = "Model"
	add_child(model)
	inventory = Inventory.new()
	for inst in Items.guard_loadout(Items.ROLE_DOG_BOSS, rng):
		inventory.add_instance(inst)
	form = Villains.GUARD_FORM_HUMAN
	model.set_form(form)
	global_position = HOME_POS
	rotation_degrees.y = HOME_YAW


func provoke_boss(value: float = ActorTuning.DOG_BOSS_ENGAGE_ALERT, line: String = "有人想逃单？把门封死，我来处理！") -> void:
	if dead:
		return
	var first := not engaged
	engaged = true
	raise_alert_to(value)
	if first and line != "":
		say(line, 2.6)
	boss_provoked.emit(self)


func force_dog_form() -> void:
	if dead or form == Villains.GUARD_FORM_DOG:
		return
	form = Villains.GUARD_FORM_DOG
	model.set_form(form)
	model.set_pose("idle")
	_state = "chase"
	charge_kind = ""
	_phase_t = 0.0
	_bite_cd = 0.0
	say("汪——！", 2.0)
	form_changed.emit(form)


func force_human_form() -> void:
	if dead or form == Villains.GUARD_FORM_HUMAN:
		return
	form = Villains.GUARD_FORM_HUMAN
	model.set_form(form)
	charge_kind = ""
	form_changed.emit(form)


func _process(delta: float) -> void:
	super._process(delta)
	if model == null or dead:
		return
	if _shoot_cd > 0.0:
		_shoot_cd = maxf(0.0, _shoot_cd - delta)
	if _melee_cd > 0.0:
		_melee_cd = maxf(0.0, _melee_cd - delta)
	if _bite_cd > 0.0:
		_bite_cd = maxf(0.0, _bite_cd - delta)
	if _line_cd > 0.0:
		_line_cd = maxf(0.0, _line_cd - delta)
	if game_ref != null and is_instance_valid(game_ref) and game_ref.has_method("_is_over") and game_ref.call("_is_over"):
		charge_kind = ""
		return
	if stun_timer > 0.0:
		charge_kind = ""
		_state = "chase"
		model.set_pose("idle")
		return
	if not engaged:
		_hold_guard_post(delta)
		return
	_check_form_shift()
	if stun_timer > 0.0:
		return
	if form == Villains.GUARD_FORM_DOG:
		_process_dog(delta)
	else:
		_process_human(delta)


func _hold_guard_post(delta: float) -> void:
	charge_kind = ""
	rotation.y = lerp_angle(rotation.y, deg_to_rad(HOME_YAW), clampf(delta * 4.0, 0.0, 1.0))
	if model.position.y != 0.0:
		model.position.y = move_toward(model.position.y, 0.0, delta * 8.0)
	model.set_pose("idle")


func _check_form_shift() -> void:
	if form == Villains.GUARD_FORM_HUMAN and (hp <= ActorTuning.DOG_BOSS_DOG_HP_THRESHOLD or alert >= ActorTuning.DOG_BOSS_DOG_ALERT):
		force_dog_form()


func _process_human(delta: float) -> void:
	var target := _target_pos()
	if target == Vector3.ZERO:
		return
	var flat := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	var dist := flat.length()
	if _state == "shoot":
		_face_flat(flat)
		_phase_t += delta
		charge_kind = "shoot"
		model.set_pose("raise")
		if dist > ActorTuning.DOG_BOSS_SHOOT_RANGE * 1.25 or _pistol_uses() <= 0:
			_state = "chase"
			charge_kind = ""
			return
		if _phase_t >= ActorTuning.DOG_BOSS_SHOOT_WINDUP:
			_fire_pistol()
			_state = "chase"
			charge_kind = ""
		return
	if _state == "melee":
		_face_flat(flat)
		_phase_t += delta
		charge_kind = "strike"
		model.set_pose("raise")
		if dist > ActorTuning.DOG_BOSS_MELEE_RANGE * 1.5:
			_state = "chase"
			charge_kind = ""
			return
		if _phase_t >= ActorTuning.DOG_BOSS_MELEE_WINDUP:
			if dist <= ActorTuning.DOG_BOSS_MELEE_RANGE:
				strike_player.emit(ActorTuning.DOG_BOSS_MELEE_DAMAGE, ActorTuning.DOG_BOSS_MELEE_STUN, global_position, ActorTuning.DOG_BOSS_MELEE_KNOCK)
				knocked_items.emit(1)
			model.play_attack(0.28)
			_melee_cd = 0.95
			_state = "chase"
			charge_kind = ""
		return
	charge_kind = ""
	if dist <= ActorTuning.DOG_BOSS_MELEE_RANGE and _melee_cd <= 0.0:
		_state = "melee"
		_phase_t = 0.0
		charge_kind = "strike"
		say("老实点！", 1.2)
		return
	if _shoot_cd <= 0.0 and _pistol_uses() > 0 and dist <= ActorTuning.DOG_BOSS_SHOOT_RANGE and dist >= ActorTuning.DOG_BOSS_SHOOT_MIN_RANGE:
		_state = "shoot"
		_phase_t = 0.0
		charge_kind = "shoot"
		if _line_cd <= 0.0:
			_line_cd = 4.0
			say("别跑！", 1.4)
		return
	var goal := intercept_point(ActorTuning.DOG_BOSS_HUMAN_SPEED, 1.0)
	if _move_boss(goal, ActorTuning.DOG_BOSS_HUMAN_SPEED, delta):
		model.set_pose("run")
	else:
		model.set_pose("idle")


func _process_dog(delta: float) -> void:
	var target := _target_pos()
	if target == Vector3.ZERO:
		return
	var to := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	var dist := to.length()
	if dist < 0.01:
		return
	var dir := to / dist
	var in_vision := _dog_has_vision(target, dist, dir)
	if _state == "bite":
		_face_flat(to)
		_phase_t += delta
		charge_kind = "bite"
		model.set_pose("raise")
		if dist > ActorTuning.DOG_BOSS_BITE_RANGE * 1.6:
			_state = "chase"
			charge_kind = ""
			return
		if _phase_t >= ActorTuning.DOG_BOSS_BITE_WINDUP:
			if dist <= ActorTuning.DOG_BOSS_BITE_RANGE + 0.35:
				strike_player.emit(ActorTuning.DOG_BOSS_BITE_DAMAGE, ActorTuning.DOG_BOSS_BITE_STUN, global_position, ActorTuning.DOG_BOSS_BITE_KNOCK)
			model.play_attack(0.22)
			_bite_cd = ActorTuning.DOG_BOSS_BITE_COOLDOWN
			_state = "chase"
			charge_kind = ""
		return
	charge_kind = ""
	if in_vision:
		if dist <= ActorTuning.DOG_BOSS_BITE_RANGE and _bite_cd <= 0.0:
			_state = "bite"
			_phase_t = 0.0
			charge_kind = "bite"
			if _line_cd <= 0.0:
				_line_cd = 1.8
				say("汪！", 1.1)
			return
		var goal := intercept_point(ActorTuning.DOG_BOSS_DOG_SPEED, 1.2)
		_move_boss(goal, ActorTuning.DOG_BOSS_DOG_SPEED, delta)
		model.set_pose("run")
	else:
		# 全图锁定目标位置, 没有视野时放慢速度嗅探靠近
		_move_boss(target, ActorTuning.DOG_BOSS_DOG_SNIFF_SPEED, delta)
		model.set_pose("walk")


func _dog_has_vision(target: Vector3, dist: float, dir: Vector3) -> bool:
	if dist > ActorTuning.DOG_BOSS_DOG_VISION_RANGE:
		return false
	if dist < 4.5:
		return true
	return forward_flat().dot(dir) > -0.25


func _face_flat(flat: Vector3) -> void:
	if flat.length_squared() < 0.0001:
		return
	rotation.y = atan2(flat.x, flat.z)


func _move_boss(goal: Vector3, speed: float, delta: float) -> bool:
	var flat_goal := Vector3(goal.x, 0.0, goal.z)
	var here2 := Vector2(global_position.x, global_position.z)
	var goal2 := Vector2(flat_goal.x, flat_goal.z)
	if RestaurantRoom.ZONE_GUARD_ROOM.has_point(here2) and not RestaurantRoom.ZONE_GUARD_ROOM.has_point(goal2):
		flat_goal = GUARD_ROOM_EXIT
	var flat := Vector3(flat_goal.x - global_position.x, 0.0, flat_goal.z - global_position.z)
	var d := flat.length()
	if d < 0.08:
		return false
	var dir := flat / d
	var step := minf(speed * delta, d)
	move_step(dir * step)
	_face_flat(dir)
	return true


func _pistol_uses() -> int:
	if inventory == null:
		return 0
	for i in Inventory.TOTAL_SIZE:
		var inst = inventory.get_slot(i)
		if inst != null and str(inst.get("id", "")) == Items.DOG_BOSS_GUN:
			return int(inst.get("uses", 0))
	return 0


func _fire_pistol() -> void:
	if inventory == null:
		return
	for i in Inventory.TOTAL_SIZE:
		var inst = inventory.get_slot(i)
		if inst == null or str(inst.get("id", "")) != Items.DOG_BOSS_GUN:
			continue
		var target := _target_pos()
		var flat := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
		var dist := flat.length()
		inst["uses"] = int(inst.get("uses", 1)) - 1
		if int(inst["uses"]) <= 0:
			inventory.set_slot(i, null)
		else:
			inventory.set_slot(i, inst)
		say("砰！", 1.1)
		model.play_attack(0.18)
		_shoot_cd = ActorTuning.DOG_BOSS_SHOOT_COOLDOWN
		_melee_cd = maxf(_melee_cd, 0.35)
		if dist <= ActorTuning.DOG_BOSS_SHOOT_RANGE * 1.05:
			strike_player.emit(ActorTuning.DOG_BOSS_PISTOL_DAMAGE, ActorTuning.DOG_BOSS_PISTOL_STUN, global_position, ActorTuning.DOG_BOSS_PISTOL_KNOCK)
		return


func _target_pos() -> Vector3:
	if player_ref == null or not is_instance_valid(player_ref):
		return Vector3.ZERO
	var p: Vector3 = player_ref.global_position
	return Vector3(p.x, 0.0, p.z)


func charge_progress() -> float:
	match charge_kind:
		"shoot":
			return clampf(_phase_t / maxf(ActorTuning.DOG_BOSS_SHOOT_WINDUP, 0.01), 0.0, 1.0)
		"strike":
			return clampf(_phase_t / maxf(ActorTuning.DOG_BOSS_MELEE_WINDUP, 0.01), 0.0, 1.0)
		"bite":
			return clampf(_phase_t / maxf(ActorTuning.DOG_BOSS_BITE_WINDUP, 0.01), 0.0, 1.0)
	return -1.0


func _on_hit_react(_from_pos: Vector3, _silent: bool, died: bool) -> void:
	if died:
		return
	var first := not engaged
	engaged = true
	raise_alert_to(maxf(alert, 75.0))
	if first:
		say("敢对我动手？", 2.0)
	boss_provoked.emit(self)
	if hp <= ActorTuning.DOG_BOSS_DOG_HP_THRESHOLD:
		force_dog_form()


func _die() -> void:
	charge_kind = ""
	say("不……可能……", 2.2)
	super._die()


func debug_set_hp(value: float) -> void:
	hp = clampf(value, 1.0, max_hp)


func debug_ammo() -> int:
	return _pistol_uses()