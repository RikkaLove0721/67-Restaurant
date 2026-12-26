class_name GuardDogModel
extends Node3D

## 助手狗警卫: 两种形态共用同一个根节点, 脚底位于 y = 0, 面向 +Z.
## 人形态直接复用玩家通模 CharacterModel, 换上隐藏的保安单品 (藏青制服, 黄肩章, 金盾徽, 狗耳大檐帽, 黑手套)
## 并放大变壮; 狗形态是独立的四足德牧低模, 把同一套制服特征穿在身上.
## 形态切换走 set_form(), 后续追捕逻辑只需要驱动根节点移动与朝向.

const HUMAN_SCALE := Vector3(1.28, 1.18, 1.30)
const DOG_SIDES := 10
const DOG_TAIL_TILT := 108.0

var animate_idle := true

var _form := Villains.GUARD_FORM_HUMAN
var _built := false
var _time := 0.0
var _pose := "idle"
var _lunge_t := 0.0
var _hit_t := 0.0
var _human: CharacterModel
var _dog: Node3D
var _dog_body: Node3D
var _dog_head: Node3D
var _dog_tail: Node3D
var _dog_body_y := 0.88


func _ready() -> void:
	_built = true
	_rebuild()


func set_form(form: String) -> void:
	var next := Villains.GUARD_FORM_DOG if form == Villains.GUARD_FORM_DOG else Villains.GUARD_FORM_HUMAN
	if _built and next == _form:
		return
	_form = next
	if _built:
		_rebuild()


func get_form() -> String:
	return _form


func toggle_form() -> String:
	set_form(Villains.next_guard_form(_form))
	return _form


func set_pose(pose: String) -> void:
	_pose = pose
	if _human != null and is_instance_valid(_human):
		_human.set_pose(pose)


func play_attack(duration: float = 0.3) -> void:
	_lunge_t = maxf(0.05, duration)
	if _human != null and is_instance_valid(_human):
		_human.play_attack(duration)


func play_hit(duration: float = 0.28) -> void:
	_hit_t = maxf(0.05, duration)
	if _human != null and is_instance_valid(_human):
		_human.play_hit(duration)


func _process(delta: float) -> void:
	if _lunge_t > 0.0:
		_lunge_t = maxf(0.0, _lunge_t - delta)
	if _hit_t > 0.0:
		_hit_t = maxf(0.0, _hit_t - delta)
	if not animate_idle or _form != Villains.GUARD_FORM_DOG or _dog == null:
		return
	_time += delta
	var fast := _pose == "run" or _pose == "walk"
	var freq := 9.0 if _pose == "run" else 5.2
	if _dog_head != null:
		_dog_head.rotation = Vector3(0.035 * sin(_time * 1.5 + 0.3) + 0.10 * sin(_time * freq), 0.09 * sin(_time * 0.6), 0.015 * sin(_time * 1.1))
	if _dog_tail != null:
		_dog_tail.rotation = Vector3(deg_to_rad(DOG_TAIL_TILT), 0.28 * sin(_time * (3.0 if not fast else 9.0)), 0.0)
	if _dog_body != null:
		var bob := 0.007 * sin(_time * 1.8)
		if fast:
			bob += 0.055 * absf(sin(_time * freq))
		_dog_body.position.y = _dog_body_y + bob
	if _dog != null:
		var pitch := 0.0
		if _lunge_t > 0.0:
			pitch = 0.22 * sin(_lunge_t * 18.0)
		elif _hit_t > 0.0:
			pitch = -0.18 * sin(_hit_t * 16.0)
		_dog.rotation.x = move_toward(_dog.rotation.x, pitch, delta * 4.0)


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_human = null
	_dog = null
	_dog_body = null
	_dog_head = null
	_dog_tail = null
	_time = 0.0
	if _form == Villains.GUARD_FORM_DOG:
		_build_dog()
	else:
		_build_human()


func _build_human() -> void:
	_human = CharacterModel.new()
	_human.name = "HumanForm"
	_human.animate_idle = animate_idle
	_human.scale = HUMAN_SCALE
	add_child(_human)
	_human.set_look(Clothing.GUARD_LOOK)
	_human.set_buff(1.0)
	_add_human_boss_gear()
	_human.set_pose(_pose)


func _add_human_boss_gear() -> void:
	## v0.11.0: 狗警卫人形态的专属重装: 加厚胸甲, 大肩甲, 金色肩章与斜挎武装带, 与普通警卫明显区分.
	var navy := _solid(Color("243b5e"), 0.82)
	var navy_dark := _solid(Color("17273f"), 0.86)
	var gold := _solid(Color("e8c04a"), 0.40, 0.45)
	var gold_dark := _solid(Color("b98b22"), 0.46, 0.40)
	var torso := _human.get_joint("Torso")
	var head := _human.get_joint("Head")
	var arm_l := _human.get_joint("ArmL")
	var arm_r := _human.get_joint("ArmR")
	if torso != null:
		# 重装胸甲与腹部护板
		_box(torso, Vector3(0.36, 0.24, 0.055), Vector3(0.0, 0.31, 0.142), navy)
		_box(torso, Vector3(0.30, 0.10, 0.050), Vector3(0.0, 0.12, 0.125), navy_dark)
		_box(torso, Vector3(0.12, 0.13, 0.030), Vector3(0.0, 0.31, 0.174), gold)
		_box(torso, Vector3(0.06, 0.07, 0.026), Vector3(0.0, 0.31, 0.192), gold_dark)
		# 斜挎武装带
		var strap := _box(torso, Vector3(0.46, 0.055, 0.040), Vector3(0.0, 0.30, 0.165), navy_dark)
		strap.rotation_degrees = Vector3(0.0, 0.0, 34.0)
		# 加高护领
		for sx in [-1.0, 1.0]:
			var collar := _box(torso, Vector3(0.10, 0.13, 0.045), Vector3(sx * 0.12, 0.47, 0.10), navy)
			collar.rotation_degrees = Vector3(-8.0, 0.0, -sx * 18.0)
			_box(torso, Vector3(0.085, 0.024, 0.050), Vector3(sx * 0.19, 0.455, 0.0), gold).rotation_degrees = Vector3(0.0, 0.0, -sx * 16.0)
	if arm_l != null:
		_box(arm_l, Vector3(0.19, 0.12, 0.19), Vector3(0.0, -0.015, 0.0), navy)
		_box(arm_l, Vector3(0.20, 0.036, 0.20), Vector3(0.0, -0.075, 0.0), gold_dark)
	if arm_r != null:
		_box(arm_r, Vector3(0.19, 0.12, 0.19), Vector3(0.0, -0.015, 0.0), navy)
		_box(arm_r, Vector3(0.20, 0.036, 0.20), Vector3(0.0, -0.075, 0.0), gold_dark)
	if head != null:
		# 额头小徽记与加厚帽檐装饰, 让正面轮廓更有首领辨识度
		_box(head, Vector3(0.05, 0.055, 0.028), Vector3(0.0, 0.355, 0.168), gold)
		_box(head, Vector3(0.028, 0.030, 0.022), Vector3(0.0, 0.355, 0.186), gold_dark)


func _build_dog() -> void:
	var dog_mat := StandardMaterial3D.new()
	dog_mat.albedo_texture = VillainTexture.build_guard_dog()
	dog_mat.roughness = 0.78
	dog_mat.metallic = 0.02
	## v0.14.0: 狗形态各部件相互嵌套, 关闭双面渲染避免内外表面深度冲突造成整只模型闪烁.
	dog_mat.cull_mode = BaseMaterial3D.CULL_BACK
	dog_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var navy := _solid(Color("223a5f"), 0.82)
	var navy_dark := _solid(Color("182a47"), 0.84)
	var gold := _solid(Color("e8c04a"), 0.40, 0.45)
	var gold_dark := _solid(Color("b98b22"), 0.46, 0.40)
	var ear_dark := _solid(Color("2b2420"), 0.86)
	var ear_inner := _solid(Color("c6884b"), 0.86)
	var eye_mat := _solid(Color("0a0b0d"), 0.16, 0.10)
	var nose_mat := _solid(Color("111216"), 0.24, 0.08)
	var pouch_mat := _solid(Color("151a21"), 0.70)

	_dog = Node3D.new()
	_dog.name = "DogForm"
	add_child(_dog)

	# 躯干: 沿 +Z 朝向的横放放样, 0.88 为体轴高度
	_dog_body = _joint(_dog, "Body", Vector3(0.0, _dog_body_y, 0.0), Vector3(90.0, 0.0, 0.0))
	_add_dog_loft(_dog_body, [
		[0.43, 0.18, 0.22, 0.03],
		[0.24, 0.225, 0.295, 0.05],
		[0.0, 0.215, 0.285, 0.045],
		[-0.26, 0.19, 0.235, 0.01],
		[-0.50, 0.17, 0.21, 0.0],
		[-0.63, 0.12, 0.155, 0.0],
	], VillainTexture.DOG_BODY, dog_mat, true, true)

	# 脖子
	var neck := _joint(_dog, "Neck", Vector3.ZERO)
	_add_dog_loft(neck, [
		[1.44, 0.12, 0.13, 0.45],
		[1.30, 0.145, 0.155, 0.38],
		[1.14, 0.17, 0.185, 0.30],
		[1.02, 0.185, 0.20, 0.25],
	], VillainTexture.DOG_NECK, dog_mat, true, false)

	# 头, 眼睛, 吻部与鼻子
	_dog_head = _joint(_dog, "Head", Vector3(0.0, 1.37, 0.50))
	_dog_head.scale = Vector3(1.08, 1.08, 1.08)
	_add_dog_loft(_dog_head, [
		[0.17, 0.09, 0.09, 0.0],
		[0.11, 0.145, 0.15, 0.015],
		[0.02, 0.165, 0.17, 0.02],
		[-0.07, 0.135, 0.14, 0.03],
		[-0.13, 0.095, 0.10, 0.03],
	], VillainTexture.DOG_HEAD, dog_mat, true, true)
	for sx in [-1.0, 1.0]:
		var eye := _sphere(_dog_head, 0.030, Vector3(sx * 0.074, 0.052, 0.170), eye_mat, Vector3(1.0, 1.0, 0.55))
		eye.rotation_degrees = Vector3(0.0, sx * 16.0, 0.0)
	var muzzle := _joint(_dog_head, "Muzzle", Vector3(0.0, -0.02, 0.15), Vector3(90.0, 0.0, 0.0))
	_add_dog_loft(muzzle, [
		[0.22, 0.055, 0.050, 0.018],
		[0.12, 0.070, 0.062, 0.014],
		[0.01, 0.088, 0.076, 0.0],
	], VillainTexture.DOG_MUZZLE, dog_mat, true, false)
	_box(_dog_head, Vector3(0.085, 0.062, 0.058), Vector3(0.0, -0.030, 0.376), nose_mat)
	_box(_dog_head, Vector3(0.11, 0.012, 0.022), Vector3(0.0, -0.088, 0.345), nose_mat)

	# 德牧耳朵: 从狗耳帽两侧穿出
	for sx in [-1.0, 1.0]:
		var ear := _joint(_dog_head, "Ear" + ("L" if sx < 0.0 else "R"), Vector3(sx * 0.135, 0.20, -0.02), Vector3(0.0, 0.0, -sx * 16.0))
		_deco_loft(ear, [[0.26, 0.012, 0.018, 0.0], [0.10, 0.070, 0.050, 0.0], [0.0, 0.065, 0.046, 0.0]], ear_dark)
		_deco_loft(ear, [[0.20, 0.006, 0.008, 0.022], [0.07, 0.036, 0.016, 0.022], [0.02, 0.030, 0.016, 0.022]], ear_inner)

	# 狗耳保安帽: 藏青平顶大檐帽 + 金盾帽徽, 帽身抬高一点并收短帽檐, 避免俯视时帽檐遮住眼睛
	var cap := _joint(_dog_head, "GuardCap", Vector3(0.0, 0.035, 0.0))
	_deco_loft(cap, [
		[0.42, 0.150, 0.160, 0.012],
		[0.40, 0.172, 0.180, 0.012],
		[0.31, 0.178, 0.186, 0.012],
		[0.19, 0.165, 0.172, 0.008],
		[0.15, 0.158, 0.164, 0.006],
	], navy)
	var brim := _box(cap, Vector3(0.27, 0.022, 0.105), Vector3(0.0, 0.168, 0.208), navy_dark)
	brim.rotation_degrees = Vector3(8.0, 0.0, 0.0)
	_box(cap, Vector3(0.072, 0.068, 0.024), Vector3(0.0, 0.272, 0.202), gold)
	_box(cap, Vector3(0.036, 0.034, 0.022), Vector3(0.0, 0.272, 0.214), gold_dark)

	# 胸徽与肩章: 立体件补强制服轮廓
	var badge := _box(_dog, Vector3(0.024, 0.086, 0.076), Vector3(0.198, 0.975, 0.135), gold)
	badge.rotation_degrees = Vector3(0.0, 0.0, -4.0)
	_box(_dog, Vector3(0.014, 0.044, 0.038), Vector3(0.210, 0.975, 0.135), gold_dark).rotation_degrees = Vector3(0.0, 0.0, -4.0)
	for sx in [-1.0, 1.0]:
		var pad := _box(_dog, Vector3(0.115, 0.026, 0.078), Vector3(sx * 0.118, 1.085, 0.16), gold)
		pad.rotation_degrees = Vector3(0.0, 0.0, -sx * 23.0)
		_box(_dog, Vector3(0.030, 0.020, 0.032), Vector3(sx * 0.118, 1.098, 0.16), gold_dark).rotation_degrees = Vector3(0.0, 0.0, -sx * 23.0)

	# 装备腰带挂包
	for sx in [-1.0, 1.0]:
		_box(_dog, Vector3(0.070, 0.115, 0.110), Vector3(sx * 0.212, 0.845, -0.16), pouch_mat)
		_box(_dog, Vector3(0.062, 0.095, 0.095), Vector3(sx * 0.190, 0.830, 0.02), pouch_mat)

	# 四条德牧腿: 前腿上半截是制服袖口, 后腿是黑背黄腿毛色
	for sx in [-1.0, 1.0]:
		var side := "L" if sx < 0.0 else "R"
		var front := _joint(_dog, "FrontLeg" + side, Vector3(sx * 0.165, 0.82, 0.26))
		_add_dog_loft(front, [
			[0.05, 0.105, 0.115, 0.0],
			[-0.16, 0.09, 0.098, 0.0],
			[-0.36, 0.072, 0.078, 0.0],
			[-0.58, 0.065, 0.07, 0.0],
			[-0.73, 0.075, 0.08, 0.0],
		], VillainTexture.DOG_FRONT_LEG, dog_mat, true, true)
		var front_paw := _joint(front, "Paw", Vector3(0.0, -0.73, 0.0))
		_add_dog_loft(front_paw, [[0.02, 0.075, 0.105, 0.045], [-0.045, 0.082, 0.13, 0.06], [-0.09, 0.075, 0.13, 0.06]], VillainTexture.DOG_PAW, dog_mat, true, true)

		var hind := _joint(_dog, "HindLeg" + side, Vector3(sx * 0.19, 0.78, -0.36))
		_add_dog_loft(hind, [
			[0.06, 0.14, 0.185, 0.0],
			[-0.12, 0.125, 0.155, -0.01],
			[-0.30, 0.08, 0.095, -0.025],
			[-0.50, 0.062, 0.07, -0.03],
			[-0.69, 0.07, 0.075, -0.02],
		], VillainTexture.DOG_HIND_LEG, dog_mat, true, true)
		var hind_paw := _joint(hind, "Paw", Vector3(0.0, -0.69, 0.01))
		_add_dog_loft(hind_paw, [[0.02, 0.075, 0.105, 0.045], [-0.045, 0.082, 0.13, 0.06], [-0.09, 0.075, 0.13, 0.06]], VillainTexture.DOG_PAW, dog_mat, true, true)

	# 尾巴
	_dog_tail = _joint(_dog, "Tail", Vector3(0.0, 0.97, -0.61), Vector3(DOG_TAIL_TILT, 0.0, 0.0))
	_add_dog_loft(_dog_tail, [
		[0.02, 0.06, 0.06, 0.0],
		[-0.16, 0.085, 0.085, -0.01],
		[-0.34, 0.085, 0.08, -0.04],
		[-0.50, 0.05, 0.045, -0.10],
	], VillainTexture.DOG_TAIL, dog_mat, true, true)


func _joint(parent: Node3D, node_name: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	n.rotation_degrees = rot_deg
	parent.add_child(n)
	return n


func _rings(rows: Array) -> Array:
	var rings: Array = []
	for row in rows:
		rings.append(Vector4(float(row[0]), float(row[1]), float(row[2]), float(row[3]) if row.size() > 3 else 0.0))
	return rings


static func _atlas_uv(px: Rect2i) -> Rect2:
	return Rect2(
		float(px.position.x) / float(VillainTexture.SIZE),
		float(px.position.y) / float(VillainTexture.SIZE),
		float(px.size.x) / float(VillainTexture.SIZE),
		float(px.size.y) / float(VillainTexture.SIZE)
	)


func _add_dog_loft(parent: Node3D, rows: Array, px_rect: Rect2i, material: Material, cap_top: bool, cap_bottom: bool) -> MeshInstance3D:
	var mesh := LowpolyMesh.loft(_rings(rows), DOG_SIDES, _atlas_uv(px_rect), cap_top, cap_bottom)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	return mi


func _deco_loft(parent: Node3D, rows: Array, material: Material) -> MeshInstance3D:
	var mesh := LowpolyMesh.loft(_rings(rows), DOG_SIDES, Rect2(0.5, 0.5, 0.01, 0.01), true, true)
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
	m.cull_mode = BaseMaterial3D.CULL_BACK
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


func _sphere(parent: Node3D, radius: float, pos: Vector3, material: Material, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi