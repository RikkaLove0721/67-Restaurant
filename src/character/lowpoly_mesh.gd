class_name LowpolyMesh
extends RefCounted

## 低模放样工具: 把一串椭圆截面沿高度放样成 sides 边棱柱, UV 映射进图集的一块矩形.
## rings 每项为 Vector4(y, rx, rz, z_center), 顺序从顶到底.
## UV 约定: theta = 0 朝 +Z (正面), u = 0.5 + theta / TAU (接缝在背面), v 从顶 0 到底 1.
## 每个侧面独立顶点, 接缝处 u 在单个四边形内保持连续, 不跨出所在图集区域.
## 材质统一关闭背面剔除, 绕序不影响可见性.


static func loft(rings: Array, sides: int, uv_rect: Rect2, cap_top: bool = true, cap_bottom: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := rings.size()
	var u0 := uv_rect.position.x
	var v0 := uv_rect.position.y
	var uw := uv_rect.size.x
	var vh := uv_rect.size.y
	var vcount := 0

	for ri in count - 1:
		var top: Vector4 = rings[ri]
		var bot: Vector4 = rings[ri + 1]
		var va := float(ri) / float(count - 1)
		var vb := float(ri + 1) / float(count - 1)
		for j in sides:
			var th_a := TAU * float(j) / float(sides)
			var th_b := TAU * float(j + 1) / float(sides)
			var u_a := 0.5 + float(j) / float(sides)
			var u_b := u_a + 1.0 / float(sides)
			if u_a >= 1.0:
				u_a -= 1.0
				u_b -= 1.0
			var p_ta := _point(top, th_a)
			var p_tb := _point(top, th_b)
			var p_ba := _point(bot, th_a)
			var p_bb := _point(bot, th_b)
			var n_a := _normal(th_a, top, bot)
			var n_b := _normal(th_b, top, bot)
			var uv_ta := Vector2(u0 + u_a * uw, v0 + va * vh)
			var uv_tb := Vector2(u0 + u_b * uw, v0 + va * vh)
			var uv_ba := Vector2(u0 + u_a * uw, v0 + vb * vh)
			var uv_bb := Vector2(u0 + u_b * uw, v0 + vb * vh)
			_add_quad(st, vcount, p_ta, p_tb, p_ba, p_bb, n_a, n_b, uv_ta, uv_tb, uv_ba, uv_bb)
			vcount += 4

	if cap_top:
		vcount = _add_cap(st, vcount, rings[0], sides, Vector3.UP, Vector2(u0 + uw * 0.5, v0 + vh * 0.04))
	if cap_bottom:
		vcount = _add_cap(st, vcount, rings[count - 1], sides, Vector3.DOWN, Vector2(u0 + uw * 0.5, v0 + vh * 0.96))
	return st.commit()


static func _point(ring: Vector4, th: float) -> Vector3:
	return Vector3(ring.y * sin(th), ring.x, ring.z * cos(th) + ring.w)


static func _normal(th: float, top: Vector4, bot: Vector4) -> Vector3:
	var rx := (top.y + bot.y) * 0.5
	var rz := (top.z + bot.z) * 0.5
	return Vector3(sin(th) / maxf(rx, 0.001), 0.0, cos(th) / maxf(rz, 0.001)).normalized()


static func _add_quad(st: SurfaceTool, base: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, uvd: Vector2) -> void:
	st.set_normal(na)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_normal(nb)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_normal(na)
	st.set_uv(uvc)
	st.add_vertex(c)
	st.set_normal(nb)
	st.set_uv(uvd)
	st.add_vertex(d)
	st.add_index(base)
	st.add_index(base + 2)
	st.add_index(base + 1)
	st.add_index(base + 1)
	st.add_index(base + 2)
	st.add_index(base + 3)


static func _add_cap(st: SurfaceTool, base: int, ring: Vector4, sides: int, normal: Vector3, uv: Vector2) -> int:
	var center := Vector3(0.0, ring.x, ring.w)
	st.set_normal(normal)
	st.set_uv(uv)
	st.add_vertex(center)
	for k in sides:
		var th := TAU * float(k) / float(sides)
		st.set_normal(normal)
		st.set_uv(uv)
		st.add_vertex(_point(ring, th))
	for k in sides:
		var th := TAU * float(k) / float(sides)
		st.set_normal(normal)
		st.set_uv(uv)
		st.add_vertex(_point(ring, th))
	var ring_start := base + 1
	var ring_copy := base + 1 + sides
	for k in sides:
		var k2 := (k + 1) % sides
		st.add_index(base)
		st.add_index(ring_start + k)
		st.add_index(ring_start + k2)
		# 背面也铺一层, 配合关闭剔除时双面可见
		st.add_index(ring_copy + k)
		st.add_index(ring_copy + k2)
		st.add_index(base)
	return base + 1 + sides * 2