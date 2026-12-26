class_name ManagerActor
extends NpcActor

## v0.14.0 首领: 店长艾慕杰. 500 血, 胖体低模.
## 一阶段在店内随机闲逛, 每隔 30 秒随机给一位食客加待用餐并配善意喊话, 不再追着玩家强行喂饭.
## 二阶段保留 67餐厅展开: 锁定太久没吃东西的食客(含玩家), 瞬移到其头顶压击并大幅提高周围其他人对该目标的仇恨值.

signal force_feed(count: int)
signal feed_random_requested
signal slam_attack(pos: Vector3, radius: float, damage: float, stun: float, knock: float)
signal phase_changed(phase: int)
signal boss_provoked(boss: NpcActor)

const HOME_POS := Vector3(-6.0, 0.0, 2.6)
const HOME_YAW := 90.0
const OFFICE_EXIT := Vector3(-2.35, 0.0, 2.75)
const WANDER_POINTS: Array[Vector3] = [
	Vector3(-2.35, 0.0, 2.75),
	Vector3(3.8, 0.0, 3.2),
	Vector3(8.6, 0.0, 3.0),
	Vector3(7.4, 0.0, 0.2),
	Vector3(5.8, 0.0, -3.4),
	Vector3(2.6, 0.0, -4.4),
	Vector3(-0.4, 0.0, -2.1),
	Vector3(-0.4, 0.0, -8.6),
	Vector3(-8.2, 0.0, -3.8),
	Vector3(-8.2, 0.0, -11.4),
	Vector3(14.8, 0.0, -3.4),
	Vector3(20.4, 0.0, -4.0),
	Vector3(20.4, 0.0, -11.4),
	Vector3(16.2, 0.0, -11.0),
]
const FRIENDLY_LINES := [
	"慢慢吃，不够再添，今天管饱。",
	"别客气，多吃一点才有力气。",
	"来，再添一道，趁热吃最香。",
	"客人吃得开心，我就放心了。",
]

var phase := 0
var engaged := false
var target_npc: NpcActor = null
var slam_target_npc: NpcActor = null
var _target_is_player := false
var _feed_cd := 0.0
var _slam_cd := 0.0
var _slam_t := 0.0
var _slam_active := false
var _slam_target := Vector3.ZERO
var _bob_t := 0.0
var _announced1 := false
var _announced2 := false
var _wander_i := -1
var _wander_pause := 0.0
var _wander_last_i := -1
var _line_i := 0


func setup() -> void:
	display_label = "店长 艾慕杰"
	max_hp = ActorTuning.MANAGER_BOSS_HP
	hp = max_hp
	model = ManagerModel.new()
	model.name = "Model"
	add_child(model)
	inventory = Inventory.new()
	global_position = HOME_POS
	rotation_degrees.y = HOME_YAW


func body_radius() -> float:
	return 0.58


func body_weight() -> float:
	return 3.4


func retaliate_speed() -> float:
	return 1.55


func engage_phase(target_phase: int) -> void:
	if dead:
		return
	var p := clampi(target_phase, 0, 2)
	if p <= phase:
		return
	phase = p
	engaged = true
	if phase == 1 and not _announced1:
		_announced1 = true
		_feed_cd = ActorTuning.MANAGER_FEED_COOLDOWN
		_wander_i = -1
		_wander_pause = 0.4
		say("大家慢慢吃，今天店里的招牌菜管够。", 2.8)
	if phase >= 2 and not _announced2:
		_announced2 = true
		_slam_active = false
		_slam_cd = ActorTuning.MANAGER_SLAM_FIRST_DELAY
		say("67 餐厅，展开！", 3.0)
	phase_changed.emit(phase)


func lock_to_player() -> void:
	if dead:
		return
	target_npc = null
	_target_is_player = true


func lock_to_npc(npc: NpcActor) -> void:
	if dead:
		return
	target_npc = npc
	_target_is_player = npc == null


func clear_phase2_target() -> void:
	target_npc = null
	_target_is_player = false


func has_lock_target() -> bool:
	if _target_is_player:
		return player_ref != null and is_instance_valid(player_ref)
	return target_npc != null and is_instance_valid(target_npc) and not target_npc.dead


func _process(delta: float) -> void:
	super._process(delta)
	if model == null or dead:
		return
	if conflict_busy:
		charge_kind = ""
		return
	if retaliating:
		_cancel_slam()
		return
	if _feed_cd > 0.0:
		_feed_cd = maxf(0.0, _feed_cd - delta)
	if _slam_cd > 0.0:
		_slam_cd = maxf(0.0, _slam_cd - delta)
	if game_ref != null and is_instance_valid(game_ref) and game_ref.has_method("_is_over") and game_ref.call("_is_over"):
		_cancel_slam()
		charge_kind = ""
		return
	if stun_timer > 0.0:
		_cancel_slam()
		charge_kind = ""
		model.set_pose("idle")
		return
	if not engaged:
		_hold_post(delta)
		return
	if phase >= 2 and _slam_active:
		_process_slam(delta)
		return
	if phase >= 2 and _slam_cd <= 0.0 and has_lock_target():
		_start_slam()
		return
	if phase == 1 and _feed_cd <= 0.0:
		_feed_cd = ActorTuning.MANAGER_FEED_COOLDOWN
		_say_friendly()
		feed_random_requested.emit()
	var speed := ActorTuning.MANAGER_WALK_SPEED if phase < 2 else ActorTuning.MANAGER_PHASE2_WALK_SPEED
	_process_wander(delta, speed)


func _say_friendly() -> void:
	var line := str(FRIENDLY_LINES[_line_i % FRIENDLY_LINES.size()])
	_line_i += 1
	say(line, 2.6)


func _hold_post(delta: float) -> void:
	charge_kind = ""
	if model.position.y != 0.0:
		model.position.y = move_toward(model.position.y, 0.0, delta * 8.0)
	rotation.y = lerp_angle(rotation.y, deg_to_rad(HOME_YAW), clampf(delta * 4.0, 0.0, 1.0))
	model.set_pose("idle")


func _process_wander(delta: float, speed: float) -> void:
	## 一阶段随机在店内闲逛; 二阶段未锁定目标时也用慢速闲逛等待下一位太久没吃的食客.
	charge_kind = ""
	if model.position.y != 0.0:
		model.position = Vector3.ZERO
	if _wander_pause > 0.0:
		_wander_pause = maxf(0.0, _wander_pause - delta)
		model.set_pose("idle")
		return
	if _wander_i < 0 or _wander_i >= WANDER_POINTS.size():
		_choose_wander_point()
	var goal: Vector3 = WANDER_POINTS[_wander_i]
	var flat := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var dist := flat.length()
	if dist <= 0.48:
		_wander_pause = ActorTuning.MANAGER_WANDER_PAUSE
		_wander_last_i = _wander_i
		_wander_i = -1
		model.set_pose("idle")
		return
	nav_step(goal, speed, delta)
	_bob_t += delta
	model.set_pose("walk")


func _choose_wander_point() -> void:
	if WANDER_POINTS.is_empty():
		_wander_i = -1
		return
	var pick := 0
	for _try in 8:
		pick = randi() % WANDER_POINTS.size()
		if pick != _wander_last_i:
			break
	_wander_i = pick


func _start_slam() -> void:
	if not has_lock_target():
		return
	_slam_active = true
	_slam_t = 0.0
	slam_target_npc = null
	if target_npc != null and is_instance_valid(target_npc) and not target_npc.dead:
		slam_target_npc = target_npc
		_slam_target = Vector3(target_npc.global_position.x, 0.0, target_npc.global_position.z)
	else:
		_slam_target = predict_player_pos(0.35)
	var landed := _resolve_ground(Vector3(_slam_target.x, 0.0, _slam_target.z))
	global_position = Vector3(landed.x, 0.0, landed.z)
	model.position = Vector3(0.0, ActorTuning.MANAGER_SLAM_HEIGHT, 0.0)
	model.set_pose("raise")
	var t := _target_pos()
	_face_flat(Vector3(t.x - global_position.x, 0.0, t.z - global_position.z))
	charge_kind = "manager_slam"
	say("67 餐厅，展开！", 1.8)


func _process_slam(delta: float) -> void:
	_slam_t += delta
	charge_kind = "manager_slam"
	model.position = Vector3(0.0, ActorTuning.MANAGER_SLAM_HEIGHT, 0.0)
	var t := _target_pos()
	if t != Vector3.ZERO:
		_face_flat(Vector3(t.x - global_position.x, 0.0, t.z - global_position.z))
	if _slam_t < ActorTuning.MANAGER_SLAM_WINDUP:
		return
	var land := Vector3(global_position.x, 0.0, global_position.z)
	model.position = Vector3.ZERO
	model.set_pose("idle")
	model.play_attack(0.35)
	charge_kind = ""
	_slam_active = false
	_slam_cd = ActorTuning.MANAGER_SLAM_INTERVAL
	slam_attack.emit(land, ActorTuning.MANAGER_SLAM_RADIUS, ActorTuning.MANAGER_SLAM_DAMAGE, ActorTuning.MANAGER_SLAM_STUN, ActorTuning.MANAGER_SLAM_KNOCK)
	slam_target_npc = null


func _cancel_slam() -> void:
	if _slam_active:
		_slam_active = false
		_slam_cd = maxf(_slam_cd, 2.5)
	if model != null:
		model.position = Vector3.ZERO


func _face_flat(flat: Vector3) -> void:
	if flat.length_squared() < 0.0001:
		return
	rotation.y = atan2(flat.x, flat.z)


func _target_pos() -> Vector3:
	if target_npc != null and is_instance_valid(target_npc) and not target_npc.dead:
		var tp: Vector3 = target_npc.global_position
		return Vector3(tp.x, 0.0, tp.z)
	if player_ref == null or not is_instance_valid(player_ref):
		return Vector3.ZERO
	var p: Vector3 = player_ref.global_position
	return Vector3(p.x, 0.0, p.z)


func charge_progress() -> float:
	if charge_kind != "manager_slam":
		return -1.0
	return clampf(_slam_t / maxf(ActorTuning.MANAGER_SLAM_WINDUP, 0.01), 0.0, 1.0)


func _on_hit_react(_from_pos: Vector3, _silent: bool, died: bool) -> void:
	## v0.14.0: 被玩家打不再自动进入一阶段, 由通用仇恨回击一次处理.
	if died:
		return


func _die() -> void:
	_cancel_slam()
	charge_kind = ""
	super._die()


func debug_slam_active() -> bool:
	return _slam_active


func debug_force_slam() -> void:
	if dead:
		return
	_slam_active = false
	_slam_cd = 0.0
	if not has_lock_target():
		lock_to_player()
	_start_slam()