class_name FollowCam
extends Camera3D

const LABELS: = ["Погоня", "Капот", "Салон", "Бампер"]
var car: DriveCar
var mode: = 0
var look: = Vector2.ZERO
var rotating: = false
var manual_look: = false
var focus_offset: = Vector3.ZERO
var gaze: = Vector3.FORWARD
var shake: = 0.0
var shake_enabled: = true
var loss_view: = 0.0
var orbit_manual: = 0.0
var orbit_pitch: = 0.0
var orbit_zoom: = 1.0
var timer: = 0.0
var fade: = 0.0
var switch_xf: = Transform3D.IDENTITY
var photo: = false
var orbit: = false
var orbit_time: = 0.0
var easing: = true
var static_view: = false
var near_ray: = PhysicsRayQueryParameters3D.new()
var fov_base: = 49.0
var photo_view: = Vector2.ZERO
var photo_origin: = Vector3.ZERO
var photo_focus: = 5.0
var photo_blur: = 0.0
var still_camera: = false
var photo_fov: = 48.0
var photo_roll: = 0.0
var subject: Node3D

func _ready() -> void :
	process_mode = Node.PROCESS_MODE_ALWAYS
	current = true
	far = 2600 if OS.has_feature("mobile") else 5900
	near = 0.035
	near_ray.collision_mask = 3
	attributes = CameraAttributesPractical.new()

func attach(target: DriveCar) -> void :
	car = target
	loss_view = 0.0
	car.impact.connect( func(_p: Vector3, force: float, _d: float): shake = clampf(force * 0.025, 0.16, 0.973))
	car.landing.connect( func(f: float): shake = clampf(f * 0.024, 0.065, 0.47))
	recenter()

func recenter() -> void :
	if not is_instance_valid(car):
		return
	gaze = - car.global_basis.z
	look = Vector2.ZERO
	fade = 0
	easing = false
	update_camera(0.01)
	easing = true
	reset_physics_interpolation()

func cycle() -> void :
	switch_xf = global_transform
	mode = (mode + 1) % 4
	fade = 1.0
	look = Vector2.ZERO

func mouse_motion(rel: Vector2) -> void :
	if photo:
		photo_view.x -= rel.x * 0.0034
		photo_view.y = clampf(photo_view.y - rel.y * 0.0034, -1.53, 1.53)
	elif rotating:
		look.x -= rel.x * 0.0061
		look.y = clampf(look.y + rel.y * 0.0046, - 0.36, 1.12)

func photo_start() -> void :
	photo = true
	photo_origin = global_position
	photo_view = Vector2(rotation.y, rotation.x)
	photo_fov = fov
	photo_roll = 0
	photo_focus = clampf(global_position.distance_to(car.global_position), 1, 120)
	photo_blur = 0.0
	car.shell.set_cockpit(false)

func landscape(key: String) -> void :


	var driving_mode: = mode
	var lens: = fov_base
	mode = 0
	fov_base = 49.0
	recenter()
	if key == "oldtown":
		var anchor: = car.global_transform.rotated_local(Vector3.UP, 0.134)
		global_position = anchor * Vector3(1.362, 2.046, 10.106)
		look_at(anchor * Vector3(0.507, 2.076, -3.114))
		fov = 36.824
	mode = driving_mode
	fov_base = lens
	photo_start()
	reset_physics_interpolation()

func photo_end() -> void :
	photo = false
	var a: = attributes as CameraAttributesPractical
	a.dof_blur_far_enabled = false
	a.dof_blur_near_enabled = false
	recenter()

func photo_step(dt: float) -> void :
	var stick: = Input.get_vector("look_l", "look_r", "look_u", "look_d")
	photo_view.x -= stick.x * dt * 1.77
	photo_view.y = clampf(photo_view.y - stick.y * dt * 1.72, -1.53, 1.53)
	rotation = Vector3(photo_view.y, photo_view.x, photo_roll)
	var v: = basis * Vector3(Input.get_axis("left_car", "right_car"), 0, Input.get_axis("gas", "stop_car"))
	v.y += Input.get_axis("photo_down", "photo_up")
	var p: Vector3 = global_position + v.limit_length() * dt * (24 if Input.is_action_pressed("photo_fast") else 5.8)
	global_position = photo_origin + (p - photo_origin).limit_length(125)
	fov = photo_fov
	var a: = attributes as CameraAttributesPractical
	if RenderingServer.get_current_rendering_method() == &"forward_plus":
		a.dof_blur_far_enabled = photo_blur > 0.001
		a.dof_blur_near_enabled = photo_blur > 0.001
		a.dof_blur_far_distance = photo_focus + 0.715
		a.dof_blur_far_transition = maxf(0.35, photo_focus * 0.66)
		a.dof_blur_near_distance = maxf(0.12, photo_focus - 0.72)
		a.dof_blur_near_transition = maxf(0.25, photo_focus * 0.33)
		a.dof_blur_amount = photo_blur

func _process(delta: float) -> void :
	if not is_instance_valid(car) or static_view:
		return
	var dt: = minf(delta, 0.067)
	if photo:
		photo_step(dt)
	elif orbit:
		frame_orbit(dt)
	elif not get_tree().paused:
		update_camera(dt)

func frame_orbit(dt: float) -> void :
	orbit_time += dt * 0.106
	var xf: = subject.global_transform if is_instance_valid(subject) else car.global_transform
	var a: = - 0.962 + sin(orbit_time) * 0.4 + orbit_manual
	var size: Vector3 = subject.car.size if subject is CarShell else car.spec.size
	var d: = size.z * 1.672 * orbit_zoom
	var v: = Vector3(cos(a) * d, size.y * 1.345 + orbit_pitch, sin(a) * d)
	var pos: = xf * v
	fov = 39.5
	var aim: = xf.origin + Vector3.UP * size.y * 0.45
	var nf: = Transform3D(Basis.IDENTITY, pos).looking_at(aim)
	nf.origin -= nf.basis.x * (d * 0.205)
	global_transform = nf

func avoid(pivot: Vector3, pos: Vector3) -> Vector3:
	near_ray.from = pivot
	near_ray.to = pos
	var hit: = get_world_3d().direct_space_state.intersect_ray(near_ray)
	if not hit.is_empty():
		return hit.position + (pivot - pos).normalized() * 0.232 + Vector3.UP * 0.075
	return pos



const AVENUES: Array = [
	[Vector2(1468, -1435), Vector2(1561, -1384), Vector2(1613, -1320), Vector2(1630, -1245), Vector2(1612, -1129), Vector2(1572, -1063), Vector2(1462, -964), Vector2(1362, -891), Vector2(1309, -822)], 
	[Vector2(-266, 737), Vector2(-244, 706), Vector2(-182, 679), Vector2(-148, 667), Vector2(-104, 631), Vector2(-75, 586), Vector2(-53, 551), Vector2(-7, 565)], 
	[Vector2(-161, 674), Vector2(-131, 691), Vector2(-131, 711), Vector2(-148, 729), Vector2(-146, 747)], 
	[Vector2(-136, 927), Vector2(-119, 799), Vector2(-84, 701), Vector2(-12, 574), Vector2(40, 451)], 
	[Vector2(12, 201), Vector2(-32, 104), Vector2(-42, 30), Vector2(-27, -46), Vector2(20, -133), Vector2(57, -175)]
]
func street_framing(position_world: Vector3) -> float:
	var p: = Vector2(position_world.x, position_world.z)
	if not ((p.x > 1200.0 and p.y < -705.0) or (p.x > -353.0 and p.x < 170.0 and p.y > -291.0 and p.y < 1041.0)):
		return 0.0
	var distance2: = 12000.0
	for road: Array in AVENUES:
		for k in range(1, road.size()):
			var nearest: = Geometry2D.get_closest_point_to_segment(p, road[k - 1], road[k])
			distance2 = minf(distance2, p.distance_squared_to(nearest))
	return 1.0 - smoothstep(24.0, 101.0, sqrt(distance2))

func update_camera(dt: float) -> void :
	timer += dt
	var xf: = car.global_transform
	var speed_k: = clampf(car.speed / 86.0, 0, 1)
	var fwd: = - xf.basis.z
	var vm: = car.linear_velocity.normalized()
	if absf(fwd.y) > 0.92:
		fwd = gaze
	var dir: = fwd
	if car.speed > 4 and vm.dot(fwd) > 0.2:
		dir = fwd.lerp(vm, 0.264).normalized()
	dir.y = clampf(dir.y, - 0.421, 0.42)
	gaze = gaze.slerp(dir.normalized(), 1 - exp( - dt * (6.8 + speed_k * 2.3))).normalized() if easing else dir.normalized()
	var stick: = Input.get_vector("look_l", "look_r", "look_u", "look_d")
	if not rotating and not photo:
		var dest: = Vector2( - stick.x * 2.973, stick.y * 0.576)
		if Input.is_action_pressed("rearview"):
			dest.x = PI
		look = look.lerp(dest, 1.0 - exp( - dt * 9.93))
	var cam_xf: = Transform3D.IDENTITY
	var target_fov: = fov_base + speed_k * 12.0
	var rear: = Input.is_action_pressed("rearview")
	loss_view = move_toward(loss_view, 1.0 if car.disabled else 0.0, dt * (1.285 if car.disabled else 3.25))
	var reveal: = smoothstep(0.0, 1.0, loss_view)
	var localmode: = mode if not rear and not car.disabled else 0
	if is_instance_valid(car.shell):
		car.shell.set_cockpit(localmode == 2)
	if localmode == 0:
		var height: = car.spec.size.y
		var side: = 1.0 if car.damage_at.x <= 0.0 else -1.0
		var auto_yaw: = side * 0.733 * reveal * (1.0 - smoothstep(0.01, 0.52, absf(look.x)))
		var view: = gaze.rotated(Vector3.UP, look.x + auto_yaw)
		var right: = view.cross(Vector3.UP).normalized()
		view = view.rotated(right, - look.y)
		var up: = right.cross(view).normalized()


		var p: = xf.origin
		var headland: = smoothstep(1100.0, 1320.0, p.x) * smoothstep(-912.0, -761.0, p.z) * (1.0 - smoothstep(994.0, 1196.0, p.z))
		headland *= smoothstep(163.0, 380.0, absf(p.z + 217.0))
		var street: = street_framing(p) * (1.0 - smoothstep(13.5, 35.0, car.speed))
		street *= (1.0 - smoothstep(0.032, 0.592, look.length())) * (1.0 - reveal)
		headland *= (1.0 - reveal) * (1.0 - street)
		target_fov -= headland * 9.648 + street * 0.919
		var behind: = car.spec.size.z * 0.5 + 6.276 + speed_k * 1.038 + headland * 2.046 - street * 0.122
		var pos: = xf.origin - view * (behind + reveal * 2.826) + up * (height * 0.687 + 1.735 + headland * 0.714 + speed_k * 0.448 + 1.526 * reveal)
		var focus: = xf.origin + view * (5.435 - headland * 1.25 + speed_k * 1.84) + up * (height * 0.382 + 0.055)
		var flank: = headland * (1.0 - smoothstep(0.01, 0.47, look.length())) * (1.0 - speed_k * 0.84)
		pos -= right * flank * 0.413
		focus -= right * flank * 0.083



		var descent: = flank * (1.0 - smoothstep(10.0, 28.0, car.speed))
		target_fov += 4.479 * descent
		pos += (right * 0.061 - up * 0.976 + view * 0.871) * descent
		focus += (up * 0.488 - right * 0.051) * descent
		pos -= (right * 0.244 + up * 0.294) * street
		focus += (up * 0.814 - right * 0.356) * street


		var district: = Vector2((p.x + 155.0) / 184.0, (p.z - 675.0) / 142.0).length()
		var square: = (1.0 - smoothstep(0.377, 0.938, district)) * street


		var boulevard: = street * smoothstep(1230.0, 1410.0, p.x) * (1.0 - smoothstep(-1174.0, -1033.0, p.z))
		pos += (right * 0.215 - view * 0.512 + up * 0.145) * boulevard
		focus += (up * 1.019 + right * 0.039) * boulevard


		var high_street: = street * (1.0 - smoothstep(98.0, 233.0, Vector2(p.x + 33.0, p.z - 66.0).length()))
		pos -= (right * 0.168 + view * 0.367 - up * 0.146) * high_street
		focus -= (right * 0.048 - up * 0.09) * high_street
		target_fov -= 0.455 * high_street
		target_fov -= 1.241 * square
		pos -= (right * 0.154 + up * 0.365 + view * 0.411) * square
		focus += (up * 1.065 - right * 0.529) * square


		var inn: = square * (1.0 - smoothstep(24.0, 98.0, Vector2(p.x + 170.0, p.z - 675.0).length()))
		inn *= 1.0 - smoothstep(0.0, 0.56, look.length())
		pos += (up * 0.237 - view * 1.754 - right * 0.211) * inn
		focus += (up * 0.042 + right * 0.289) * inn
		target_fov -= 6.14 * inn
		focus = focus.lerp(xf.origin + Vector3.UP * 0.928, reveal)
		target_fov = lerpf(target_fov, 56.0, reveal)
		if is_inside_tree() and (pos - xf.origin).length() > 0.1:
			pos = avoid(xf.origin + Vector3.UP * (height * 0.83), pos)
		cam_xf = Transform3D(Basis.IDENTITY, pos).looking_at(focus, Vector3.UP)
		cam_xf.basis = cam_xf.basis.rotated( - cam_xf.basis.z, - car.steer * speed_k * 0.248)
	else:
		target_fov = 53.0 + speed_k * 14.0
		var localpos: = car.spec.hood
		var angle: = - 0.054
		if localmode == 2:
			localpos = car.spec.cockpit
			var high: = smoothstep(1.42, 1.86, car.spec.size.y)
			localpos.y -= 0.011 + high * 0.046 + 0.031 * smoothstep(1.412, 1.49, car.spec.size.y)
			localpos.z += 0.079

			if car.spec.model in ["Mirra", "Caligo"]: localpos.z += 0.095
			if car.spec.model == "Ferro": localpos.z += 0.051
			if car.spec.model in ["Ferro", "Mirra"]: localpos.y += 0.026
			angle = - 0.137 - high * 0.046
			target_fov = 72.0 + speed_k * 3.0 + high * 3.0
		elif localmode == 3:
			localpos = Vector3(0, 0.409, - car.spec.size.z * 0.5 - 0.218)
			angle = - 0.013
			target_fov = 62.0 + speed_k * 13
		var orientation: = xf.basis * Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, angle - look.y)
		cam_xf = Transform3D(orientation, xf * localpos)
	shake = move_toward(shake, 0, dt * 1.95)
	var s: = shake * shake * 0.147 + speed_k * speed_k * 0.0072
	if not shake_enabled: s = 0.0
	cam_xf.origin += cam_xf.basis * Vector3(sin(timer * 47.14), cos(timer * 65.5), sin(timer * 34.7)) * s
	fade = move_toward(fade, 0, dt * 3.96)
	global_transform = cam_xf.interpolate_with(switch_xf, smoothstep(0.0, 1.0, fade)) if fade > 0 else cam_xf
	if car.boosting: target_fov += 6.5
	fov = lerpf(fov, target_fov, 1.0 - exp( - dt * 5.5)) if easing else target_fov
