class_name PreviewStage
extends SubViewportContainer

## 主页与换装共用的 3D 预览舞台: 透明背景的 SubViewport, 里面是一张摆满菜的圆桌与低模人形角色.
## 人物在 x≈66% 处 (左侧留给餐桌), 打开换装抽屉时人物仍在面板右侧可见.
## 低模人形身高 1.82m, 用 1.14 倍等比放大保持与旧版方块人近似的构图占比.

const CHARACTER_SCALE := 1.14

const CAM_POS := Vector3(0.25, 2.65, 9.6)
const CAM_TARGET := Vector3(0.25, 1.25, 0.0)
const TABLE_X := -2.75
const CHARACTER_POS := Vector3(1.95, 0.0, 0.15)

var _viewport: SubViewport
var _character: CharacterModel


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.handle_input_locally = false
	add_child(_viewport)
	_build_environment()
	_build_ground()
	_build_table()
	_build_character()
	_build_camera()


func set_look(look: Dictionary) -> void:
	if _character == null:
		# _ready 之前调用时先暂存, 等舞台建好再套用
		set_meta("pending_look", look)
		return
	_character.set_look(look)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.90, 0.94, 1.0)
	env.ambient_light_energy = 0.68
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.25
	var we := WorldEnvironment.new()
	we.environment = env
	_viewport.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_blur = 2.4
	sun.directional_shadow_max_distance = 40.0
	_viewport.add_child(sun)


func _build_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(24.0, 24.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://src/preview/soft_ground.gdshader")
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = mat
	ground.position = Vector3(0.0, 0.0, 0.0)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_viewport.add_child(ground)


func _build_camera() -> void:
	var cam := Camera3D.new()
	cam.fov = 32.0
	cam.near = 0.1
	cam.far = 60.0
	_viewport.add_child(cam)
	cam.look_at_from_position(CAM_POS, CAM_TARGET, Vector3.UP)
	cam.current = true


func _build_character() -> void:
	_character = CharacterModel.new()
	_character.position = CHARACTER_POS
	_character.scale = Vector3.ONE * CHARACTER_SCALE
	_character.rotation_degrees = Vector3(0.0, -14.0, 0.0)
	_viewport.add_child(_character)
	_character.set_look(get_meta("pending_look", Clothing.DEFAULT_LOOK))


func _mat(color: Color, roughness: float = 0.85, metallic: float = 0.02) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m


func _emissive(color: Color, energy: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _node(parent: Node, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot_deg
	parent.add_child(n)
	return n


func _box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, top_r: float, bottom_r: float, height: float, pos: Vector3, material: Material, segments: int = 32) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	mesh.radial_segments = segments
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi


func _ball(parent: Node3D, radius: float, pos: Vector3, material: Material, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 12
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


func _build_table() -> void:
	var table := _node(_viewport, Vector3(TABLE_X, 0.0, 0.0))
	var cloth := _mat(Color("f6f8fa"), 0.92)
	var cloth_soft := _mat(Color("e9eff5"), 0.94)
	var metal := _mat(Color("3c4753"), 0.45, 0.55)

	# 圆桌: 台面, 垂布, 桌腿, 底座
	_cyl(table, 1.36, 1.36, 0.08, Vector3(0.0, 0.95, 0.0), cloth, 48)
	_cyl(table, 1.34, 1.24, 0.34, Vector3(0.0, 0.75, 0.0), cloth_soft, 48)
	_cyl(table, 0.10, 0.12, 0.60, Vector3(0.0, 0.30, 0.0), metal, 16)
	_cyl(table, 0.50, 0.54, 0.07, Vector3(0.0, 0.035, 0.0), metal, 32)

	# 桌面: y = 0.99
	var top_y := 0.99
	var porcelain := _mat(Color("ffffff"), 0.35)
	var rim := _mat(Color("dbe5ee"), 0.4)

	# 烤鸡
	var plate_a := _node(table, Vector3(0.45, top_y, 0.25))
	_cyl(plate_a, 0.37, 0.30, 0.035, Vector3(0.0, 0.018, 0.0), porcelain, 32)
	_cyl(plate_a, 0.25, 0.25, 0.008, Vector3(0.0, 0.039, 0.0), rim, 32)
	var roast := _mat(Color("b96f35"), 0.72)
	_ball(plate_a, 0.22, Vector3(0.0, 0.17, 0.0), roast, Vector3(1.05, 0.72, 0.88))
	_ball(plate_a, 0.085, Vector3(-0.20, 0.115, 0.08), _mat(Color("a65e2b"), 0.72), Vector3(1.25, 0.7, 0.85))
	_ball(plate_a, 0.085, Vector3(0.20, 0.115, 0.06), _mat(Color("a65e2b"), 0.72), Vector3(1.25, 0.7, 0.85))

	# 奶油蛋糕
	var plate_b := _node(table, Vector3(-0.58, top_y, 0.20))
	_cyl(plate_b, 0.34, 0.28, 0.035, Vector3(0.0, 0.018, 0.0), porcelain, 32)
	_cyl(plate_b, 0.24, 0.24, 0.20, Vector3(0.0, 0.135, 0.0), _mat(Color("f0dcb8"), 0.85), 32)
	_cyl(plate_b, 0.245, 0.245, 0.05, Vector3(0.0, 0.255, 0.0), _mat(Color("fff7ea"), 0.8), 32)
	_ball(plate_b, 0.048, Vector3(0.0, 0.32, 0.0), _mat(Color("c0403c"), 0.45))
	for i in 5:
		var ang := TAU * float(i) / 5.0
		_ball(plate_b, 0.032, Vector3(cos(ang) * 0.17, 0.29, sin(ang) * 0.17), _mat(Color("e9b7c0"), 0.6))

	# 沙拉碗
	var bowl_c := _node(table, Vector3(-0.15, top_y, -0.58))
	_cyl(bowl_c, 0.32, 0.20, 0.16, Vector3(0.0, 0.08, 0.0), porcelain, 32)
	var green_a := _mat(Color("6fa355"), 0.9)
	var green_b := _mat(Color("86b866"), 0.9)
	_ball(bowl_c, 0.11, Vector3(-0.08, 0.19, 0.02), green_a)
	_ball(bowl_c, 0.10, Vector3(0.09, 0.20, -0.04), green_b)
	_ball(bowl_c, 0.08, Vector3(0.02, 0.21, 0.10), green_a)
	_ball(bowl_c, 0.055, Vector3(0.14, 0.21, 0.09), _mat(Color("d24b3f"), 0.5))
	_ball(bowl_c, 0.05, Vector3(-0.15, 0.20, -0.09), _mat(Color("e2b13c"), 0.6))

	# 浓汤碗
	var bowl_d := _node(table, Vector3(0.82, top_y, -0.50))
	_cyl(bowl_d, 0.26, 0.17, 0.13, Vector3(0.0, 0.065, 0.0), porcelain, 32)
	_cyl(bowl_d, 0.22, 0.22, 0.02, Vector3(0.0, 0.135, 0.0), _mat(Color("d9813f"), 0.35), 32)
	_ball(bowl_d, 0.03, Vector3(0.05, 0.145, 0.02), _mat(Color("7fae5c"), 0.8))

	# 杯子
	var glass := _mat(Color(0.78, 0.88, 0.94, 0.62), 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cyl(table, 0.075, 0.058, 0.20, Vector3(0.02, top_y + 0.10, 0.72), glass, 20)
	_cyl(table, 0.075, 0.058, 0.20, Vector3(-0.86, top_y + 0.10, -0.42), glass, 20)

	# 桌牌 67
	var tent := _node(table, Vector3(-0.98, 1.17, 0.58), Vector3(-10.0, 24.0, 0.0))
	_box(tent, Vector3(0.36, 0.27, 0.03), Vector3.ZERO, _mat(Color("ffffff"), 0.7))
	var label := Label3D.new()
	label.text = "67"
	label.font_size = 110
	label.pixel_size = 0.0024
	label.modulate = Color("2f74bd")
	label.outline_size = 0
	label.position = Vector3(0.0, 0.0, 0.022)
	tent.add_child(label)

	# 吊灯
	var lamp := _node(table, Vector3(0.0, 0.0, 0.0))
	_cyl(lamp, 0.012, 0.012, 3.2, Vector3(0.0, 4.95, 0.0), metal, 8)
	_cyl(lamp, 0.09, 0.54, 0.34, Vector3(0.0, 3.20, 0.0), _mat(Color("2f4a68"), 0.6, 0.1), 32)
	_ball(lamp, 0.11, Vector3(0.0, 3.03, 0.0), _emissive(Color("ffd9a0"), 2.2))
	var glow := OmniLight3D.new()
	glow.position = Vector3(0.0, 2.92, 0.0)
	glow.light_color = Color(1.0, 0.84, 0.64)
	glow.light_energy = 1.6
	glow.omni_range = 6.0
	glow.shadow_enabled = false
	lamp.add_child(glow)

	# 桌后的椅子
	var chair := _node(table, Vector3(-0.25, 0.0, -1.72), Vector3(0.0, 28.0, 0.0))
	var wood := _mat(Color("b08a63"), 0.8)
	var wood_dark := _mat(Color("8f6d4c"), 0.82)
	_box(chair, Vector3(0.56, 0.07, 0.56), Vector3(0.0, 0.52, 0.0), wood)
	_box(chair, Vector3(0.56, 0.62, 0.07), Vector3(0.0, 0.86, -0.25), wood)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(chair, Vector3(0.06, 0.52, 0.06), Vector3(sx * 0.23, 0.26, sz * 0.23), wood_dark)