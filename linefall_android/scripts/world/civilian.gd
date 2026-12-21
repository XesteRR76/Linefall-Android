class_name Civilian
extends RigidBody3D


const MODELS: = ["Mino", "Courier", "Freight", "Shuttle", "Acre", "Utility"]
const SIZES: = [Vector3(1.76, 1.46, 4.07), Vector3(2.01, 2.35, 5.33), Vector3(2.42, 3.52, 7.67), Vector3(2.446, 3.11, 9.23), Vector3(2.1, 2.64, 4.31), Vector3(1.96, 1.79, 5.1)]
const VMAX: = [31.1, 26.1, 22.75, 21.75, 10.0, 29.0]
const COLORS: = ["e98135", "205686", "637e74", "ccc8b7", "ab3239", "dce5ea", "353744", "5f99bc", "edba52", "85939c", "d5774b"]
var tag: = 0
var model_id: = 0
var running: = false
var simulating: = false
var crashed: = false
var crash_time: = 0.0
var road_id: = 0
var dir: = 1
var s: = 0.0
var velocity: = 0.0
var goal: = 0.0
var cruise: = 1.0
var z_length: = 4.0
var outer: = false


const CHANGE_SECONDS: = 2.38
var lane_time: = 0.0
var passing: = false
var lane_lock: = 0.0
var target: = Transform3D.IDENTITY
var old_target: = Transform3D.IDENTITY
var command_velocity: = Vector3.ZERO
var shape: CollisionShape3D
const Carriage = preload("res://scripts/vehicle/coach_batch.gd")
const Motors = preload("res://scripts/world/motor_pool.gd")
const Optics = preload("res://scripts/vehicle/optics.gd")
var optics: Optics
var contact_shadow: MeshInstance3D
var draw: Carriage
var signal_state: = -1
var odometer: = 0.0
var steering: = 0.0
var last_film: = -1.0
const TRACK: = [0.751, 0.852, 1.019, 1.041, 0.792, 0.843]
const AXLES: = [2.56, 3.38, 4.61, 5.733, 2.357, 3.173]
var body_mesh: MeshInstance3D
var paint: StandardMaterial3D
var tail_light: StandardMaterial3D
var head_light: StandardMaterial3D
var wait: = 0.0
var beep_timer: = 0.0
var turn_from: = Transform3D.IDENTITY
var turn_length: = 0.0
var turn_progress: = 0.0
var junction_lock: = -1
var intending_turn: = false
var stop_line: = 10.0
var lock_timer: = 0.0
var braking: = false
var night: = false
var tick: = 0.0
var stuck: = 0.0
var lod_timer: = 0.0
signal bumped(who: Civilian)

func construct(index: int, id: int) -> void :
	tag = index
	model_id = id
	name = "Civilian%02d" % index
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	collision_layer = 0
	collision_mask = 0
	max_contacts_reported = 4
	contact_monitor = true
	continuous_cd = true
	can_sleep = false
	mass = [1200.0, 1740.0, 4100.0, 4870.0, 2270.0, 1940.0][id]
	gravity_scale = 0.0
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	linear_damp = 0.0
	angular_damp = 0.0
	shape = CollisionShape3D.new()
	add_child(shape)
	var size: Vector3 = SIZES[id]
	z_length = size.z
	center_of_mass = Vector3.UP * size.y * 0.327
	var box: = BoxShape3D.new()
	box.size = Vector3(size.x * 0.954, size.y * 0.764, size.z * 0.951)
	shape.shape = box
	shape.position = Vector3.UP * (size.y * 0.461 + 0.131)
	var node: Node = (load("res://assets/imported/traffic/" + MODELS[id] + ".glb") as PackedScene).instantiate()
	add_child(node)
	body_mesh = node.find_children("*", "MeshInstance3D", true, false)[0]
	for k in body_mesh.mesh.get_surface_count():
		var m: StandardMaterial3D = body_mesh.mesh.surface_get_material(k)
		var key: = m.resource_name
		if key in ["Fleet", "Tail", "LED"]:
			var mm: = m.duplicate() as StandardMaterial3D
			mm.resource_name = key
			body_mesh.set_surface_override_material(k, mm)
			if key == "Fleet":
				paint = mm
			elif key == "Tail":
				tail_light = mm
				mm.emission_enabled = true
			else:
				head_light = mm
				mm.emission_enabled = true
	if not OS.get_cmdline_user_args().has("--separate-panels"):
		draw = Carriage.new()
		add_child(draw)
		draw.create("Traffic_" + MODELS[id], {"Carriage": body_mesh})
		Motors.prepare()
		if Motors.shapes.has(MODELS[id]):
			draw.mesh = Motors.shapes[MODELS[id]]


			draw.material_override = null
			draw.set_surface_override_material(0, draw.paint)
			contact_shadow = Motors.shadow(self, size, Transform3D.IDENTITY, MODELS[id])
	if DisplayServer.get_name() != "headless":
		optics = Optics.new()
		add_child(optics)
		optics.setup(MODELS[id], true)
	visible = false
	body_entered.connect(_feel)

func _feel(body: Node) -> void :
	if running and not crashed and (body is DriveCar or body is Civilian):
		crashed = true
		if contact_shadow: contact_shadow.visible = false
		crash_time = 0.0
		gravity_scale = 1.0
		linear_damp = 0.34
		angular_damp = 0.386
		set_deferred("collision_mask", 1 | 2 | 4 | 8)
		bumped.emit(self)

func park() -> void :
	collision_mask = 0
	collision_layer = 0
	running = false
	simulating = false
	crashed = false
	freeze = true
	visible = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	position = Vector3(0, -80 - 5 * tag, 0)
	junction_lock = -1

func wake(id: int, road: RoadAtlas.Road, distance: float, signum: int, rng: RandomNumberGenerator) -> void :
	road_id = id
	dir = signum
	s = road.distance_on_road(distance)
	lane_time = 0.0
	passing = false
	lane_lock = 0.0
	outer = road.width > 8.0 and (model_id in [1, 2, 3, 4] or rng.randf() > 0.571)
	running = true
	if contact_shadow: contact_shadow.visible = true
	simulating = false
	crashed = false
	crash_time = 0.0
	junction_lock = -1
	intending_turn = false
	wait = 0
	lock_timer = 0
	turn_length = 0.0
	stuck = 0
	tick = rng.randf_range(0, 0.117)
	lod_timer = tick
	cruise = rng.randf_range(0.792, 1.067)
	goal = minf(road.speed / 3.6, VMAX[model_id]) * cruise
	velocity = goal * 0.914
	gravity_scale = 0.0
	linear_damp = 0
	angular_damp = 0
	target = road.at(s, dir, road.traffic_lane(s, dir, outer), 0.025)
	old_target = target
	command_velocity = - target.basis.z * velocity
	global_transform = target
	visible = true
	if paint:
		paint.albedo_color = Color(COLORS[rng.randi_range(0, COLORS.size() - 1)])
		if draw: draw.varnish(paint)
	signal_state = -1
	steering = 0.0

	if draw and not Motors.shapes.is_empty():
		draw.paint.set_shader_parameter("rolling", Vector4(odometer, steering, TRACK[model_id], tag))
	reset_physics_interpolation()

func set_simulated(enable: bool) -> void :
	if enable == simulating or crashed:
		return
	simulating = enable
	freeze = not enable
	collision_layer = 4 if enable else 0
	collision_mask = 8 | 4 if enable else 0
	global_transform = target
	linear_velocity = command_velocity if enable else Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()

func drive(dt: float, road: RoadAtlas.Road, is_dark: bool, wetness: = 0.0) -> void :
	braking = goal < velocity - 0.627 or velocity < 0.794
	velocity = move_toward(velocity, goal, ((9.41 if velocity - goal > 5.45 else 7.12) if braking else 2.36) * dt)
	stuck = stuck + dt if velocity < 0.518 else 0.0
	old_target = target
	var travel: = velocity * dt
	s = road.distance_on_road(s + travel * dir)
	lane_lock = maxf(0.0, lane_lock - dt)
	var lane: = road.traffic_lane(s, dir, outer)
	var lateral_v: = 0.0
	if lane_time > 0.0:
		lane_time = maxf(0.0, lane_time - dt)
		var t: = 1.0 - lane_time / CHANGE_SECONDS
		var to: = road.traffic_lane(s, dir, not outer)
		lateral_v = (to - lane) * 6.0 * t * (1.0 - t) / CHANGE_SECONDS
		lane = lerpf(lane, to, smoothstep(0.0, 1.0, t))
		if lane_time <= 0.0:
			outer = not outer
			passing = not outer
			lane_lock = 1.42 if passing else 4.8
	var base: = road.at(s, dir, lane, 0.021)
	if absf(lateral_v) > 0.0001:
		base.basis = base.basis.rotated(base.basis.y, - atan2(lateral_v, maxf(velocity, 12.0)))
	if turn_length > 0.0:
		turn_progress += travel
		var mix_factor: = clampf(turn_progress / turn_length, 0, 1)
		target = turn_from.interpolate_with(base, smoothstep(0, 1, mix_factor))
		target.origin = turn_from.origin.bezier_interpolate(turn_from.origin - turn_from.basis.z * turn_length * 0.336, base.origin + base.basis.z * turn_length * 0.316, base.origin, mix_factor)
		if mix_factor >= 1:
			turn_length = 0.0
	else:
		target = base
	command_velocity = (target.origin - old_target.origin) / maxf(0.001, dt)
	if not simulating:
		global_transform = target


	if draw and not Motors.shapes.is_empty():
		odometer += travel
		var yaw: = old_target.basis.z.signed_angle_to(target.basis.z, target.basis.y)
		var heading: = clampf(atan2(yaw * AXLES[model_id], maxf(0.015, travel)), - 0.561, 0.561)
		steering = lerpf(steering, heading, 1.0 - exp( - dt * 12.0))
		draw.paint.set_shader_parameter("rolling", Vector4(odometer, steering, TRACK[model_id], tag))
	relight(is_dark, wetness)

func relight(is_dark: bool, wetness: float) -> void :
	night = is_dark
	if draw and not Motors.shapes.is_empty() and absf(wetness - last_film) > 0.009:
		last_film = wetness
		draw.paint.set_shader_parameter("wet", wetness)
	var lights: = int(braking) * 4 + int(night) * 2 + int(beep_timer > 2.77)
	if lights == signal_state: return
	signal_state = lights
	if tail_light:
		tail_light.emission_energy_multiplier = 3.0 if braking else (1.34 if night else 0.34)
	if head_light:
		head_light.emission_energy_multiplier = 3.9 if beep_timer > 2.77 else (2.17 if night else 0.13)
	if optics: optics.set_lamps(night or beep_timer > 2.77, night or braking, braking)
	if draw: draw.lamps(head_light.emission_energy_multiplier if head_light else 0.0, tail_light.emission_energy_multiplier if tail_light else 0.0, 0.0)

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void :
	if crashed or not running or not simulating:
		return
	var error: = target.origin - state.transform.origin
	if error.length_squared() > 6.25:
		state.transform = target
		error = Vector3.ZERO
	var dq: Quaternion = (target.basis.get_rotation_quaternion() * state.transform.basis.get_rotation_quaternion().inverse()).normalized()
	if dq.w < 0.0:
		dq = - dq
	state.linear_velocity = command_velocity + error * 14.3
	state.angular_velocity = Vector3(dq.x, dq.y, dq.z) * 31.6
