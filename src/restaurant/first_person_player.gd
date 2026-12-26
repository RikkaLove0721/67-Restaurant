class_name FirstPersonPlayer
extends CharacterBody3D

## 第一人称控制: WASD 移动, 鼠标转向, 脚底在 y = 0, 站立视高 1.62, 就座后视高降到 1.22 并锁住移动, 但仍可在座位上小范围转头看菜.
## 鼠标转向用 yaw / pitch 两个角度维护: 相机默认看 -Z, 前向 = (-sin(yaw), 0, -cos(yaw)).
## 鼠标事件在 _input 里处理, 不依赖 GUI 是否放行, 保证真实键鼠下能稳定转视角.
## v0.6.0: 移动速度由主控按 行走 / 隐匿 / 急迫 设置; 新增蹲伏视高过渡, 飞跃冲刺与后摇, 蓄力与被扣押时的移动锁 input_locked.

const WALK_SPEED := 3.4
const ACCEL := 16.0
const MOUSE_SENS := 0.0022
const EYE_STAND := 1.62
const EYE_SIT := 1.22
const SEAT_YAW_LIMIT := 1.15
const SEAT_PITCH_DOWN := 0.75
const SEAT_PITCH_UP := 0.45
const PITCH_LIMIT := 1.15
const EYE_LERP_SPEED := 4.4

var control_enabled := true
var input_locked := false
var move_speed := WALK_SPEED
var seated := false
var leaping := false
var recovering := false
var yaw := 0.0
var pitch := 0.0
var head: Node3D
var camera: Camera3D
var _seat_yaw := 0.0
var _seat_pitch := 0.0
var _eye_target := EYE_STAND
var _leap_t := 0.0
var _leap_dir := Vector3.ZERO
var _leap_speed := 0.0
var _recover_t := 0.0
var _shake := 0.0
var knock_vel := Vector3.ZERO


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.2
	var shape := CapsuleShape3D.new()
	shape.radius = 0.30
	shape.height = 1.74
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, 0.87, 0.0)
	add_child(cs)
	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, EYE_STAND, 0.0)
	add_child(head)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 72.0
	camera.near = 0.09
	camera.far = 90.0
	camera.current = true
	head.add_child(camera)
	rotation.y = yaw
	head.rotation.x = pitch


func _input(event: InputEvent) -> void:
	if not control_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * MOUSE_SENS
		pitch = clampf(pitch - mm.relative.y * MOUSE_SENS, -PITCH_LIMIT, PITCH_LIMIT)
		if seated:
			yaw = clampf(yaw, _seat_yaw - SEAT_YAW_LIMIT, _seat_yaw + SEAT_YAW_LIMIT)
			pitch = clampf(pitch, _seat_pitch - SEAT_PITCH_DOWN, _seat_pitch + SEAT_PITCH_UP)
		rotation.y = yaw
		head.rotation.x = pitch


func _physics_process(delta: float) -> void:
	_update_camera_shake(delta)
	if seated:
		velocity = Vector3.ZERO
		knock_vel = Vector3.ZERO
		return
	_update_eye(delta)
	if not control_enabled or input_locked:
		# 受击击退在被控期间仍然生效, 先被推开再停下
		velocity.x = knock_vel.x
		velocity.z = knock_vel.z
		_decay_knock(delta)
		if not is_on_floor():
			velocity.y -= 18.0 * delta
		move_and_slide()
		return
	if leaping:
		_leap_t -= delta
		velocity.x = _leap_dir.x * _leap_speed
		velocity.z = _leap_dir.z * _leap_speed
		if is_on_floor():
			velocity.y = -0.5
		else:
			velocity.y -= 18.0 * delta
		move_and_slide()
		if _leap_t <= 0.0:
			leaping = false
			recovering = true
			_recover_t = ActorTuning.LEAP_RECOVER
			velocity.x *= 0.35
			velocity.z *= 0.35
		return
	if _recover_t > 0.0:
		_recover_t -= delta
		if _recover_t <= 0.0:
			recovering = false
	var input := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		input.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		input.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		input.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		input.x += 1.0
	var dir := Vector3.ZERO
	if input.length() > 0.01:
		input = input.normalized()
		dir = transform.basis * Vector3(input.x, 0.0, input.y)
		dir.y = 0.0
		dir = dir.normalized()
	var spd := move_speed
	if recovering:
		spd *= ActorTuning.RECOVER_SPEED_SCALE
	velocity.x = move_toward(velocity.x, dir.x * spd, ACCEL * delta) + knock_vel.x
	velocity.z = move_toward(velocity.z, dir.z * spd, ACCEL * delta) + knock_vel.z
	_decay_knock(delta)
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= 18.0 * delta
	move_and_slide()


func _decay_knock(delta: float) -> void:
	if knock_vel.length_squared() > 0.0001:
		knock_vel = knock_vel.move_toward(Vector3.ZERO, ActorTuning.PLAYER_KNOCK_FRICTION * delta)
	else:
		knock_vel = Vector3.ZERO


func apply_knockback(dir: Vector3, power: float) -> void:
	## 受击击退反馈: 沿 dir 推开一段距离并伴随镜头震动.
	if seated or power <= 0.0:
		return
	var d := Vector3(dir.x, 0.0, dir.z)
	if d.length() < 0.001:
		return
	knock_vel += d.normalized() * clampf(power, 0.0, ActorTuning.PLAYER_KNOCK_MAX)
	var cap := ActorTuning.PLAYER_KNOCK_MAX
	if knock_vel.length() > cap:
		knock_vel = knock_vel.normalized() * cap
	add_shake(clampf(power * 0.055, 0.12, 0.5))


func add_shake(amount: float) -> void:
	if amount > 0.0:
		_shake = clampf(maxf(_shake, amount), 0.0, 0.6)


func _update_camera_shake(delta: float) -> void:
	if camera == null:
		return
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 1.7)
		var a := _shake * 0.11
		var t := float(Time.get_ticks_msec()) * 0.001
		camera.position = Vector3(sin(t * 55.0) * a, sin(t * 71.0 + 1.3) * a * 0.8, 0.0)
		camera.rotation.z = sin(t * 47.0) * _shake * 0.045
	elif camera.position != Vector3.ZERO or camera.rotation.z != 0.0:
		camera.position = Vector3.ZERO
		camera.rotation.z = 0.0


func _update_eye(delta: float) -> void:
	if head == null:
		return
	head.position.y = move_toward(head.position.y, _eye_target, delta * EYE_LERP_SPEED)


func set_crouch_eye(on: bool) -> void:
	_eye_target = ActorTuning.EYE_CROUCH if on else EYE_STAND


func is_moving() -> bool:
	return Vector2(velocity.x, velocity.z).length() > 0.5


func input_moving() -> bool:
	return Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)


func start_leap(dir: Vector3, distance: float, duration: float) -> void:
	if seated or leaping or input_locked:
		return
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length() < 0.01:
		return
	leaping = true
	_leap_dir = flat.normalized()
	_leap_speed = distance / maxf(duration, 0.05)
	_leap_t = duration
	recovering = false
	_recover_t = 0.0


func is_recovering() -> bool:
	return recovering or _recover_t > 0.0


func get_aim() -> Dictionary:
	var cam := camera
	var fwd := -cam.global_transform.basis.z
	return {"pos": cam.global_position, "forward": fwd.normalized()}


func teleport(pos: Vector3, yaw_deg: float, pitch_deg: float) -> void:
	seated = false
	leaping = false
	recovering = false
	_recover_t = 0.0
	_leap_t = 0.0
	input_locked = false
	_eye_target = EYE_STAND
	global_position = pos
	velocity = Vector3.ZERO
	knock_vel = Vector3.ZERO
	yaw = deg_to_rad(yaw_deg)
	pitch = deg_to_rad(pitch_deg)
	rotation.y = yaw
	head.position.y = EYE_STAND
	head.rotation.x = pitch


func sit_at(seat_pos: Vector3, face_dir: Vector3, sit_pitch: float) -> void:
	seated = true
	leaping = false
	recovering = false
	_recover_t = 0.0
	input_locked = false
	_adjust_for_seat(seat_pos, face_dir, sit_pitch)
	head.position.y = EYE_SIT


func stand_at(pos: Vector3, face_dir: Vector3) -> void:
	seated = false
	leaping = false
	recovering = false
	_recover_t = 0.0
	input_locked = false
	_eye_target = EYE_STAND
	global_position = pos
	velocity = Vector3.ZERO
	knock_vel = Vector3.ZERO
	yaw = atan2(-face_dir.x, -face_dir.z)
	pitch = 0.0
	rotation.y = yaw
	head.position.y = EYE_STAND
	head.rotation.x = 0.0


func _adjust_for_seat(seat_pos: Vector3, face_dir: Vector3, sit_pitch: float) -> void:
	velocity = Vector3.ZERO
	knock_vel = Vector3.ZERO
	global_position = Vector3(seat_pos.x, 0.0, seat_pos.z)
	yaw = atan2(-face_dir.x, -face_dir.z)
	pitch = sit_pitch
	_seat_yaw = yaw
	_seat_pitch = pitch
	rotation.y = yaw
	head.rotation.x = pitch


func aim_at_point(target: Vector3) -> void:
	var cam_pos: Vector3 = camera.global_position
	var dir := (target - cam_pos).normalized()
	yaw = atan2(-dir.x, -dir.z)
	pitch = asin(clampf(dir.y, -1.0, 1.0))
	rotation.y = yaw
	head.rotation.x = pitch