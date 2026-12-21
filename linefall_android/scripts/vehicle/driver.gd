class_name DriveCar
extends RigidBody3D

signal impact(point: Vector3, strength: float, damage_fraction: float)
signal landing(weight: float)
signal shifted(up: bool)
signal wrecked
signal repaired

const CLEARANCE: = 0.85
const G: = 9.81
var index: = 3
var spec: CarSpec
var setup: Dictionary
var stats: Dictionary
var assists: Dictionary = Catalog.ASSISTS.duplicate()
var shell: CarShell
var accelerator: = 0.0
var brake_key: = 0.0
var boost_key: = 0.0
var nitro: = 1.0
var boosting: = false
var wheel_input: = 0.0
var hand: = 0.0
var steer: = 0.0
var throttle: = 0.0
var brake: = 0.0
var speed: = 0.0
var forward_speed: = 0.0
var lateral_speed: = 0.0
var gear: = 1
var rpm: = 970.0
var surface: = 0
var contacts: = 0
var air_time: = 0.0
var grip_weather: = 1.0
var wetness: = 0.0
var slip: = 0.0
var tire_slip: = PackedFloat32Array([0, 0, 0, 0])
var is_night: = false
var lights_mode: = 0
var damage: = 0.0
var disabled: = false
var allow_damage: = true
var assist_active: = 0
var ray: = PhysicsRayQueryParameters3D.new()
var collision_body: CollisionShape3D
var shift_delay: = 0.0
var backwards_wait: = 0.0
var ground_points: Array[Vector3] = []
var ground_normals: Array[Vector3] = []
var grounded: = [false, false, false, false]
var ground_ids: = [0, 0, 0, 0]
var centers: Array[Vector3] = []
var spring: = PackedFloat32Array([0, 0, 0, 0])
var loads: = PackedFloat32Array([0, 0, 0, 0])
var spin: = PackedFloat32Array([0, 0, 0, 0])
var wheel_rads: = PackedFloat32Array([0, 0, 0, 0])
var travel: = PackedFloat32Array([0, 0, 0, 0])
var drive_spin: = 0.0
var cooldown: = 0.25
var previous_v: = Vector3.ZERO
var last_transform: = Transform3D.IDENTITY
var last_angular: = Vector3.ZERO
var debug_floor: = -1
var road_normal: = Vector3.UP
var traction: = 1.0
var acceleration: = 0.0
var last_impact: = 0.0
var impact_speed: = 0.0
var damage_at: = Vector3.ZERO
var override_transform: Variant = null
var override_velocity: = Vector3.ZERO
var override_angular: = Vector3.ZERO
var pending_recovery: = false
var generation: = 0

func initialize(car_index: int, profile: Dictionary, visuals: bool = true) -> void :
	index = car_index
	spec = Catalog.cars[index]
	setup = profile
	continuous_cd = true
	custom_integrator = true
	can_sleep = false
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = spec.com
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0
	angular_damp = 0
	collision_layer = 8
	collision_mask = 1 | 2 | 4
	max_contacts_reported = 8
	contact_monitor = true
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.32
	physics_material_override.bounce = 0.14
	ray.collision_mask = 1
	ray.collide_with_bodies = true
	ray.hit_back_faces = true
	var dims: = spec.size
	collision_body = CollisionShape3D.new()
	var shape: = BoxShape3D.new()
	shape.size = Vector3(dims.x * 0.971, dims.y * 0.655 - spec.ride, dims.z * 0.966)
	shape.margin = 0.044
	collision_body.shape = shape
	collision_body.position = Vector3(0, spec.ride + 0.024 + shape.size.y * 0.5, 0)
	add_child(collision_body)
	var top: = CollisionShape3D.new()
	var cap: = BoxShape3D.new()
	cap.size = Vector3(dims.x * 0.739, dims.y * 0.336, dims.z * 0.416)
	top.position = Vector3(0, dims.y * 0.826, 0.143)
	top.shape = cap
	add_child(top)
	if visuals:
		shell = CarShell.new()
		add_child(shell)
		shell.build(spec, profile)
		if DisplayServer.get_name() != "headless": shell.seat_driver()
	for k in 4:
		centers.append(Vector3((-1 if k % 2 == 0 else 1) * spec.track_width * 0.5, 0, (-1 if k < 2 else 1) * spec.wheelbase * 0.5))
		ground_points.append(Vector3.ZERO)
		ground_normals.append(Vector3.UP)
	refresh(profile)
	last_transform = transform

func refresh(profile: Dictionary) -> void :
	setup = profile
	stats = Catalog.computed(index, profile)
	mass = stats.mass
	if is_instance_valid(shell):
		shell.customize(profile)

func teleport(xf: Transform3D, velocity: = Vector3.ZERO, angular: = Vector3.ZERO) -> void :
	override_transform = xf
	override_velocity = velocity
	override_angular = angular
	global_transform = xf
	linear_velocity = velocity
	angular_velocity = angular
	previous_v = velocity
	last_transform = xf
	last_angular = angular
	cooldown = 0.48
	steer = 0.0
	contacts = 0
	air_time = 0
	travel.fill(0)
	grounded.fill(false)
	tire_slip.fill(0)
	slip = 0.0
	spring.fill(0)
	spin.fill(0)
	backwards_wait = 0
	shift_delay = 0
	drive_spin = 0
	gear = 1
	speed = velocity.length()
	forward_speed = - xf.basis.z.dot(velocity)
	while gear < spec.gears.size() and speed * _ratio(gear) * 9.5493 / spec.radius > spec.redline * 0.86:
		gear += 1
	rpm = maxf(950, speed * _ratio(gear) * 9.5493 / spec.radius)
	reset_physics_interpolation()

func repair() -> void :
	generation += 1
	disabled = false
	damage = 0
	nitro = 1.0
	boosting = false
	cooldown = 0.48
	last_impact = 0
	impact_speed = 0.0
	damage_at = Vector3.ZERO
	if shell:
		shell.restore()
	repaired.emit()

func shift(direction: int) -> void :
	if disabled or shift_delay > 0.02:
		return
	var next: = clampi(gear + direction, -1, spec.gears.size())
	if next == 0:
		next = -1 if direction < 0 else 1
	if gear == next or (next * gear < 0 and absf(forward_speed) > 2.0):
		return
	gear = next
	shift_delay = 0.128 if direction > 0 else 0.092
	shifted.emit(direction > 0)

func _ratio(number: int) -> float:
	return (3.17 if number < 0 else spec.gears[number - 1]) * stats.gear

func _engine(dt: float) -> float:
	shift_delay = maxf(0, shift_delay - dt)
	var gas: = accelerator
	var stop: = brake_key
	if assists.auto:
		if gear > 0 and stop > 0.08 and gas < 0.04 and forward_speed < 0.52:
			backwards_wait += dt
			if backwards_wait > 0.223 or forward_speed < - 0.83:
				gear = -1
				backwards_wait = 0
		elif gear < 0 and gas > 0.08 and forward_speed > - 0.49:
			gear = 1
			backwards_wait = 0
		else:
			backwards_wait = 0
		if gear < 0:
			gas = brake_key
			stop = accelerator
	throttle = move_toward(throttle, 0.0 if disabled else gas, dt * (5.7 if gas > throttle else 9.6))
	brake = move_toward(brake, maxf(stop, 1.0 if disabled else 0), dt * 12.0)
	var vel: = absf(forward_speed)
	var ratio: = _ratio(gear)
	var driveline: = (vel + drive_spin) * ratio * 9.5492966 / spec.radius
	var target: = maxf(driveline, 911.0 + throttle * minf(2140, maxf(0, 2550 - vel * 232)))
	if contacts == 0:
		target = lerpf(target, spec.redline, throttle * 0.52)
	if disabled:
		target = 0
	rpm = move_toward(rpm, minf(spec.redline * 1.04, target), dt * (18800 if shift_delay <= 0 else 13100))
	if assists.auto and gear > 0 and shift_delay <= 0 and contacts > 1 and hand < 0.2:
		if driveline > spec.redline * 0.928 and gear < spec.gears.size():
			shift(1)
		elif gear > 1 and vel * _ratio(gear - 1) * 9.5493 / spec.radius < spec.redline * (0.71 if throttle > 0.4 else 0.56):
			shift(-1)
	var curve: = spec.torque_curve
	var x: = clampf(rpm / spec.redline, 0, 0.999) * float(curve.size() - 1)
	var tq: = lerpf(curve[int(x)], curve[int(x) + 1], fmod(x, 1.0)) * float(stats.torque)
	var torque_force: = tq * ratio * 0.941 / spec.radius
	var available: = minf(torque_force, float(stats.kw) * 942.0 / maxf(vel, 3.0))
	var limit: = (61.0 if gear < 0 else float(stats.speed)) / 3.6
	var was_boosting: = boosting
	if not disabled:
		var charge: = 0.045
		if slip > 0.22 and vel > 6.0: charge += 0.13
		if brake > 0.4 and vel > 8.0: charge += 0.06
		nitro = minf(1.0, nitro + charge * dt)
	boosting = not disabled and boost_key > 0.2 and nitro > (0.015 if was_boosting else 0.08) and throttle > 0.1 and gear > 0
	if boosting:
		nitro = maxf(0.0, nitro - 0.25 * dt)
		available *= 1.35
		limit *= 1.12
	var soft: = clampf((limit - vel) * 0.48, 0, 1)
	if driveline > spec.redline * 1.018 and shift_delay <= 0:
		soft = 0
	var curtain: = 0.21 if shift_delay > 0.038 else 1.0
	if disabled:
		return 0.0
	return throttle * signf(float(gear)) * available * soft * curtain * (1.0 - 0.615 * pow(damage, 2.22))

func _contact_damage(state: PhysicsDirectBodyState3D) -> void :
	if not allow_damage or disabled or cooldown > 0 or state.get_contact_count() == 0:
		return
	var severity: = 0.0
	var place: = Vector3.ZERO
	var primary: = 0
	for k in state.get_contact_count():
		var n: = state.get_contact_local_normal(k)
		var rel: = previous_v - state.get_contact_collider_velocity_at_position(k)
		var strike: = maxf( - rel.dot(n), state.get_contact_impulse(k).length() / maxf(mass, 1.0))
		var pt: = state.get_contact_local_position(k)
		if n.y > 0.72:
			strike = maxf(0, strike - 6.8) * 0.68
		if strike > severity:
			severity = strike
			primary = k
			place = pt
	if severity > 3.45:


		var shared: = 1.0
		var collider: = state.get_contact_collider(primary)
		var axis: = state.get_contact_local_normal(primary)
		var region: = state.get_contact_local_shape(primary)
		for k in state.get_contact_count():
			if k == primary or state.get_contact_collider(k) != collider or state.get_contact_local_shape(k) != region: continue
			if axis.dot(state.get_contact_local_normal(k)) < 0.917: continue
			place += state.get_contact_local_position(k)
			shared += 1.0
		place = state.transform.affine_inverse() * (place / shared)
		cooldown = 0.35
		absorb(place, severity, previous_v)

func absorb(local: Vector3, severity: float, world_velocity: Vector3) -> void :
	if disabled or not allow_damage or severity < 3.45:
		return
	var k: = clampf((severity - 2.25) / 35.2, 0, 1.12)
	damage = clampf(damage + pow(k, 1.255) * clampf(1.16 - mass / 10050.0, 0.82, 1.09), 0, 1)
	last_impact = severity
	impact_speed = world_velocity.length()
	damage_at = local
	disabled = damage >= 1
	if shell:
		_apply_shell_hit.call_deferred(local, severity, world_velocity, damage, generation)
	impact.emit(local, severity, damage)
	if disabled:
		wrecked.emit()

func _apply_shell_hit(local: Vector3, strength: float, v: Vector3, total: float, id: int) -> void :
	if id == generation and is_instance_valid(shell) and is_inside_tree():
		shell.strike(local, strength, v, total)

func _suspension(state: PhysicsDirectBodyState3D, xf: Transform3D, v: Vector3, w: Vector3, dt: float) -> void :
	var new_contacts: = 0
	var base: = mass * G * 0.25
	var sum: = Vector3.ZERO
	var selected: = -1
	var normal_load: = 0.0
	var up: = xf.basis.y
	var com: = xf * center_of_mass
	var space: = state.get_space_state()
	var ground_offset: = 0.007
	for k in 4:
		var ref: = xf * centers[k]
		ray.from = ref + up * CLEARANCE
		ray.to = ref - up * (spec.travel + 0.08)
		var hit: = space.intersect_ray(ray)
		grounded[k] = false
		spring[k] = - spec.travel
		loads[k] = 0
		if not hit.is_empty():
			var p: Vector3 = hit.position
			var norm: Vector3 = hit.normal
			var compression: = (p - ref).dot(up) + ground_offset
			if norm.dot(up) > 0.38 and compression >= - spec.travel and compression < 0.675:
				new_contacts += 1
				grounded[k] = true
				ground_points[k] = p
				ground_normals[k] = norm
				sum += norm
				spring[k] = clampf(compression, - spec.travel, spec.travel)
				var collider: Object = hit.collider
				var surface_index: int = collider.get_meta(&"surface", 0)
				if surface_index < 0 and collider.has_method(&"surface_at"):
					surface_index = collider.surface_at(p)
				if debug_floor >= 0:
					surface_index = debug_floor
				if surface_index == 0 and wetness > 0.62:
					surface_index = 6
				ground_ids[k] = surface_index
				if selected < 0 or k == 1:
					selected = surface_index
				var vert: = (v + w.cross(p - com)).dot(norm)
				var load: = base + spring[k] * float(stats.spring) - vert * float(stats.damp) * (1.0 if vert > 0.0 else 0.82)
				loads[k] = clampf(load, 0.0, base * 8.4)
				normal_load += loads[k]
		travel[k] = move_toward(travel[k], clampf(spring[k], - 0.83 * spec.travel, 0.75 * spec.ride), dt * 3.25)
	if new_contacts > 0:
		if contacts == 0 and air_time > 0.18:
			landing.emit(maxf(absf(v.y), normal_load / (mass * G)))
		air_time = 0
		surface = selected
		road_normal = sum.normalized()
	else:
		air_time += dt
	contacts = new_contacts
	for k in [0, 2]:
		if grounded[k] and grounded[k + 1]:
			var diff: float = (spring[k] - spring[k + 1]) * stats.bar
			loads[k] = maxf(0, loads[k] + diff)
			loads[k + 1] = maxf(0, loads[k + 1] - diff)

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void :
	if not spec:
		return
	var dt: = state.step
	if override_transform != null:
		state.transform = override_transform
		state.linear_velocity = override_velocity
		state.angular_velocity = override_angular
		override_transform = null
	var xf: = state.transform
	var basis: = xf.basis
	var up: = basis.y
	var fwd: = - basis.z
	var right: = basis.x
	var v: = state.linear_velocity
	var w: = state.angular_velocity
	var com: = xf * center_of_mass
	var old_speed: = speed
	speed = v.length()
	acceleration = lerpf(acceleration, (speed - old_speed) / dt, 0.137)
	forward_speed = fwd.dot(v)
	lateral_speed = right.dot(v)
	cooldown -= dt
	last_impact = move_toward(last_impact, 0, dt * 23.0)
	_contact_damage(state)
	_suspension(state, xf, v, w, dt)
	var engine: = _engine(dt)
	if disabled:


		state.linear_velocity = (v + (Vector3.DOWN * G - v * speed * 0.00095) * dt).limit_length(138.0)
		state.angular_velocity = w.limit_length(7.1) * exp( - 0.246 * dt)
		previous_v = state.linear_velocity
		last_transform = xf
		last_angular = state.angular_velocity
		drive_spin = 0.0
		tire_slip.fill(0)
		slip = 0.0
		assist_active = 0
		steer = 0.0
		return
	var fast: = absf(forward_speed)
	var steering_max: = deg_to_rad(spec.lock_deg) / (1.0 + 0.043 * fast + 0.00171 * fast * fast)
	var steer_target: = wheel_input * steering_max
	if assists.steer and hand < 0.5:
		steer_target += clampf(atan2(lateral_speed, maxf(6.0, fast)) * 0.318, - 0.142, 0.142) * clampf((fast - 3.0) * 0.175, 0, 1) * signf(forward_speed)
	steer = move_toward(steer, 0.0 if disabled else steer_target, dt * maxf(0.52, steering_max * 4.6) * (1.424 if steer * wheel_input <= 0 else 1.0))
	var force: = Vector3.DOWN * mass * G - v * float(stats.drag) * speed
	var torque: = Vector3.ZERO
	if contacts >= 2:
		force -= up * fast * fast * float(stats.df)
		var roll: = w.dot(fwd)
		var pitch: = w.dot(right)
		torque -= fwd * roll * mass * 0.437 + right * pitch * mass * 0.832
		torque -= up * w.dot(up) * mass * 0.151
	else:

		torque -= w * mass * 0.321
		if air_time > 0.13 and up.y > 0.12:
			torque += up.cross(Vector3.UP) * mass * 1.685
	var slip_sum: = 0.0
	var spin_extra: = 0.0
	var rolling: = 0.0
	assist_active = 0
	var vmin: = (0.049 if absf(wheel_input) < 0.1 else 0.114)
	var loss: = 1.0 - damage * 0.106
	for k in 4:
		var isfront: = k < 2
		var angle: = - steer if isfront else 0.0
		var diff: = spec.split if isfront else 1.0 - spec.split
		if not grounded[k]:
			tire_slip[k] = 0.0
			wheel_rads[k] = move_toward(wheel_rads[k], (rpm / _ratio(gear) / 9.5493 * signf(gear) if diff > 0.1 else 0.0), dt * 154.0)
			spin[k] = fposmod(spin[k] + dt * wheel_rads[k], TAU)
			continue
		var n: = ground_normals[k]
		var contact: = ground_points[k]
		var arm: = contact - com
		var local_v: = v + w.cross(arm)
		var along: = fwd.rotated(up, angle).slide(n).normalized()
		var across: = along.cross(n).normalized()
		var vx: = local_v.dot(across)
		var vz: = local_v.dot(along)
		var kind: SurfaceSpec = Catalog.surfaces[ground_ids[k]]
		var grip: float = spec.grip[ground_ids[k]] * kind.grip * stats.grip * grip_weather * loss
		if kind.loose:
			grip *= stats.loose
		if k == 0:
			traction = grip
		var load: = loads[k]
		var normal: = n * load
		force += normal
		torque += arm.cross(normal)
		var limit: = grip * load
		var paired: = k ^ 1
		var distribute: = clampf(load / maxf(load + loads[paired], 1), 0.16, 0.84)
		var drive: = engine * diff * lerpf(0.5, distribute, spec.lsd)
		var bias: float = stats.bias if isfront else 1.0 - stats.bias
		var requested: = brake * mass * 6.171 * bias * float(stats.brake)
		var parking: = hand * load * 1.945 if not isfront else 0.0
		var brake_force: = minf((requested + parking), absf(vz) * mass * 0.21 / dt)
		var locked: = brake_force > limit * 0.997 and fast > 2.2
		var squeal: = 0.0
		if locked and assists.abs and parking < 0.1:
			brake_force = limit * 0.935
			locked = false
			assist_active |= 1
		elif locked:
			limit *= 0.826
			squeal = 0.727
		if absf(drive) > limit * 1.032:
			var excess: = clampf((absf(drive) - limit) / maxf(2000, limit), 0, 1.4)
			if assists.tcs and hand < 0.15:
				drive = signf(drive) * limit * 0.946
				assist_active |= 2
			else:
				limit *= 1.0 - 0.178 * excess
				squeal = maxf(squeal, excess * 0.91)
				spin_extra = maxf(spin_extra, minf(17.0, excess * 9.0))
		var longitudinal: = drive - signf(vz) * brake_force
		var rolling_force: = load * (kind.resistance + 0.008 * (1 - throttle))
		rolling += rolling_force
		longitudinal -= clampf(vz * 347.3, - rolling_force, rolling_force)
		var sa: = atan2(vx, maxf(3.2, absf(vz)))
		var stiffness: = 9.62 if isfront else 10.278
		var fraction: = tanh(sa * stiffness)
		var loss_side: = 1.0 - clampf((absf(sa) - 0.162) * 0.521, 0, 0.214)
		if not isfront:
			loss_side *= 1.0 - hand * 0.769
		if locked:
			loss_side *= 0.519
		var lateral: = - limit * fraction * loss_side
		var resultant: = Vector2(longitudinal, lateral).limit_length(limit)
		var friction: = along * resultant.x + across * resultant.y
		force += friction
		torque += (arm + up * spec.com.y * 0.372).cross(friction)
		var desired_spin: = (vz + signf(drive) * spin_extra * minf(1, diff * 2)) / spec.radius
		if locked:
			desired_spin = 0
		wheel_rads[k] = move_toward(wheel_rads[k], desired_spin, dt * 488.0)
		spin[k] = fposmod(spin[k] + dt * wheel_rads[k], TAU)
		var sliding: = clampf((absf(sa) - vmin) * 3.652, 0, 1)
		var skidding: = maxf(sliding, squeal)
		tire_slip[k] = lerpf(tire_slip[k], skidding, dt * 21.6)
		slip_sum += skidding
	drive_spin = lerpf(drive_spin, spin_extra, 0.133)
	slip = lerpf(slip, slip_sum * 0.25, dt * 16.0)
	if contacts >= 2 and assists.esc and hand < 0.12 and fast > 5.0:
		var desired_yaw: = clampf( - tan(steer) * forward_speed / spec.wheelbase, -13.76 / fast, 13.76 / fast)
		var error: = desired_yaw - w.dot(up)
		var amount: = clampf(absf(lateral_speed) / fast * 6.5 + 0.168, 0, 1)
		var correction: = clampf(error * 3.73, -4.5, 4.5) * amount
		torque += up * mass * correction
		force -= right * mass * clampf(lateral_speed * 0.533, -2.5, 2.5) * amount
		if absf(correction) > 0.348:
			assist_active |= 4
	if contacts > 2 and throttle < 0.035 and speed < 0.485 and up.y > 0.94:
		var planar: = Vector3(v.x, 0, v.z)
		force.x = - planar.x * mass * minf(1.0 / dt, 21.0)
		force.z = - planar.z * mass * minf(1.0 / dt, 21.0)
		torque -= up * w.dot(up) * mass * 5.0
	state.linear_velocity = (v + force * dt / mass).limit_length(138.0)
	state.angular_velocity = (w + state.inverse_inertia_tensor * (torque * dt)).limit_length(6.35)
	previous_v = state.linear_velocity
	last_transform = xf
	last_angular = state.angular_velocity

func _physics_process(_dt: float) -> void :
	if not shell:
		return
	var display_speed: = 0.0 if absf(forward_speed) < 0.4 and absf(lateral_speed) < 0.4 and speed < 2.0 else speed
	shell.animate(steer, spin, travel, stats.camber, rpm, display_speed, gear)
	shell.shadow.visible = contacts >= 2 and basis.y.y > 0.65
	if shell.shadow.visible:
		var sum: = Vector3.ZERO
		var mean: = Vector3.ZERO
		for k in 4:
			if grounded[k]:
				sum += ground_normals[k]
				mean += ground_points[k]
		var n: = sum.normalized()
		var frame: = basis.inverse()
		var local_n: = frame * n
		var right: = local_n.cross(Vector3.BACK).normalized()
		if right.length_squared() > 0.8:
			shell.shadow.basis = Basis(right, local_n, right.cross(local_n))
			shell.shadow.position = local_n * ((mean / contacts - position).dot(n) + 0.033)
	refresh_lights()

func refresh_lights() -> void :
	shell.lights( not disabled and (is_night if lights_mode == 0 else lights_mode == 1), not disabled and (brake > 0.08 or hand > 0.1), gear < 0 and not disabled)

func remove_debris() -> void :
	if shell:
		CarShell.WreckParts.dissolve(shell.debris)

func load_damage(data: Dictionary) -> void :
	if not shell: return
	generation += 1
	cooldown = 0.49
	shell.restore_state(data)
	damage = shell.damage
	disabled = damage >= 1
	last_impact = 0
	impact_speed = 0.0
	damage_at = Vector3.ZERO if shell.bends.is_empty() else shell.bends[-1].p
