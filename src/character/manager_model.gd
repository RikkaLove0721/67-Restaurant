class_name ManagerModel
extends Node3D

## 店长艾慕杰: 独立胖体低模, 脚底位于 y = 0, 身高约 2.0m, 最宽约 1.4m.
## 全身被浅红色蛛网皮衣封死: 头套, 躯干, 大肚, 四肢和皮手套共用一张运行时图集,
## 没有拉链与开口, 不露任何皮肤; 黑墨镜与金色名牌是独立挂件.
## 叉腰站姿由肩, 肘, 腕三个关节的固定角度摆出, 待机动画只做轻微呼吸与晃动.

const SIDES := 10
## 上臂外撑约 40 度让肘部落到肚子两侧, 前臂几乎竖直向下, 手套贴着腰际肚皮
const ARM_OUT := 0.70
const FOREARM_IN := 0.85
const HAND_IN := 0.35
const ARM_FWD := -0.10
const FOREARM_FWD := -0.30

var animate_idle := true

var _body: Node3D
var _torso: Node3D
var _head: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _forearm_l: Node3D
var _forearm_r: Node3D
var _time := 0.0
var _pose := "idle"
var _lunge_t := 0.0
var _hit_t := 0.0


func _ready() -> void:
	_rebuild()


func set_pose(pose: String) -> void:
	_pose = pose


func play_attack(duration: float = 0.35) -> void:
	_lunge_t = maxf(0.05, duration)


func play_hit(duration: float = 0.28) -> void:
	_hit_t = maxf(0.05, duration)


func get_pose() -> String:
	return _pose


func _process(delta: float) -> void:
	if _lunge_t > 0.0:
		_lunge_t = maxf(0.0, _lunge_t - delta)
	if _hit_t > 0.0:
		_hit_t = maxf(0.0, _hit_t - delta)
	if not animate_idle or _body == null:
		return
	_time += delta
	var walking := _pose == "walk" or _pose == "run"
	if walking:
		_body.position.y = 0.045 * absf(sin(_time * 7.5))
	else:
		_body.position.y = move_toward(_body.position.y, 0.0, delta * 0.3)
	var lean := 0.0
	if _hit_t > 0.0:
		lean = -0.22 * sin(_hit_t * 16.0)
	elif _lunge_t > 0.0:
		lean = 0.24 * sin(_lunge_t * 14.0)
	_body.rotation.x = move_toward(_body.rotation.x, lean, delta * 5.0)
	if _torso != null:
		_torso.rotation = Vector3(0.012 * sin(_time * 1.35), 0.0, 0.008 * sin(_time * 0.9))
	if _head != null:
		_head.rotation = Vector3(0.018 * sin(_time * 1.1 + 0.4), 0.07 * sin(_time * 0.55), 0.0)
	if _arm_l != null:
		_arm_l.rotation.z = -ARM_OUT + 0.014 * sin(_time * 1.2)
		if walking:
			_arm_l.rotation.x = 0.28 * sin(_time * 7.5)
		elif _lunge_t > 0.0:
			_arm_l.rotation.x = -1.9 * clampf(_lunge_t * 4.0, 0.0, 1.0)
		else:
			_arm_l.rotation.x = 0.0
	if _arm_r != null:
		_arm_r.rotation.z = ARM_OUT - 0.014 * sin(_time * 1.2)
		if walking:
			_arm_r.rotation.x = -0.28 * sin(_time * 7.5)
		elif _lunge_t > 0.0:
			_arm_r.rotation.x = -1.9 * clampf(_lunge_t * 4.0, 0.0, 1.0)
		else:
			_arm_r.rotation.x = 0.0
	if _forearm_l != null:
		_forearm_l.rotation.x = FOREARM_FWD + 0.03 * sin(_time * 1.2 + 0.3)
	if _forearm_r != null:
		_forearm_r.rotation.x = FOREARM_FWD - 0.03 * sin(_time * 1.2 + 0.3)


func _rebuild() -> void:
	if _body != null:
		_body.queue_free()
	_time = 0.0
	_body = Node3D.new()
	add_child(_body)

	var suit_mat := StandardMaterial3D.new()
	suit_mat.albedo_texture = VillainTexture.build_manager()
	suit_mat.roughness = 0.40
	suit_mat.metallic = 0.04
	suit_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	suit_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	# 骨盆与短粗双腿
	var hips := _joint(_body, "Hips", Vector3(0.0, 0.70, 0.0))
	_add_loft(hips, [[0.10, 0.34, 0.30, 0.02], [0.0, 0.40, 0.345, 0.03], [-0.14, 0.33, 0.29, 0.02]], VillainTexture.MANAGER_TORSO, suit_mat, true, true)
	for sx in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var leg := _joint(hips, "Leg" + side, Vector3(sx * 0.24, -0.10, 0.02))
		_add_loft(leg, [[0.03, 0.225, 0.23, 0.0], [-0.15, 0.21, 0.215, 0.0], [-0.30, 0.18, 0.185, 0.0]], VillainTexture.MANAGER_LEG, suit_mat, true, true)
		var shin := _joint(leg, "Shin" + side, Vector3(0.0, -0.30, 0.0))
		_add_loft(shin, [[0.02, 0.17, 0.175, 0.0], [-0.11, 0.148, 0.152, 0.0], [-0.21, 0.122, 0.128, 0.0]], VillainTexture.MANAGER_LEG, suit_mat, false, true)
		var foot := _joint(shin, "Foot" + side, Vector3(0.0, -0.21, 0.0))
		_add_loft(foot, [[0.0, 0.135, 0.195, 0.06], [-0.05, 0.145, 0.255, 0.07], [-0.09, 0.14, 0.262, 0.07]], VillainTexture.MANAGER_SHOE_RECT, suit_mat, true, true)

	# 躯干与撑圆皮衣的大肚
	_torso = _joint(hips, "Torso", Vector3.ZERO)
	_add_loft(_torso, [
		[0.90, 0.29, 0.235, 0.0],
		[0.80, 0.42, 0.34, 0.02],
		[0.64, 0.52, 0.44, 0.06],
		[0.46, 0.585, 0.515, 0.10],
		[0.26, 0.58, 0.52, 0.11],
		[0.08, 0.50, 0.44, 0.07],
		[-0.03, 0.39, 0.335, 0.03],
	], VillainTexture.MANAGER_TORSO, suit_mat, true, true)

	# 被浅红皮套完全包住的头
	_head = _joint(_torso, "Head", Vector3(0.0, 0.93, 0.02))
	_add_loft(_head, [
		[0.37, 0.10, 0.10, 0.0],
		[0.33, 0.175, 0.18, 0.0],
		[0.26, 0.222, 0.232, 0.01],
		[0.15, 0.235, 0.245, 0.015],
		[0.04, 0.22, 0.23, 0.01],
		[-0.07, 0.20, 0.21, 0.0],
	], VillainTexture.MANAGER_HEAD, suit_mat, true, true)

	# 肩关节贴在圆肩两侧, 上臂外撑, 肘部落到肚子两侧, 前臂折回让手套搭在腰际
	_arm_l = _joint(_torso, "ArmL", Vector3(-0.46, 0.725, 0.02))
	_arm_r = _joint(_torso, "ArmR", Vector3(0.46, 0.725, 0.02))
	for sx in [-1.0, 1.0]:
		var arm := _arm_l if sx < 0.0 else _arm_r
		arm.rotation = Vector3(ARM_FWD, 0.0, sx * ARM_OUT)
		_add_loft(arm, [[0.06, 0.12, 0.13, 0.0], [0.0, 0.162, 0.172, 0.0], [-0.18, 0.155, 0.162, 0.0], [-0.36, 0.138, 0.144, 0.0]], VillainTexture.MANAGER_ARM, suit_mat, true, true)
		var forearm := _joint(arm, "Forearm" + ("L" if sx < 0.0 else "R"), Vector3(0.0, -0.36, 0.0))
		forearm.rotation = Vector3(FOREARM_FWD, 0.0, -sx * FOREARM_IN)
		_add_loft(forearm, [[0.02, 0.125, 0.13, 0.0], [-0.14, 0.118, 0.122, 0.0], [-0.28, 0.102, 0.106, 0.0]], VillainTexture.MANAGER_ARM, suit_mat, false, true)
		var hand := _joint(forearm, "Hand" + ("L" if sx < 0.0 else "R"), Vector3(0.0, -0.28, 0.0))
		hand.rotation.z = sx * HAND_IN
		_add_loft(hand, [[0.02, 0.105, 0.09, 0.0], [-0.07, 0.12, 0.105, 0.015], [-0.15, 0.085, 0.075, 0.015]], VillainTexture.MANAGER_HAND, suit_mat, true, true)
		if sx < 0.0:
			_forearm_l = forearm
		else:
			_forearm_r = forearm

	_build_accessories()

	# 初始摆好叉腰角度, 待机动画在此基础上轻微摆动
	_arm_l.rotation = Vector3(ARM_FWD, 0.0, -ARM_OUT)
	_arm_r.rotation = Vector3(ARM_FWD, 0.0, ARM_OUT)
	_forearm_l.rotation = Vector3(FOREARM_FWD, 0.0, FOREARM_IN)
	_forearm_r.rotation = Vector3(FOREARM_FWD, 0.0, -FOREARM_IN)


func _build_accessories() -> void:
	# 黑墨镜: 低模椭圆镜片 + 镜桥 + 镜腿
	var lens_mat := _solid(Color("0d0f13"), 0.22, 0.20)
	var frame_mat := _solid(Color("13161b"), 0.34, 0.18)
	for sx in [-1.0, 1.0]:
		var lens := Node3D.new()
		lens.position = Vector3(sx * 0.088, 0.245, 0.252)
		lens.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		lens.scale = Vector3(1.28, 1.0, 0.82)
		_head.add_child(lens)
		_deco_loft(lens, [[0.013, 0.074, 0.074, 0.0], [0.0, 0.082, 0.082, 0.0], [-0.013, 0.074, 0.074, 0.0]], lens_mat)
		_box(_head, Vector3(0.020, 0.030, 0.235), Vector3(sx * 0.228, 0.262, 0.125), frame_mat)
	_box(_head, Vector3(0.31, 0.014, 0.020), Vector3(0.0, 0.292, 0.252), frame_mat)
	_box(_head, Vector3(0.05, 0.018, 0.022), Vector3(0.0, 0.262, 0.252), frame_mat)

	# 胸前金色名牌, 贴在人物左胸 (画面右侧) 的皮衣表面
	var gold := _solid(Color("edc55a"), 0.36, 0.5)
	var gold_dark := _solid(Color("b48a2e"), 0.42, 0.45)
	var badge := _box(_torso, Vector3(0.132, 0.058, 0.022), Vector3(0.236, 0.60, 0.482), gold)
	badge.rotation.y = 0.40
	var plate := _box(_torso, Vector3(0.092, 0.024, 0.012), Vector3(0.241, 0.60, 0.496), gold_dark)
	plate.rotation.y = 0.40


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


func _add_loft(parent: Node3D, rows: Array, px_rect: Rect2i, material: Material, cap_top: bool, cap_bottom: bool) -> MeshInstance3D:
	var mesh := LowpolyMesh.loft(_rings(rows), SIDES, _atlas_uv(px_rect), cap_top, cap_bottom)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	return mi


func _deco_loft(parent: Node3D, rows: Array, material: Material) -> MeshInstance3D:
	var mesh := LowpolyMesh.loft(_rings(rows), SIDES, Rect2(0.5, 0.5, 0.01, 0.01), true, true)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	return mi


static func _atlas_uv(px: Rect2i) -> Rect2:
	return Rect2(
		float(px.position.x) / float(VillainTexture.SIZE),
		float(px.position.y) / float(VillainTexture.SIZE),
		float(px.size.x) / float(VillainTexture.SIZE),
		float(px.size.y) / float(VillainTexture.SIZE)
	)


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