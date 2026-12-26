class_name ManagerActor
extends NpcActor

## v0.10.0 首领: 店长艾慕杰. 500 血, 胖体低模, 平时在领导办公室值守.
## 一阶段走到玩家面前警告并强行加餐; 二阶段释放 67餐厅展开:
## 移速很慢, 但周期性瞬移到玩家头顶压击, 造成眩晕并大幅拉高周围人物的仇恨.

signal force_feed(count: int)
signal slam_attack(pos: Vector3, radius: float, damage: float, stun: float, knock: float)
signal phase_changed(phase: int)
signal boss_provoked(boss: NpcActor)

const HOME_POS := Vector3(-6.0, 0.0, 2.6)
const HOME_YAW := 90.0
const OFFICE_EXIT := Vector3(-2.35, 0.0, 2.75)

var phase := 0
var engaged := false
var _feed_cd := 0.0
var _slam_cd := 0.0
var _slam_t := 0.0
var _slam_active := false
var _slam_target := Vector3.ZERO
var _bob_t := 0.0
var _announced1 := false
var _announced2 := false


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
		_feed_cd = 0.0
		say("客人，浪费食物可不好……再给你加几道菜，慢慢吃。", 3.0)
	if phase >= 2 and not _announced2:
		_announced2 = true
		_slam_active = false
		_slam_cd = ActorTuning.MANAGER_SLAM_FIRST_DELAY
		say("67 餐厅，展开！", 3.0)
	phase_changed.emit(phase)


func _process(delta: float) -> void:
	super._process(delta)
	if model == null or dead:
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
	if _slam_active:
		_process_slam(delta)
		return
	if phase >= 2 and _slam_cd <= 0.0 and _target_pos() != Vector3.ZERO:
		_start_slam()
		return
	_process_chase(delta)


func _hold_post(delta: float) -> void:
	charge_kind = ""
	if model.position.y != 0.0:
		model.position.y = move_toward(model.position.y, 0.0, delta * 8.0)
	rotation.y = lerp_angle(rotation.y, deg_to_rad(HOME_YAW), clampf(delta * 4.0, 0.0, 1.0))
	model.set_pose("idle")


func _process_chase(delta: float) -> void:
	var target := _target_pos()
	if target == Vector3.ZERO:
		model.set_pose("idle")
		return
	charge_kind = ""
	if model.position.y != 0.0:
		model.position = Vector3.ZERO
	var flat_to := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	var dist := flat_to.length()
	if phase == 1 and dist <= ActorTuning.MANAGER_WARN_DIST and _feed_cd <= 0.0:
		_feed_cd = ActorTuning.MANAGER_FEED_COOLDOWN
		say("再给你加两道招牌菜，吃不完可别想走。", 2.8)
		force_feed.emit(ActorTuning.MANAGER_EXTRA_DISHES)
	var speed := ActorTuning.MANAGER_WALK_SPEED if phase < 2 else ActorTuning.MANAGER_PHASE2_WALK_SPEED
	if dist > 2.0:
		if _move_manager(target, speed, delta):
			_bob_t += delta
			model.set_pose("walk")
			return
	model.set_pose("idle")
	_face_flat(flat_to)


func _start_slam() -> void:
	_slam_active = true
	_slam_t = 0.0
	_slam_target = predict_player_pos(0.35)
	global_position = Vector3(_slam_target.x, 0.0, _slam_target.z)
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


func _cancel_slam() -> void:
	if _slam_active:
		_slam_active = false
		_slam_cd = maxf(_slam_cd, 2.5)
	if model != null:
		model.position = Vector3.ZERO


func _move_manager(target: Vector3, speed: float, delta: float) -> bool:
	var goal := Vector3(target.x, 0.0, target.z)
	var here2 := Vector2(global_position.x, global_position.z)
	var goal2 := Vector2(goal.x, goal.z)
	if RestaurantRoom.ZONE_OFFICE.has_point(here2) and not RestaurantRoom.ZONE_OFFICE.has_point(goal2):
		goal = OFFICE_EXIT
	var flat := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
	var d := flat.length()
	if d < 0.08:
		return false
	var dir := flat / d
	var step := minf(speed * delta, d)
	move_step(dir * step)
	_face_flat(dir)
	return true


func _face_flat(flat: Vector3) -> void:
	if flat.length_squared() < 0.0001:
		return
	rotation.y = atan2(flat.x, flat.z)


func _target_pos() -> Vector3:
	if player_ref == null or not is_instance_valid(player_ref):
		return Vector3.ZERO
	var p: Vector3 = player_ref.global_position
	return Vector3(p.x, 0.0, p.z)


func charge_progress() -> float:
	if charge_kind != "manager_slam":
		return -1.0
	return clampf(_slam_t / maxf(ActorTuning.MANAGER_SLAM_WINDUP, 0.01), 0.0, 1.0)


func _on_hit_react(_from_pos: Vector3, _silent: bool, died: bool) -> void:
	if died:
		return
	if phase == 0:
		engage_phase(1)
	boss_provoked.emit(self)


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
	_start_slam()