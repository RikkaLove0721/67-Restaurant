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
	if model == null or dead:
		return
	if stun_timer > 0.0:
		return
	if _atk_cd > 0.0:
		_atk_cd -= delta
	match _state:
		"seated":
			if hatred >= ActorTuning.HATRED_TRIGGER:
				_stand_up()
		"chasing":
			_chase(delta)
		"returning":
			_return_home(delta)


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
		move_step(step_dir * WALK_SPEED * delta)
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
	move_step(dir * WALK_SPEED * delta)
	rotation.y = atan2(dir.x, dir.z)
	_bob_t += delta
	model.set_pose("walk")
	model.position.y = 0.0


func _on_hit_react(_from_pos: Vector3, silent: bool, died: bool) -> void:
	if died:
		return
	if silent:
		add_hatred(8.0)
		return
	if _state == "seated":
		hatred = maxf(hatred, ActorTuning.HATRED_TRIGGER + ActorTuning.HATRED_HIT_PROVOKE)
		hatred_idle = ActorTuning.HATRED_DECAY_DELAY
	else:
		hatred = maxf(0.0, hatred - ActorTuning.HATRED_HIT_BACK)
		hatred_idle = ActorTuning.HATRED_DECAY_DELAY
		if hatred < 8.0:
			hatred = 0.0
			_go_home()