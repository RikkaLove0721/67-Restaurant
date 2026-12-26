class_name PlateProjectile
extends Node3D

## v0.8.0 服务员二阶段投掷的餐盘: 从服务员手边沿抛物线飞向预判落点, 命中玩家造成伤害, 眩晕与击退.
## 命中或落地后碎成瓷片并自行 queue_free; 主控在 _process 中移除失效引用.

signal hit_player(damage: float, stun: float, from_pos: Vector3, knock: float)

var active := true
var player_ref: Node3D

var _origin := Vector3.ZERO
var _start := Vector3.ZERO
var _target := Vector3.ZERO
var _arc := 0.8
var _t := 0.0
var _dur := 0.6
var _damage := 9.0
var _stun := 0.5
var _knock := 4.5
var _spin := Vector3(7.0, 3.0, 11.0)
var _resolved := false
var _frag_t := 0.0
var _frags: Array = []
var _spinner: Node3D
var _plate_node: Node3D
var _light: OmniLight3D
var _built := false


func setup(p_player: Node3D) -> void:
	player_ref = p_player
	_build()


func launch(from: Vector3, target: Vector3, flight_time: float, damage: float, stun: float, knock: float) -> void:
	_origin = from
	_start = from
	_target = target
	_dur = maxf(0.15, flight_time)
	_damage = damage
	_stun = stun
	_knock = knock
	_t = 0.0
	_resolved = false
	active = true
	var flat := Vector2(target.x - from.x, target.z - from.z).length()
	_arc = ActorTuning.PLATE_ARC_MIN + flat * ActorTuning.PLATE_ARC_PER_M
	global_position = from
	visible = true


func _build() -> void:
	if _built:
		return
	_built = true
	_spinner = Node3D.new()
	_spinner.name = "Spinner"
	add_child(_spinner)
	_plate_node = Node3D.new()
	_plate_node.name = "Plate"
	_spinner.add_child(_plate_node)
	var porcelain := StandardMaterial3D.new()
	porcelain.albedo_color = Color("f4f1ea")
	porcelain.roughness = 0.25
	porcelain.metallic = 0.05
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color("c9a25a")
	rim_mat.roughness = 0.35
	rim_mat.metallic = 0.55
	# 盘面与盘沿
	var base := CylinderMesh.new()
	base.top_radius = 0.27
	base.bottom_radius = 0.17
	base.height = 0.035
	base.radial_segments = 20
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = base
	base_mi.material_override = porcelain
	_plate_node.add_child(base_mi)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.25
	rim.outer_radius = 0.29
	rim.rings = 20
	rim.ring_segments = 8
	var rim_mi := MeshInstance3D.new()
	rim_mi.mesh = rim
	rim_mi.material_override = rim_mat
	rim_mi.position = Vector3(0.0, 0.02, 0.0)
	_plate_node.add_child(rim_mi)
	# 盘里没吃完的菜 (让餐盘更好辨认)
	var food := SphereMesh.new()
	food.radius = 0.105
	food.height = 0.15
	food.radial_segments = 10
	food.rings = 6
	var food_mi := MeshInstance3D.new()
	food_mi.mesh = food
	food_mi.position = Vector3(0.0, 0.08, 0.0)
	var food_mat := StandardMaterial3D.new()
	food_mat.albedo_color = Color("e0763a")
	food_mat.roughness = 0.7
	food_mi.material_override = food_mat
	_plate_node.add_child(food_mi)
	# 飞盘带微弱暖光, 在头顶飞过时容易看见
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.86, 0.62)
	_light.light_energy = 0.65
	_light.omni_range = 2.6
	add_child(_light)


func _process(delta: float) -> void:
	if not _built:
		return
	if not _resolved:
		if player_ref == null or not is_instance_valid(player_ref):
			_resolve(false)
			return
		_t += delta / _dur
		var u := clampf(_t, 0.0, 1.0)
		var pos := _start.lerp(_target, u)
		pos.y = lerpf(_start.y, _target.y, u) + _arc * 4.0 * u * (1.0 - u)
		global_position = pos
		_spinner.rotation += _spin * delta
		if _check_hit(pos):
			_resolve(true)
			return
		if _t >= 1.0:
			_resolve(false)
		return
	# 碎裂后瓷片飞散
	_frag_t += delta
	var alive := false
	for f in _frags:
		var node: MeshInstance3D = f["node"]
		var v: Vector3 = f["vel"]
		v.y -= 14.0 * delta
		f["vel"] = v
		node.position += v * delta
		node.rotation += Vector3(6.0, 4.0, 8.0) * delta
		if node.position.y > -0.9:
			alive = true
	if not alive or _frag_t > 0.9:
		active = false
		queue_free()


func _check_hit(pos: Vector3) -> bool:
	if player_ref == null or not is_instance_valid(player_ref):
		return false
	var p: Vector3 = player_ref.global_position
	var d := Vector2(pos.x - p.x, pos.z - p.z).length()
	if d > ActorTuning.PLATE_HIT_RADIUS:
		return false
	var dy := pos.y - p.y
	return dy > 0.25 and dy < 1.85


func _resolve(hit: bool) -> void:
	_resolved = true
	if hit and player_ref != null and is_instance_valid(player_ref):
		hit_player.emit(_damage, _stun, _origin, _knock)
	_shatter()
	if _plate_node != null:
		_plate_node.visible = false
	if _light != null:
		_light.visible = false
	_frag_t = 0.0


func _shatter() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("f4f1ea")
	mat.roughness = 0.3
	for i in 7:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.11, 0.02, 0.09) if i % 2 == 0 else Vector3(0.07, 0.02, 0.12)
		mi.mesh = bm
		mi.material_override = mat
		add_child(mi)
		mi.position = Vector3(randf_range(-0.12, 0.12), randf_range(-0.08, 0.02), randf_range(-0.12, 0.12))
		var ang := TAU * float(i) / 7.0
		_frags.append({"node": mi, "vel": Vector3(cos(ang) * randf_range(1.2, 2.6), randf_range(1.2, 2.8), sin(ang) * randf_range(1.2, 2.6))})