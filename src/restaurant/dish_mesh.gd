class_name DishMesh
extends Node3D

## 餐厅菜品低模: 盘子永远留在桌上, 食物放在 Food 子节点里, 每吃一口缩小一圈, 吃完后只剩空盘.
## 所有尺寸按真实餐桌比例缩过: 盘半径 0.20, 总高度不超过 0.22, 放进 0.8 米高的桌面不会穿模.

const DISH_NAMES := {
	"roast": "香烤整鸡",
	"soup": "奶油蘑菇汤",
	"salad": "田园沙拉",
	"cake": "草莓蛋糕",
	"drink": "鲜榨橙汁",
	"steak": "铁板牛排",
}

const DISH_BITES := {
	"roast": 3,
	"soup": 2,
	"salad": 2,
	"cake": 3,
	"drink": 1,
	"steak": 3,
}

var kind := ""
var display_name := ""
var max_bites := 1
var bites := 1
var food: Node3D
var glow: InteractGlow


static func make(dish_kind: String, with_glow: bool = true) -> DishMesh:
	var d := DishMesh.new()
	d.setup(dish_kind, with_glow)
	return d


static func dish_name(dish_kind: String) -> String:
	return str(DISH_NAMES.get(dish_kind, dish_kind))


static func dish_bites(dish_kind: String) -> int:
	return int(DISH_BITES.get(dish_kind, 1))


func setup(dish_kind: String, with_glow: bool = true) -> void:
	kind = dish_kind
	display_name = dish_name(kind)
	max_bites = dish_bites(kind)
	bites = max_bites
	_build_plate()
	food = Node3D.new()
	food.name = "Food"
	add_child(food)
	match kind:
		"roast":
			_build_roast()
		"soup":
			_build_soup()
		"salad":
			_build_salad()
		"cake":
			_build_cake()
		"drink":
			_build_drink()
		_:
			_build_roast()
	if with_glow:
		glow = InteractGlow.attach(self, 0.235, 0.010)


func set_highlighted(on: bool) -> void:
	if glow != null:
		glow.set_highlighted(on)


func set_glow_enabled(on: bool) -> void:
	if glow != null:
		glow.visible = on


func is_finished() -> bool:
	return bites <= 0


func eat_bite() -> int:
	## 吃掉一口, 返回剩余口数; 食物随剩余口数缩小, 吃完隐去只留空盘.
	if bites <= 0:
		return 0
	bites -= 1
	if bites <= 0 and glow != null:
		glow.visible = false
	if food == null:
		return bites
	if bites <= 0:
		food.visible = false
	else:
		var ratio := float(bites) / float(max_bites)
		var s := 0.55 + 0.45 * ratio
		food.scale = Vector3(s, s, s)
	return bites


func _build_plate() -> void:
	var porcelain := _mat(Color("f6f7f8"), 0.35)
	var rim := _mat(Color("dde8f0"), 0.4)
	_cyl(self, 0.20, 0.165, 0.026, Vector3(0.0, 0.013, 0.0), porcelain, 20)
	_cyl(self, 0.152, 0.152, 0.010, Vector3(0.0, 0.031, 0.0), rim, 20)


func _build_roast() -> void:
	var skin := _mat(Color("c07a34"), 0.55)
	var skin_dark := _mat(Color("8f5222"), 0.6)
	var bone := _mat(Color("f1e6cf"), 0.6)
	_ball(food, 0.125, Vector3(0.0, 0.125, 0.0), skin, Vector3(1.04, 0.78, 0.90))
	_ball(food, 0.055, Vector3(-0.115, 0.092, 0.055), skin_dark, Vector3(1.15, 0.72, 0.86))
	_ball(food, 0.055, Vector3(0.115, 0.092, 0.055), skin_dark, Vector3(1.15, 0.72, 0.86))
	_cyl(food, 0.016, 0.020, 0.055, Vector3(-0.175, 0.105, 0.075), bone, 8, Vector3(0.0, 0.0, 62.0))
	_cyl(food, 0.016, 0.020, 0.055, Vector3(0.175, 0.105, 0.075), bone, 8, Vector3(0.0, 0.0, -62.0))
	_ball(food, 0.040, Vector3(-0.145, 0.062, -0.085), _mat(Color("62a24f"), 0.8), Vector3(1.0, 0.6, 1.0))
	_ball(food, 0.034, Vector3(0.155, 0.060, -0.075), _mat(Color("d9b23c"), 0.75), Vector3(1.0, 0.65, 1.0))


func _build_soup() -> void:
	var bowl := _mat(Color("f2f4f6"), 0.35)
	var cream := _mat(Color("e9cf9a"), 0.5)
	var swirl := _mat(Color("f7ecd2"), 0.5)
	var herb := _mat(Color("5f9a4e"), 0.8)
	_cyl(food, 0.162, 0.108, 0.085, Vector3(0.0, 0.076, 0.0), bowl, 20)
	_cyl(food, 0.142, 0.142, 0.014, Vector3(0.0, 0.113, 0.0), cream, 20)
	_cyl(food, 0.070, 0.070, 0.008, Vector3(0.020, 0.121, 0.010), swirl, 14)
	_ball(food, 0.020, Vector3(-0.050, 0.124, -0.030), herb, Vector3(1.0, 0.5, 1.0))
	_ball(food, 0.016, Vector3(0.045, 0.124, -0.050), herb, Vector3(1.0, 0.5, 1.0))


func _build_salad() -> void:
	var bowl := _mat(Color("dfe9e2"), 0.4)
	var leaf_a := _mat(Color("4f9a45"), 0.8)
	var leaf_b := _mat(Color("79b558"), 0.8)
	var tomato := _mat(Color("d6483c"), 0.6)
	var corn := _mat(Color("ecc94c"), 0.65)
	_cyl(food, 0.165, 0.105, 0.090, Vector3(0.0, 0.078, 0.0), bowl, 20)
	_ball(food, 0.080, Vector3(-0.030, 0.130, 0.020), leaf_a, Vector3(1.0, 0.70, 1.0))
	_ball(food, 0.070, Vector3(0.055, 0.128, 0.020), leaf_b, Vector3(1.0, 0.68, 1.0))
	_ball(food, 0.065, Vector3(0.005, 0.132, -0.050), leaf_a, Vector3(1.0, 0.68, 1.0))
	_ball(food, 0.036, Vector3(-0.070, 0.118, -0.030), tomato)
	_ball(food, 0.036, Vector3(0.075, 0.116, -0.045), tomato)
	_ball(food, 0.018, Vector3(0.020, 0.150, 0.060), corn)
	_ball(food, 0.018, Vector3(-0.045, 0.148, 0.070), corn)
	_ball(food, 0.018, Vector3(0.070, 0.142, 0.062), corn)


func _build_cake() -> void:
	var sponge := _mat(Color("e3b877"), 0.7)
	var cream := _mat(Color("fbf3e6"), 0.5)
	var jam := _mat(Color("d5485b"), 0.5)
	var berry := _mat(Color("cf2f3e"), 0.45)
	_cyl(food, 0.118, 0.118, 0.070, Vector3(0.0, 0.068, 0.0), sponge, 18)
	_cyl(food, 0.120, 0.120, 0.016, Vector3(0.0, 0.108, 0.0), jam, 18)
	_cyl(food, 0.112, 0.112, 0.030, Vector3(0.0, 0.130, 0.0), sponge, 18)
	_cyl(food, 0.126, 0.120, 0.032, Vector3(0.0, 0.160, 0.0), cream, 18)
	for i in 6:
		var a := float(i) * TAU / 6.0
		_ball(food, 0.020, Vector3(cos(a) * 0.092, 0.182, sin(a) * 0.092), berry, Vector3(1.0, 0.8, 1.0))
	_ball(food, 0.034, Vector3(0.0, 0.198, 0.0), berry, Vector3(1.0, 0.9, 1.0))
	_cyl(food, 0.008, 0.008, 0.018, Vector3(0.0, 0.228, 0.0), _mat(Color("4f8a3f"), 0.8), 6)


func _build_drink() -> void:
	var glass := _mat(Color(0.82, 0.90, 0.95, 0.42), 0.08)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var juice := _mat(Color("f09a2e"), 0.35)
	var straw := _mat(Color("d64545"), 0.6)
	_cyl(food, 0.056, 0.046, 0.165, Vector3(0.0, 0.108, 0.0), glass, 16)
	_cyl(food, 0.050, 0.043, 0.125, Vector3(0.0, 0.093, 0.0), juice, 16)
	_cyl(food, 0.007, 0.007, 0.19, Vector3(0.022, 0.190, 0.010), straw, 8, Vector3(0.0, 0.0, -10.0))
	_ball(food, 0.022, Vector3(-0.032, 0.172, 0.024), _mat(Color("f7c35a"), 0.4))


func _mat(color: Color, roughness: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = 0.0
	return m


func _cyl(parent: Node3D, r_top: float, r_bottom: float, height: float, pos: Vector3, material: Material, segments: int = 16, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _ball(parent: Node3D, radius: float, pos: Vector3, material: Material, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi