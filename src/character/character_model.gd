class_name CharacterModel
extends Node3D

## 低模人形角色. 脚底位于 y = 0, 身高约 1.82.
## 身体是一套共用低模网格 (LowpolyMesh 放样的八边截面体块), 换衣服靠重画图集贴图
## (ClothingTexture), 所以上衣, 下装, 肤色, 围裙都不需要单独建模.
## 只有厨师帽, 鸭舌帽, 眼镜, 口罩这类立体装饰是独立网格, 挂在头节点上跟随头部.
## 关节用 Node3D 层级表达: Hips -> Torso -> Head / ArmL -> ForearmL -> HandL, 以及双腿.
## 待机动画在 _process 里轻微摆动关节, 后续接入正式动作时可直接驱动同一批关节.

const SIDES := 8
const HEIGHT := 1.82

var animate_idle := true
## 程序化姿态: idle 待机 / sit 坐姿用餐 / carry 端盘行走 / carry_idle 端盘站立 /
## walk 走路 / run 跑步 / reach 双手前探 / raise 抬手蓄势 / crouch 下蹲落地后摇
var pose := "idle"
## v0.11.0: 0..1 的壮硕程度, 狗警卫人形态用来加宽胸腔, 手臂与站姿.
var buff := 0.0

## 一次性动作叠加层: attack 挥击 / hit 受击 / pounce 扑倒, 播放期间覆盖基础姿态, 播完自动回到 pose
var _action := ""
var _action_t := 0.0
var _action_dur := 0.0

var _body: Node3D
var _look: Dictionary = {}
var _mat_body: StandardMaterial3D
var _hips: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _forearm_l: Node3D
var _forearm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _shin_l: Node3D
var _shin_r: Node3D
var _foot_l: Node3D
var _foot_r: Node3D
var _time := 0.0


func set_look(look: Dictionary) -> void:
	_look = Clothing.resolve_look(look)
	_rebuild()


func get_look() -> Dictionary:
	return _look


func set_pose(p: String) -> void:
	pose = p


func play_attack(duration: float = 0.42) -> void:
	_action = "attack"
	_action_t = 0.0
	_action_dur = maxf(0.12, duration)


func play_hit(duration: float = 0.36) -> void:
	_action = "hit"
	_action_t = 0.0
	_action_dur = maxf(0.12, duration)


func play_pounce(duration: float = 1.2) -> void:
	## v0.11.0: 警卫扑倒三段动作: 下蹲蓄力 -> 向前飞扑 -> 落地后摇起身.
	_action = "pounce"
	_action_t = 0.0
	_action_dur = maxf(0.30, duration)


func set_buff(value: float) -> void:
	## v0.11.0: 设置壮硕程度并立刻刷新体块比例, 用于把狗警卫与普通警卫区分开.
	buff = clampf(value, 0.0, 1.0)
	_apply_buff()


func get_joint(joint_name: String) -> Node3D:
	match joint_name:
		"Torso":
			return _torso
		"Head":
			return _head
		"ArmL":
			return _arm_l
		"ArmR":
			return _arm_r
		"HandL":
			return _forearm_l
		"HandR":
			return _forearm_r
	return null


func is_playing_action() -> bool:
	return _action != ""


func _process(delta: float) -> void:
	if not animate_idle or _body == null:
		return
	_time += delta
	if _action != "":
		_action_t += delta
		var u := clampf(_action_t / _action_dur, 0.0, 1.0)
		if _action == "attack":
			_animate_attack(u)
		elif _action == "pounce":
			_animate_pounce(u)
		else:
			_animate_hit(u)
		if _action_t >= _action_dur:
			_action = ""
			_action_t = 0.0
			_action_dur = 0.0
			_body.position.y = 0.0
			if _hips != null:
				_hips.position.y = 1.0
				_hips.rotation = Vector3.ZERO
		return
	match pose:
		"wait_stand":
			_animate_stand(_time)
		"sit":
			_animate_sit(_time)
		"carry":
			_animate_carry(_time, true)
		"carry_idle":
			_animate_carry(_time, false)
		"walk":
			_animate_gait(_time, false)
		"run":
			_animate_gait(_time, true)
		"reach":
			_animate_reach(_time)
		"raise":
			_animate_raise(_time)
		"crouch":
			_animate_crouch(_time)
		_:
			_animate_stand(_time)


func _animate_stand(t: float) -> void:
	if _hips != null:
		_hips.position.y = 1.0
		_hips.rotation = Vector3.ZERO
	if _torso != null:
		_torso.rotation = Vector3(0.008 * sin(t * 1.5), 0.0, 0.0)
	if _head != null:
		_head.rotation = Vector3(0.012 * sin(t * 1.1 + 0.5), 0.05 * sin(t * 0.55), 0.0)
	if _arm_l != null:
		_arm_l.rotation = Vector3(sin(t * 1.3) * 0.045, 0.0, -0.10 + sin(t * 0.9) * 0.015)
	if _arm_r != null:
		_arm_r.rotation = Vector3(-sin(t * 1.3) * 0.045, 0.0, 0.10 - sin(t * 0.9) * 0.015)
	if _forearm_l != null:
		_forearm_l.rotation.x = -0.08 + sin(t * 1.3 + 0.3) * 0.03
	if _forearm_r != null:
		_forearm_r.rotation.x = -0.08 - sin(t * 1.3 + 0.3) * 0.03
	_reset_legs()


func _reset_legs() -> void:
	if _leg_l != null:
		_leg_l.rotation = Vector3.ZERO
		_leg_r.rotation = Vector3.ZERO
		_shin_l.rotation = Vector3.ZERO
		_shin_r.rotation = Vector3.ZERO
		_foot_l.rotation = Vector3.ZERO
		_foot_r.rotation = Vector3.ZERO


func _animate_sit(t: float) -> void:
	# 坐姿: 大腿前伸水平, 小腿垂下; 双臂交替把食物送向嘴边
	var eat_l := maxf(0.0, sin(t * 0.9))
	var eat_r := maxf(0.0, sin(t * 0.9 + PI))
	if _hips != null:
		_hips.position.y = 1.0
		_hips.rotation = Vector3.ZERO
	if _torso != null:
		_torso.rotation = Vector3(0.05 + 0.012 * sin(t * 1.2), 0.0, 0.0)
	if _head != null:
		_head.rotation = Vector3(-0.05 + 0.025 * sin(t * 1.1), 0.14 * sin(t * 0.47), 0.0)
	if _arm_l != null:
		_arm_l.rotation = Vector3(-0.58 - 0.40 * eat_l, 0.0, -0.15)
		_arm_r.rotation = Vector3(-0.58 - 0.40 * eat_r, 0.0, 0.15)
		_forearm_l.rotation.x = -0.92 - 0.52 * eat_l
		_forearm_r.rotation.x = -0.92 - 0.52 * eat_r
	_leg_l.rotation = Vector3(-1.48, 0.0, 0.06)
	_leg_r.rotation = Vector3(-1.48, 0.0, -0.06)
	_shin_l.rotation = Vector3(1.42, 0.0, 0.0)
	_shin_r.rotation = Vector3(1.42, 0.0, 0.0)
	_foot_l.rotation = Vector3(0.06, 0.0, 0.0)
	_foot_r.rotation = Vector3(0.06, 0.0, 0.0)


func _animate_carry(t: float, walking: bool) -> void:
	# 端盘: 双臂前伸托盘, 行走时双腿交替前后摆动
	if _hips != null:
		_hips.position.y = 1.0
		_hips.rotation = Vector3.ZERO
	if _torso != null:
		_torso.rotation = Vector3(0.035, 0.0, 0.0)
	if _head != null:
		_head.rotation = Vector3(-0.02, 0.05 * sin(t * 0.7), 0.0)
	if _arm_l != null:
		_arm_l.rotation = Vector3(-0.96, 0.0, -0.17)
		_arm_r.rotation = Vector3(-0.96, 0.0, 0.17)
		_forearm_l.rotation.x = -0.86
		_forearm_r.rotation.x = -0.86
	if walking:
		var raw := sin(t * 7.4)
		var sw := raw * 0.52
		_leg_l.rotation = Vector3(sw, 0.0, 0.0)
		_leg_r.rotation = Vector3(-sw, 0.0, 0.0)
		_shin_l.rotation = Vector3(0.42 * maxf(0.0, -raw), 0.0, 0.0)
		_shin_r.rotation = Vector3(0.42 * maxf(0.0, raw), 0.0, 0.0)
		_foot_l.rotation = Vector3.ZERO
		_foot_r.rotation = Vector3.ZERO
	else:
		_reset_legs()


func _animate_gait(t: float, running: bool) -> void:
	# 走路 / 跑步: 髋部随步频上下起伏并轻微侧摆, 双腿交替前后摆动 + 屈膝, 手臂与对侧腿反向摆动
	var freq := 10.6 if running else 7.2
	var phase := t * freq
	var raw := sin(phase)
	var amp := 0.86 if running else 0.52
	var sw := raw * amp
	var lean := 0.30 if running else 0.10
	var arm_amp := 0.95 if running else 0.52
	if _hips != null:
		_hips.position.y = 1.0 - (0.055 if running else 0.030) * absf(cos(phase))
		_hips.rotation = Vector3(0.0, 0.07 * raw, 0.025 * raw)
	if _torso != null:
		_torso.rotation = Vector3(lean + 0.03 * sin(phase * 2.0), -0.10 * raw, 0.0)
	if _head != null:
		_head.rotation = Vector3(-lean * 0.72 + 0.02 * sin(phase * 2.0), 0.04 * raw, 0.0)
	if _arm_l != null and _arm_r != null:
		# 左腿向前时左臂向后摆 (手臂前摆为负向旋转)
		_arm_l.rotation = Vector3(sw * arm_amp * 0.95, 0.0, -0.12)
		_arm_r.rotation = Vector3(-sw * arm_amp * 0.95, 0.0, 0.12)
		_forearm_l.rotation.x = (-1.25 if running else -0.30) - (0.35 if running else 0.18) * maxf(0.0, raw)
		_forearm_r.rotation.x = (-1.25 if running else -0.30) - (0.35 if running else 0.18) * maxf(0.0, -raw)
	if _leg_l != null and _leg_r != null:
		_leg_l.rotation = Vector3(sw, 0.0, 0.0)
		_leg_r.rotation = Vector3(-sw, 0.0, 0.0)
		_shin_l.rotation = Vector3((0.78 if running else 0.42) * maxf(0.0, -raw), 0.0, 0.0)
		_shin_r.rotation = Vector3((0.78 if running else 0.42) * maxf(0.0, raw), 0.0, 0.0)
		_foot_l.rotation = Vector3(0.12 * raw, 0.0, 0.0)
		_foot_r.rotation = Vector3(-0.12 * raw, 0.0, 0.0)


func _animate_reach(t: float) -> void:
	# 双手前探: 强行喂饭 / 扣押时双臂伸向对方, 带轻微抖动
	var shake := 0.04 * sin(t * 17.0)
	if _hips != null:
		_hips.position.y = 1.0
		_hips.rotation = Vector3.ZERO
	if _torso != null:
		_torso.rotation = Vector3(0.14 + shake, 0.05 * sin(t * 2.2), 0.0)
	if _head != null:
		_head.rotation = Vector3(-0.08, 0.03 * sin(t * 1.7), 0.0)
	if _arm_l != null and _arm_r != null:
		_arm_l.rotation = Vector3(-1.18 + shake, 0.0, -0.10)
		_arm_r.rotation = Vector3(-1.18 - shake, 0.0, 0.10)
		_forearm_l.rotation.x = -0.42 + shake
		_forearm_r.rotation.x = -0.42 - shake
	if _leg_l != null:
		_leg_l.rotation = Vector3(-0.16, 0.0, 0.05)
		_leg_r.rotation = Vector3(0.18, 0.0, -0.05)
		_shin_l.rotation = Vector3(0.22, 0.0, 0.0)
		_shin_r.rotation = Vector3(0.16, 0.0, 0.0)
		_foot_l.rotation = Vector3.ZERO
		_foot_r.rotation = Vector3.ZERO


func _animate_raise(t: float) -> void:
	# 挥击前摇: 右手高举蓄势, 左手护在身前, 身体后仰微颤
	if _hips != null:
		_hips.position.y = 1.0
		_hips.rotation = Vector3.ZERO
	if _torso != null:
		_torso.rotation = Vector3(-0.14 + 0.02 * sin(t * 14.0), -0.16, 0.0)
	if _head != null:
		_head.rotation = Vector3(0.06, 0.10, 0.0)
	if _arm_r != null:
		_arm_r.rotation = Vector3(-2.55 + 0.06 * sin(t * 18.0), 0.0, 0.22)
		_forearm_r.rotation.x = -0.55
	if _arm_l != null:
		_arm_l.rotation = Vector3(-0.70, 0.0, -0.16)
		_forearm_l.rotation.x = -1.05
	if _leg_l != null:
		_leg_l.rotation = Vector3(-0.20, 0.0, 0.06)
		_leg_r.rotation = Vector3(0.26, 0.0, -0.06)
		_shin_l.rotation = Vector3(0.24, 0.0, 0.0)
		_shin_r.rotation = Vector3(0.18, 0.0, 0.0)
		_foot_l.rotation = Vector3.ZERO
		_foot_r.rotation = Vector3.ZERO


func _animate_attack(u: float) -> void:
	# 挥击: 前段高举蓄力, 中段向前下方劈落, 之后收招回位; 躯干先扭后压
	var wind := clampf(u / 0.34, 0.0, 1.0)
	var strike := clampf((u - 0.34) / 0.28, 0.0, 1.0)
	strike = strike * strike * (3.0 - 2.0 * strike)
	var rec := clampf((u - 0.62) / 0.38, 0.0, 1.0)
	var arm_x := lerpf(0.0, -2.60, wind)
	arm_x = lerpf(arm_x, -0.50, strike)
	arm_x = lerpf(arm_x, 0.0, rec)
	var twist := lerpf(0.0, -0.34, wind)
	twist = lerpf(twist, 0.30, strike)
	twist = lerpf(twist, 0.0, rec)
	var lean := lerpf(0.0, -0.12, wind)
	lean = lerpf(lean, 0.30, strike)
	lean = lerpf(lean, 0.0, rec)
	var bend := lerpf(0.0, 0.42, wind)
	bend = lerpf(bend, 0.22, strike)
	bend = lerpf(bend, 0.0, rec)
	if _hips != null:
		_hips.position.y = 1.0 - 0.035 * strike
		_hips.rotation = Vector3(0.0, twist * 0.45, 0.0)
	if _torso != null:
		_torso.rotation = Vector3(lean, twist, 0.0)
	if _head != null:
		_head.rotation = Vector3(-lean * 0.5, -twist * 0.5, 0.0)
	if _arm_r != null:
		_arm_r.rotation = Vector3(arm_x, -0.18 * strike, 0.18)
		if rec < 0.5:
			_forearm_r.rotation.x = lerpf(-0.50, -bend, maxf(wind, strike))
		else:
			_forearm_r.rotation.x = lerpf(-0.25, 0.0, rec)
	if _arm_l != null:
		if rec < 0.5:
			_arm_l.rotation = Vector3(lerpf(-0.25, -0.85, maxf(wind, strike)), 0.0, -0.16)
		else:
			_arm_l.rotation = Vector3(lerpf(-0.60, 0.0, rec), 0.0, -0.16)
		_forearm_l.rotation.x = -0.75
	if _leg_l != null:
		var stance := maxf(wind, strike * (1.0 - rec))
		_leg_l.rotation = Vector3(-0.22 * stance, 0.0, 0.06)
		_leg_r.rotation = Vector3(0.26 * stance, 0.0, -0.06)
		_shin_l.rotation = Vector3(0.22, 0.0, 0.0)
		_shin_r.rotation = Vector3(0.20, 0.0, 0.0)
		_foot_l.rotation = Vector3.ZERO
		_foot_r.rotation = Vector3.ZERO


func _animate_hit(u: float) -> void:
	# 受击: 上身后仰扭闪, 头一偏, 双臂外甩, 膝盖微屈, 随后回弹
	var k := sin(u * PI)
	if u > 0.55:
		k *= 1.0 - (u - 0.55) * 1.5
	if _hips != null:
		_hips.position.y = 1.0 - 0.03 * k
		_hips.rotation = Vector3(0.0, 0.10 * k, 0.05 * k)
	if _torso != null:
		_torso.rotation = Vector3(-0.30 * k, 0.22 * k, 0.06 * k)
	if _head != null:
		_head.rotation = Vector3(-0.28 * k, -0.18 * k, 0.10 * k)
	if _arm_l != null and _arm_r != null:
		_arm_l.rotation = Vector3(0.30 * k, 0.0, -0.55 * k - 0.10)
		_arm_r.rotation = Vector3(0.30 * k, 0.0, 0.55 * k + 0.10)
		_forearm_l.rotation.x = -0.55 * k - 0.08
		_forearm_r.rotation.x = -0.55 * k - 0.08
	if _leg_l != null:
		_leg_l.rotation = Vector3(-0.22 * k, 0.0, 0.05)
		_leg_r.rotation = Vector3(0.12 * k, 0.0, -0.05)
		_shin_l.rotation = Vector3(0.34 * k, 0.0, 0.0)
		_shin_r.rotation = Vector3(0.26 * k, 0.0, 0.0)
		_foot_l.rotation = Vector3.ZERO
		_foot_r.rotation = Vector3.ZERO


func _animate_crouch(t: float) -> void:
	## 下蹲落地姿态: 髋部下沉, 屈膝, 上身前倾, 双臂垂在身侧微晃.
	var sway := 0.02 * sin(t * 4.5)
	if _hips != null:
		_hips.position.y = 0.72 + 0.008 * sin(t * 3.2)
		_hips.rotation = Vector3.ZERO
	if _torso != null:
		_torso.rotation = Vector3(0.34 + sway, 0.0, 0.0)
	if _head != null:
		_head.rotation = Vector3(-0.20, 0.05 * sin(t * 1.3), 0.0)
	if _arm_l != null and _arm_r != null:
		_arm_l.rotation = Vector3(-0.42 + sway, 0.0, -0.22)
		_arm_r.rotation = Vector3(-0.42 - sway, 0.0, 0.22)
		_forearm_l.rotation.x = -0.58
		_forearm_r.rotation.x = -0.58
	if _leg_l != null:
		_leg_l.rotation = Vector3(-0.72, 0.0, 0.10)
		_leg_r.rotation = Vector3(-0.72, 0.0, -0.10)
		_shin_l.rotation = Vector3(1.18, 0.0, 0.0)
		_shin_r.rotation = Vector3(1.18, 0.0, 0.0)
		_foot_l.rotation = Vector3(-0.32, 0.0, 0.0)
		_foot_r.rotation = Vector3(-0.32, 0.0, 0.0)


func _animate_pounce(u: float) -> void:
	## 扑倒: 0..0.30 下蹲蓄力, 0.30..0.56 蹬地飞扑双臂前伸, 0.56..1 落地屈膝后摇起身.
	var wind := clampf(u / 0.30, 0.0, 1.0)
	var dash := clampf((u - 0.30) / 0.26, 0.0, 1.0)
	dash = dash * dash * (3.0 - 2.0 * dash)
	var rec := clampf((u - 0.56) / 0.44, 0.0, 1.0)
	rec = rec * rec * (3.0 - 2.0 * rec)
	var crouch := lerpf(0.0, 1.0, wind)
	crouch = lerpf(crouch, 0.10, dash)
	crouch = lerpf(crouch, 1.0, rec)
	if _hips != null:
		_hips.position.y = lerpf(1.0, 0.70, crouch)
		_hips.rotation = Vector3(-0.10 * dash, 0.0, 0.0)
	var lean := 0.48 * crouch + 0.36 * dash
	if _torso != null:
		_torso.rotation = Vector3(lean, 0.0, 0.0)
	if _head != null:
		_head.rotation = Vector3(-lean * 0.55, 0.0, 0.0)
	if _arm_l != null and _arm_r != null:
		var arm_x := lerpf(0.0, 0.62, wind)
		arm_x = lerpf(arm_x, -1.62, dash)
		arm_x = lerpf(arm_x, -0.38, rec)
		_arm_l.rotation = Vector3(arm_x, 0.0, -0.20 - 0.10 * dash)
		_arm_r.rotation = Vector3(arm_x, 0.0, 0.20 + 0.10 * dash)
		_forearm_l.rotation.x = lerpf(-0.20, -0.10, dash) - 0.35 * rec
		_forearm_r.rotation.x = lerpf(-0.20, -0.10, dash) - 0.35 * rec
	if _leg_l != null:
		var leg_back := lerpf(-0.78, 0.50, dash)
		leg_back = lerpf(leg_back, -0.72, rec)
		_leg_l.rotation = Vector3(leg_back, 0.0, 0.10)
		_leg_r.rotation = Vector3(leg_back, 0.0, -0.10)
		var knee := lerpf(1.24, 0.16, dash)
		knee = lerpf(knee, 1.18, rec)
		_shin_l.rotation = Vector3(knee, 0.0, 0.0)
		_shin_r.rotation = Vector3(knee, 0.0, 0.0)
		_foot_l.rotation = Vector3(-0.32 * crouch, 0.0, 0.0)
		_foot_r.rotation = Vector3(-0.32 * crouch, 0.0, 0.0)


func _apply_buff() -> void:
	if _torso != null:
		_torso.scale = Vector3(1.0 + 0.30 * buff, 1.0 + 0.04 * buff, 1.0 + 0.36 * buff)
	if _arm_l != null:
		_arm_l.scale = Vector3(1.0 + 0.34 * buff, 1.0, 1.0 + 0.34 * buff)
	if _arm_r != null:
		_arm_r.scale = Vector3(1.0 + 0.34 * buff, 1.0, 1.0 + 0.34 * buff)
	if _forearm_l != null:
		_forearm_l.scale = Vector3(1.0 + 0.26 * buff, 1.0, 1.0 + 0.26 * buff)
	if _forearm_r != null:
		_forearm_r.scale = Vector3(1.0 + 0.26 * buff, 1.0, 1.0 + 0.26 * buff)
	if _head != null:
		_head.scale = Vector3.ONE * (1.0 + 0.05 * buff)
	if _leg_l != null:
		_leg_l.position.x = -0.092 * (1.0 + 0.22 * buff)
		_leg_l.scale = Vector3(1.0 + 0.16 * buff, 1.0, 1.0 + 0.16 * buff)
	if _leg_r != null:
		_leg_r.position.x = 0.092 * (1.0 + 0.22 * buff)
		_leg_r.scale = Vector3(1.0 + 0.16 * buff, 1.0, 1.0 + 0.16 * buff)


func _rebuild() -> void:
	if _body != null:
		remove_child(_body)
		_body.queue_free()
	_action = ""
	_action_t = 0.0
	_action_dur = 0.0
	_time = 0.0
	_body = Node3D.new()
	add_child(_body)

	_mat_body = StandardMaterial3D.new()
	_mat_body.albedo_texture = ClothingTexture.build(_look)
	_mat_body.roughness = 0.86
	_mat_body.metallic = 0.0
	_mat_body.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_body.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var hand_rect := ClothingTexture.hand_rect(Clothing.by_id("upper", str(_look.get("upper", ""))))

	var hips := _joint(_body, "Hips", Vector3(0.0, 1.0, 0.0))
	_hips = hips
	# 骨盆
	_add_loft(hips, [[0.045, 0.157, 0.104, 0.0], [-0.03, 0.172, 0.113, 0.0], [-0.105, 0.150, 0.100, 0.0]], ClothingTexture.PANTS_RECT, true, true)

	# 躯干 (上装)
	_torso = _joint(hips, "Torso", Vector3.ZERO)
	_add_loft(_torso, [
		[0.47, 0.200, 0.116, 0.0],
		[0.41, 0.228, 0.132, 0.0],
		[0.27, 0.210, 0.128, 0.0],
		[0.10, 0.172, 0.110, 0.0],
		[0.0, 0.158, 0.104, 0.0],
	], ClothingTexture.TORSO_RECT, true, true)

	# 颈与头
	_add_loft(_torso, [[0.56, 0.048, 0.048, 0.0], [0.45, 0.053, 0.053, 0.0]], ClothingTexture.SKIN_RECT, false, false)
	_head = _joint(_torso, "Head", Vector3(0.0, 0.55, 0.0))
	_add_loft(_head, [
		[0.27, 0.030, 0.030, 0.0],
		[0.24, 0.080, 0.088, 0.0],
		[0.17, 0.106, 0.112, 0.0],
		[0.08, 0.108, 0.114, 0.0],
		[0.01, 0.090, 0.096, 0.0],
		[-0.03, 0.060, 0.070, 0.0],
	], ClothingTexture.HEAD_RECT, true, true)

	# 左臂
	_arm_l = _joint(_torso, "ArmL", Vector3(-0.235, 0.425, 0.0))
	_add_loft(_arm_l, [[0.035, 0.046, 0.052, 0.0], [0.0, 0.064, 0.068, 0.0], [-0.14, 0.058, 0.060, 0.0], [-0.29, 0.050, 0.052, 0.0]], ClothingTexture.SLEEVE_RECT, true, true)
	_forearm_l = _joint(_arm_l, "ForearmL", Vector3(0.0, -0.29, 0.0))
	_add_loft(_forearm_l, [[0.01, 0.049, 0.051, 0.0], [-0.14, 0.044, 0.046, 0.0], [-0.25, 0.038, 0.040, 0.0]], ClothingTexture.SLEEVE_RECT, false, true)
	var hand_l := _joint(_forearm_l, "HandL", Vector3(0.0, -0.25, 0.0))
	_add_loft(hand_l, [[0.0, 0.044, 0.036, 0.0], [-0.06, 0.050, 0.040, 0.005], [-0.125, 0.036, 0.030, 0.005]], hand_rect, true, true)

	# 右臂
	_arm_r = _joint(_torso, "ArmR", Vector3(0.235, 0.425, 0.0))
	_add_loft(_arm_r, [[0.035, 0.046, 0.052, 0.0], [0.0, 0.064, 0.068, 0.0], [-0.14, 0.058, 0.060, 0.0], [-0.29, 0.050, 0.052, 0.0]], ClothingTexture.SLEEVE_RECT, true, true)
	_forearm_r = _joint(_arm_r, "ForearmR", Vector3(0.0, -0.29, 0.0))
	_add_loft(_forearm_r, [[0.01, 0.049, 0.051, 0.0], [-0.14, 0.044, 0.046, 0.0], [-0.25, 0.038, 0.040, 0.0]], ClothingTexture.SLEEVE_RECT, false, true)
	var hand_r := _joint(_forearm_r, "HandR", Vector3(0.0, -0.25, 0.0))
	_add_loft(hand_r, [[0.0, 0.044, 0.036, 0.0], [-0.06, 0.050, 0.040, 0.005], [-0.125, 0.036, 0.030, 0.005]], hand_rect, true, true)

	# 左腿
	var leg_l := _joint(hips, "LegL", Vector3(-0.092, -0.08, 0.0))
	_leg_l = leg_l
	_add_loft(leg_l, [[0.03, 0.090, 0.094, 0.0], [-0.20, 0.081, 0.086, 0.0], [-0.42, 0.070, 0.074, 0.0]], ClothingTexture.PANTS_RECT, true, true)
	var shin_l := _joint(leg_l, "ShinL", Vector3(0.0, -0.42, 0.0))
	_shin_l = shin_l
	_add_loft(shin_l, [[0.01, 0.068, 0.072, 0.0], [-0.20, 0.060, 0.063, 0.0], [-0.41, 0.047, 0.049, 0.0]], ClothingTexture.PANTS_RECT, false, true)
	var foot_l := _joint(shin_l, "FootL", Vector3(0.0, -0.41, 0.0))
	_foot_l = foot_l
	_add_loft(foot_l, [[0.0, 0.052, 0.090, 0.050], [-0.045, 0.057, 0.125, 0.050], [-0.09, 0.055, 0.130, 0.050]], ClothingTexture.SHOE_RECT, true, true)

	# 右腿
	var leg_r := _joint(hips, "LegR", Vector3(0.092, -0.08, 0.0))
	_leg_r = leg_r
	_add_loft(leg_r, [[0.03, 0.090, 0.094, 0.0], [-0.20, 0.081, 0.086, 0.0], [-0.42, 0.070, 0.074, 0.0]], ClothingTexture.PANTS_RECT, true, true)
	var shin_r := _joint(leg_r, "ShinR", Vector3(0.0, -0.42, 0.0))
	_shin_r = shin_r
	_add_loft(shin_r, [[0.01, 0.068, 0.072, 0.0], [-0.20, 0.060, 0.063, 0.0], [-0.41, 0.047, 0.049, 0.0]], ClothingTexture.PANTS_RECT, false, true)
	var foot_r := _joint(shin_r, "FootR", Vector3(0.0, -0.41, 0.0))
	_foot_r = foot_r
	_add_loft(foot_r, [[0.0, 0.052, 0.090, 0.050], [-0.045, 0.057, 0.125, 0.050], [-0.09, 0.055, 0.130, 0.050]], ClothingTexture.SHOE_RECT, true, true)

	_build_deco(Clothing.by_id("deco", str(_look.get("deco", "none"))))

	# 初始站姿: 手臂微微外张, 手肘略弯
	_arm_l.rotation.z = -0.10
	_arm_r.rotation.z = 0.10
	_forearm_l.rotation.x = -0.08
	_forearm_r.rotation.x = -0.08
	_apply_buff()


func _build_deco(item: Dictionary) -> void:
	## item 是 Clothing.deco 里的单品字典; 旧单品没有 style 字段时用 id 当样式名, 颜色缺省沿用原配色.
	var deco_id := str(item.get("id", "none"))
	var style := str(item.get("style", deco_id))
	match style:
		"chefHat":
			var white := _solid(Color("f7f9fb"), 0.9)
			var band := _solid(Color("e4e9ee"), 0.9)
			_deco_loft(_head, [[0.26, 0.104, 0.106, 0.0], [0.36, 0.104, 0.106, 0.0], [0.40, 0.100, 0.102, 0.0]], band)
			_deco_loft(_head, [[0.40, 0.100, 0.102, 0.0], [0.46, 0.152, 0.154, 0.0], [0.53, 0.140, 0.142, 0.0], [0.57, 0.082, 0.084, 0.0], [0.585, 0.022, 0.022, 0.0]], white)
		"cap":
			var fabric_col: Color = item.get("color", Color("2f4a68"))
			var fabric := _solid(fabric_col, 0.88)
			var fabric_dark := _solid(fabric_col.darkened(0.22), 0.88)
			_deco_loft(_head, [[0.26, 0.112, 0.114, 0.0], [0.30, 0.115, 0.118, 0.0], [0.37, 0.109, 0.113, 0.0], [0.41, 0.080, 0.084, 0.0], [0.43, 0.022, 0.022, 0.0]], fabric)
			var brim := _box(_head, Vector3(0.20, 0.018, 0.16), Vector3(0.0, 0.275, 0.155), fabric_dark)
			brim.rotation_degrees = Vector3(8.0, 0.0, 0.0)
			_box(_head, Vector3(0.036, 0.036, 0.012), Vector3(0.0, 0.30, 0.118), fabric_dark)
		"glasses":
			var frame_col: Color = item.get("color", Color("1c242c"))
			var frame := _solid(frame_col, 0.45, 0.2)
			var eye_y := 0.105
			for sx in [-1.0, 1.0]:
				_box(_head, Vector3(0.082, 0.010, 0.014), Vector3(sx * 0.050, eye_y + 0.032, 0.116), frame)
				_box(_head, Vector3(0.082, 0.010, 0.014), Vector3(sx * 0.050, eye_y - 0.032, 0.116), frame)
				_box(_head, Vector3(0.010, 0.070, 0.014), Vector3(sx * 0.050 - 0.041, eye_y, 0.116), frame)
				_box(_head, Vector3(0.010, 0.070, 0.014), Vector3(sx * 0.050 + 0.041, eye_y, 0.116), frame)
				_box(_head, Vector3(0.010, 0.010, 0.14), Vector3(sx * 0.094, eye_y + 0.025, 0.055), frame)
			_box(_head, Vector3(0.022, 0.010, 0.014), Vector3(0.0, eye_y, 0.116), frame)
		"mask":
			var cloth_col: Color = item.get("color", Color("e9eef2"))
			var cloth := _solid(cloth_col, 0.9)
			var strap := _solid(cloth_col.darkened(0.10), 0.9)
			_box(_head, Vector3(0.16, 0.105, 0.032), Vector3(0.0, 0.048, 0.108), cloth)
			for sx in [-1.0, 1.0]:
				_box(_head, Vector3(0.012, 0.085, 0.14), Vector3(sx * 0.094, 0.058, 0.030), strap)
		"beanie":
			var wool_col: Color = item.get("color", Color("2f4a68"))
			var wool := _solid(wool_col, 0.95)
			var fold := _solid(wool_col.darkened(0.16), 0.95)
			var pom := _solid(wool_col.lightened(0.38), 0.96)
			_deco_loft(_head, [[0.235, 0.110, 0.113, 0.0], [0.285, 0.116, 0.119, 0.0], [0.345, 0.113, 0.116, 0.0]], fold)
			_deco_loft(_head, [[0.345, 0.110, 0.113, 0.0], [0.405, 0.098, 0.101, 0.0], [0.455, 0.062, 0.064, 0.0], [0.478, 0.020, 0.020, 0.0]], wool)
			var pom_mi := _ball(_head, 0.036, Vector3(0.0, 0.50, 0.0), pom)
			pom_mi.scale = Vector3(1.0, 0.9, 1.0)
		"beret":
			var felt_col: Color = item.get("color", Color("8a3b45"))
			var felt := _solid(felt_col, 0.92)
			var felt_dark := _solid(felt_col.darkened(0.18), 0.92)
			_deco_loft(_head, [[0.255, 0.110, 0.114, 0.0], [0.285, 0.116, 0.120, 0.0]], felt_dark)
			_deco_loft(_head, [[0.285, 0.126, 0.130, 0.004], [0.335, 0.142, 0.148, 0.014], [0.385, 0.128, 0.134, 0.020], [0.415, 0.070, 0.074, 0.022], [0.432, 0.018, 0.018, 0.022]], felt)
			_box(_head, Vector3(0.016, 0.040, 0.016), Vector3(0.0, 0.448, 0.024), felt_dark)
		"guardCap":
			# 狗耳保安帽: 藏青大檐帽 + 金盾帽徽 + 帽顶两侧竖起的德牧耳朵
			var navy := _solid(Color("263e63"), 0.82)
			var navy_dark := _solid(Color("182a47"), 0.84)
			var gold := _solid(Color("e8c04a"), 0.42, 0.45)
			var ear_col := _solid(Color("2b2420"), 0.86)
			var ear_inner := _solid(Color("c6884b"), 0.86)
			_deco_loft(_head, [[0.235, 0.118, 0.120, 0.0], [0.305, 0.126, 0.130, 0.0], [0.385, 0.166, 0.172, 0.012], [0.415, 0.156, 0.162, 0.012]], navy)
			var brim2 := _box(_head, Vector3(0.24, 0.022, 0.15), Vector3(0.0, 0.262, 0.165), navy_dark)
			brim2.rotation_degrees = Vector3(8.0, 0.0, 0.0)
			_box(_head, Vector3(0.066, 0.066, 0.022), Vector3(0.0, 0.34, 0.172), gold)
			_box(_head, Vector3(0.032, 0.032, 0.020), Vector3(0.0, 0.34, 0.184), _solid(Color("b98b22"), 0.5, 0.4))
			for sx in [-1.0, 1.0]:
				var ear := Node3D.new()
				ear.position = Vector3(sx * 0.098, 0.375, -0.012)
				ear.rotation_degrees = Vector3(0.0, 0.0, -sx * 18.0)
				_head.add_child(ear)
				_deco_loft(ear, [[0.155, 0.016, 0.022, 0.0], [0.075, 0.068, 0.052, 0.0], [0.0, 0.062, 0.046, 0.0]], ear_col)
				_deco_loft(ear, [[0.11, 0.008, 0.010, 0.018], [0.05, 0.034, 0.016, 0.018], [0.02, 0.030, 0.015, 0.018]], ear_inner)


func _ball(parent: Node3D, radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


func _joint(parent: Node3D, node_name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


func _rings(rows: Array) -> Array:
	var rings: Array = []
	for row in rows:
		rings.append(Vector4(float(row[0]), float(row[1]), float(row[2]), float(row[3]) if row.size() > 3 else 0.0))
	return rings


func _add_loft(parent: Node3D, rows: Array, px_rect: Rect2i, cap_top: bool, cap_bottom: bool) -> MeshInstance3D:
	var mesh := LowpolyMesh.loft(_rings(rows), SIDES, ClothingTexture.uv_of(px_rect), cap_top, cap_bottom)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat_body
	parent.add_child(mi)
	return mi


func _deco_loft(parent: Node3D, rows: Array, material: Material) -> MeshInstance3D:
	var mesh := LowpolyMesh.loft(_rings(rows), SIDES, Rect2(0.5, 0.5, 0.01, 0.01), true, true)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	return mi


func _solid(color: Color, roughness: float = 0.86, metallic: float = 0.02) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi