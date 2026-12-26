class_name InteractGlow
extends Node3D

## 可交互道具的微光提示: 底部淡黄呼吸光环加稀疏上升粒子, 平时低亮度, 准心对准时变亮并轻微放大.
## 挂在菜品与地面道具实体下面, 每帧只改一份材质的颜色和缩放.

var radius := 0.26
var highlighted := false
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _sparkles: CPUParticles3D
var _t := 0.0


static func attach(parent: Node3D, p_radius: float, y: float = 0.02) -> InteractGlow:
	var g := InteractGlow.new()
	g.name = "InteractGlow"
	g.radius = p_radius
	g.position = Vector3(0.0, y, 0.0)
	parent.add_child(g)
	g._build()
	return g


func _build() -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = radius
	torus.outer_radius = radius + 0.022
	torus.rings = 20
	torus.ring_segments = 6
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(1.0, 0.85, 0.36, 0.22)
	_ring = MeshInstance3D.new()
	_ring.name = "GlowRing"
	_ring.mesh = torus
	_ring.material_override = _ring_mat
	add_child(_ring)

	_sparkles = CPUParticles3D.new()
	_sparkles.name = "Sparkles"
	_sparkles.amount = 5
	_sparkles.lifetime = 1.6
	_sparkles.preprocess = 0.9
	_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparkles.emission_sphere_radius = maxf(radius * 0.8, 0.1)
	_sparkles.direction = Vector3(0.0, 1.0, 0.0)
	_sparkles.spread = 28.0
	_sparkles.gravity = Vector3(0.0, 0.18, 0.0)
	_sparkles.initial_velocity_min = 0.05
	_sparkles.initial_velocity_max = 0.16
	_sparkles.scale_amount_min = 0.6
	_sparkles.scale_amount_max = 1.3
	var sm := SphereMesh.new()
	sm.radius = 0.012
	sm.height = 0.024
	sm.radial_segments = 6
	sm.rings = 3
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(1.0, 0.90, 0.46, 0.85)
	sm.material = pm
	_sparkles.mesh = sm
	_sparkles.position = Vector3(0.0, 0.12, 0.0)
	add_child(_sparkles)


func _process(delta: float) -> void:
	_t += delta
	var pulse := 0.5 + 0.5 * sin(_t * 2.6)
	if highlighted:
		_ring_mat.albedo_color = Color(1.0, 0.89, 0.42, 0.62 + 0.26 * pulse)
		_ring.scale = Vector3.ONE * (1.08 + 0.05 * pulse)
	else:
		_ring_mat.albedo_color = Color(1.0, 0.85, 0.36, 0.15 + 0.13 * pulse)
		_ring.scale = Vector3.ONE


func set_highlighted(on: bool) -> void:
	highlighted = on