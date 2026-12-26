class_name ItemEntity
extends Node3D

## 世界里的可拾取道具实体: 低模网格 + 微光提示. data 存道具实例字典, 准心对准时由 RestaurantGame 切换高亮.

var data: Dictionary = {}
var glow: InteractGlow
var pick_radius := 0.30


static func spawn(parent: Node3D, inst: Dictionary, pos: Vector3) -> ItemEntity:
	var e := ItemEntity.new()
	e.name = "Item"
	e.data = inst.duplicate(true)
	e.position = pos
	parent.add_child(e)
	e._build()
	return e


func item_id() -> String:
	return str(data.get("id", ""))


func set_highlighted(on: bool) -> void:
	if glow != null:
		glow.set_highlighted(on)


func _build() -> void:
	_build_mesh(item_id())
	glow = InteractGlow.attach(self, 0.26, 0.015)


func _build_mesh(id: String) -> void:
	match id:
		"food_roast", "food_soup", "food_salad", "food_cake", "food_drink", "food_steak":
			_build_takeaway(color_of(id))
		"apple":
			_ball(0.070, Vector3(0.0, 0.075, 0.0), Color(0.82, 0.20, 0.18), 0.45)
			_cyl(0.008, 0.008, 0.035, Vector3(0.0, 0.155, 0.0), Color(0.32, 0.22, 0.12), 6)
		"baton":
			_cyl(0.022, 0.024, 0.50, Vector3(0.0, 0.052, 0.0), Color(0.15, 0.17, 0.20), 10, Vector3(90.0, 0.0, 0.0))
			_cyl(0.028, 0.028, 0.11, Vector3(0.0, 0.052, 0.16), Color(0.10, 0.11, 0.13), 10, Vector3(90.0, 0.0, 0.0))
		"glove":
			_box(Vector3(0.17, 0.09, 0.19), Vector3(0.0, 0.05, 0.0), Color(0.12, 0.16, 0.28))
			_ball(0.075, Vector3(0.0, 0.085, -0.07), Color(0.16, 0.21, 0.36), 0.6)
			_box(Vector3(0.18, 0.05, 0.07), Vector3(0.0, 0.06, 0.12), Color(0.50, 0.15, 0.15))
		"stun_baton":
			_cyl(0.024, 0.024, 0.42, Vector3(0.0, 0.056, 0.0), Color(0.12, 0.12, 0.14), 10, Vector3(90.0, 0.0, 0.0))
			_cyl(0.028, 0.028, 0.07, Vector3(0.0, 0.056, -0.235), Color(1.0, 0.85, 0.25), 10, Vector3(90.0, 0.0, 0.0), true)
			_cyl(0.032, 0.032, 0.035, Vector3(0.0, 0.056, 0.15), Color(0.85, 0.68, 0.18), 10, Vector3(90.0, 0.0, 0.0), true)
		"pistol":
			_box(Vector3(0.05, 0.06, 0.23), Vector3(0.0, 0.105, -0.03), Color(0.18, 0.19, 0.22))
			_box(Vector3(0.045, 0.13, 0.065), Vector3(0.0, 0.045, 0.075), Color(0.12, 0.12, 0.14), Vector3(-14.0, 0.0, 0.0))
			_box(Vector3(0.02, 0.035, 0.05), Vector3(0.0, 0.05, -0.02), Color(0.12, 0.12, 0.14))
		"plate":
			_cyl(0.20, 0.165, 0.026, Vector3(0.0, 0.018, 0.0), Color(0.94, 0.95, 0.96), 20)
			_cyl(0.15, 0.15, 0.012, Vector3(0.0, 0.036, 0.0), Color(0.86, 0.91, 0.94), 20)
		"bottle":
			_cyl(0.048, 0.05, 0.20, Vector3(0.0, 0.105, 0.0), Color(0.14, 0.34, 0.20), 12, Vector3.ZERO, false, 0.18)
			_cyl(0.018, 0.032, 0.09, Vector3(0.0, 0.25, 0.0), Color(0.14, 0.34, 0.20), 10, Vector3.ZERO, false, 0.18)
			_cyl(0.02, 0.02, 0.02, Vector3(0.0, 0.30, 0.0), Color(0.80, 0.72, 0.42), 8)
		"pan":
			_cyl(0.14, 0.125, 0.05, Vector3(0.0, 0.06, 0.0), Color(0.16, 0.16, 0.18), 18, Vector3.ZERO, false, 0.45)
			_box(Vector3(0.04, 0.026, 0.24), Vector3(0.0, 0.07, 0.24), Color(0.13, 0.13, 0.15))
		_:
			var c := color_of(id)
			_box(Vector3(0.22, 0.14, 0.22), Vector3(0.0, 0.07, 0.0), c)


func color_of(id: String) -> Color:
	var d := Items.def(id)
	return d.get("color", Color(0.8, 0.8, 0.8))


func _build_takeaway(food_color: Color) -> void:
	_box(Vector3(0.27, 0.10, 0.20), Vector3(0.0, 0.05, 0.0), Color(0.94, 0.90, 0.82), Vector3.ZERO, false, 0.85)
	_box(Vector3(0.23, 0.028, 0.16), Vector3(0.0, 0.112, 0.0), food_color)
	_box(Vector3(0.275, 0.012, 0.035), Vector3(0.0, 0.10, 0.0), Color(0.55, 0.16, 0.14))


func _mat(color: Color, emission: bool = false, roughness: float = 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = 0.0
	if emission:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.2
	return m


func _box(size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, emission: bool = false, roughness: float = 0.7) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, emission, roughness)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	add_child(mi)
	return mi


func _cyl(r_top: float, r_bottom: float, height: float, pos: Vector3, color: Color, segments: int = 12, rot_deg: Vector3 = Vector3.ZERO, emission: bool = false, roughness: float = 0.7) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, emission, roughness)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	add_child(mi)
	return mi


func _ball(radius: float, pos: Vector3, color: Color, roughness: float = 0.6) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color, false, roughness)
	mi.position = pos
	add_child(mi)
	return mi