class_name VillainStage
extends SubViewportContainer

## 反派档案页的 3D 展示舞台: 透明背景 SubViewport, 左侧站店长艾慕杰, 右侧站助手狗警卫.
## 狗警卫通过 set_guard_form() 在人形态与四足狗形态之间切换, 艾慕杰固定为浅红密闭皮衣独模.
## 机位略俯视, 角色脚底落在画面下部约 78% 处, 底部留给信息卡.

const CAM_POS := Vector3(0.0, 2.05, 7.0)
const CAM_TARGET := Vector3(0.0, 1.05, 0.0)
const MANAGER_POS := Vector3(-1.22, 0.0, 0.05)
const GUARD_POS := Vector3(1.05, 0.0, 0.02)
## 狗形态身长沿本地方向, 侧转约 62 度面对镜头偏右, 才能看清四足轮廓与背包
const GUARD_POS_DOG := Vector3(0.98, 0.0, 0.02)
const GUARD_YAW_HUMAN := -16.0
const GUARD_YAW_DOG := 62.0

var _viewport: SubViewport
var _manager: ManagerModel
var _guard: GuardDogModel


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
	_build_models()
	_build_camera()


func set_guard_form(form: String) -> void:
	if _guard == null:
		set_meta("pending_form", form)
		return
	_guard.set_form(form)
	_apply_guard_pose(form)


func get_guard_form() -> String:
	if _guard == null:
		return str(get_meta("pending_form", Villains.GUARD_FORM_HUMAN))
	return _guard.get_form()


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
	sun.rotation_degrees = Vector3(-46.0, -30.0, 0.0)
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.light_energy = 1.12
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
	ground.position = Vector3.ZERO
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_viewport.add_child(ground)


func _build_models() -> void:
	_manager = ManagerModel.new()
	_manager.name = "Manager"
	_manager.position = MANAGER_POS
	_manager.rotation_degrees = Vector3(0.0, 12.0, 0.0)
	_viewport.add_child(_manager)

	_guard = GuardDogModel.new()
	_guard.name = "Guard"
	_viewport.add_child(_guard)
	var form := str(get_meta("pending_form", Villains.GUARD_FORM_HUMAN))
	_guard.set_form(form)
	_apply_guard_pose(form)


func _apply_guard_pose(form: String) -> void:
	if _guard == null:
		return
	if form == Villains.GUARD_FORM_DOG:
		_guard.position = GUARD_POS_DOG
		_guard.rotation_degrees = Vector3(0.0, GUARD_YAW_DOG, 0.0)
	else:
		_guard.position = GUARD_POS
		_guard.rotation_degrees = Vector3(0.0, GUARD_YAW_HUMAN, 0.0)


func _build_camera() -> void:
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.1
	cam.far = 60.0
	_viewport.add_child(cam)
	cam.look_at_from_position(CAM_POS, CAM_TARGET, Vector3.UP)
	cam.current = true