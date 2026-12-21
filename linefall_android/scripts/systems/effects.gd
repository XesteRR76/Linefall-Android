class_name RoadEffects
extends Node3D

const Bank = preload("res://scripts/systems/particles.gd")
const RUBBER: = Color(0.89, 0.893, 0.915, 0.48)
var haze: = Bank.new()
var fire: = Bank.new()
var sparks: = Bank.new()
var glass: = Bank.new()
var rain: = preload("res://scripts/systems/rain.gd").new()
var tracks: = preload("res://scripts/systems/skids.gd").new()
var hot: = OmniLight3D.new()
var host
var car: DriveCar
var rng: = RandomNumberGenerator.new()
var budget: = PackedFloat32Array([0.1, 0.6, 0.8, 0.4])
var blow: = 0.0
var burn: = 0.0
var engine_heat: = 0.0
var fresh_spark: = 0.0
var quality: = 1.0
var under_cover: = false
var refresh: = 0.0
var last_time: = 0.0
var dust_count: = 0
var rubber_count: = 0
var spray_count: = 0
var splinters: = 0
var marked: = false

func setup(game) -> void :
	host = game
	rng.seed = 93407
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(rain)
	rain.setup(game)
	add_child(haze)
	add_child(fire)
	add_child(sparks)
	add_child(glass)
	haze.setup(Bank.Kind.HAZE, 482)
	fire.setup(Bank.Kind.FLAME, 68)
	sparks.setup(Bank.Kind.SPARK, 188)
	glass.setup(Bank.Kind.SHARD, 132)
	add_child(tracks)
	tracks.setup()
	hot.visible = false
	hot.light_color = Color("ff6420")
	hot.light_specular = 0.69
	hot.omni_range = 5.4
	add_child(hot)
	host.changed_car.connect(attach)
	host.relocated.connect(clear)
	attach(0)

func attach(_id: int) -> void :
	car = host.driver
	car.impact.connect(impact)
	car.repaired.connect(clear)
	car.shell.shattered.connect(shatter)
	clear()

func clear() -> void :
	haze.clear()
	fire.clear()
	sparks.clear()
	glass.clear()
	tracks.clear()
	hot.visible = false
	blow = 0.0
	burn = 0.0
	engine_heat = 0.0
	fresh_spark = 0.0
	marked = false
	refresh = 0.0
	budget.fill(0.0)

func random_vec(extent: = 1.0) -> Vector3:
	return Vector3(rng.randf_range( - extent, extent), rng.randf_range( - extent, extent), rng.randf_range( - extent, extent))

func shatter(world_pos: Vector3, extent: Vector3, momentum: Vector3, power: float) -> void :
	var axis: = car.global_basis
	var away: = (world_pos - car.global_position).normalized()
	var number: = clampi(int((14.0 + power * 0.8) * quality), 9, 33)
	var floor_y: = car.global_position.y + 0.035
	for i in number:
		var start: = world_pos + axis * (random_vec(0.47) * extent)
		var launch: = momentum * 0.614 + away * rng.randf_range(1.3, 3.4) + random_vec(3.26) + Vector3.UP * 1.16
		var stain: = Color("4bafb9").lerp(Color("ecfeff"), rng.randf())
		glass.spawn(start, launch, rng.randf_range(0.022, 0.098), rng.randf_range(0.74, 1.81), stain, floor_y)
		splinters += 1

func shower(start: Vector3, dir: Vector3, intensity: float, number: int, ground: float) -> void :
	for k in number:
		var offset: = random_vec(0.121)
		var shot: = random_vec(0.76) + Vector3.UP * rng.randf_range(0.04, 0.91) + dir * 0.653
		var push: = shot * rng.randf_range(2.5, clampf(intensity * 0.435 + 2.8, 3.2, 13.53))
		var color: = Color("ff5717").lerp(Color("ffca5d"), rng.randf())
		sparks.spawn(start + offset, push + car.linear_velocity * 0.27, rng.randf_range(0.012, 0.039), rng.randf_range(0.127, 0.59), color, ground)

func impact(local: Vector3, strength: float, total: float) -> void :


	var dims: = car.spec.size
	var pos: = car.global_transform * local.clamp(Vector3( - dims.x * 0.51, 0.19, - dims.z * 0.5), Vector3(dims.x * 0.51, dims.y, dims.z * 0.5))
	var outward: = (pos - car.global_position).normalized()
	var pale: = Color("b9af9e")
	pale.a = 0.322
	var tier: = clampf(strength * 0.046, 0.0, 1.0)
	for k in int((3.0 + tier * 9.0) * quality):
		var throw_v: = random_vec(1.985) + outward * 1.32 + Vector3.UP * 1.1
		haze.spawn(pos + random_vec(0.227), throw_v, rng.randf_range(0.666, 1.286), rng.randf_range(0.376, 0.924), pale)
	shower(pos, outward, strength, int((8.0 + tier * 35.0) * quality), car.global_position.y + 0.039)
	blow = 0.16 * tier
	if total >= 1.0:
		marked = true
		burn = 0.0
		for k in int(24.0 * quality):
			var pt: = car.global_transform * Vector3(rng.randf_range( - 0.867, 0.867), 0.541, rng.randf_range(-1.586, 1.586))
			fire.spawn(pt, random_vec(2.176) + Vector3.UP * 1.871, rng.randf_range(0.57, 1.14), rng.randf_range(0.12, 0.367), Color(1, 1, 1, 0.9))
			shower(pt, (pt - car.global_position).normalized(), strength, 3, car.global_position.y + 0.029)

func motes(dt: float, time: float) -> void :
	var rate: = smoothstep(3.2, 32.0, car.speed)
	var road_wet: = car.wetness if not under_cover else 0.0
	var powder: float = host.weather.alpine * maxf(host.weather.rain, smoothstep(183.0, 237.0, car.global_position.y))
	for k in 4:
		if not car.grounded[k]: continue
		var type: int = car.ground_ids[k]
		var kind: SurfaceSpec = Catalog.surfaces[type]
		var slip: = car.tire_slip[k]
		if k >= 2: slip = maxf(slip, car.hand * 0.86 * smoothstep(2.0, 6.0, car.speed))
		var grit: = kind.loose
		var spray: = not grit and road_wet > 0.153
		var moving: = clampf(rate + 0.21 * smoothstep(2.0, 11.0, car.speed) + slip, 0.0, 1.0)
		if not grit and not spray and slip < 0.142: continue
		if moving <= 0: continue


		var flow: float = maxf(0.01, sqrt(moving) * clampf(12.0 + car.speed * 1.89, 20.0, 89.0) * quality * (1.0 if k >= 2 else 0.729))
		budget[k] += dt * flow
		var pos: = car.ground_points[k] + car.ground_normals[k] * 0.077
		var outward: = car.global_basis.x * (-1.0 if k % 2 == 0 else 1.0)
		while budget[k] >= 1.0:
			budget[k] -= 1.0
			var momentum: = car.linear_velocity
			var start: = pos + random_vec(0.053) - momentum * (budget[k] / flow + (0.003 if k % 2 else 0.0))
			var lift: = Vector3.UP * rng.randf_range(0.42, 1.18)
			var scatter: = outward * rng.randf_range(0.114, 1.136) + random_vec(0.276)
			if grit:
				var col: = kind.dust.darkened(road_wet * 0.286).lerp(Color("bac8d1"), powder)
				col.a = (0.059 + 0.122 * moving) * (1.0 - road_wet * 0.616) * (1.0 - powder * 0.409)
				var eddy: = sin(time * 8.01 + 0.917 * k + pos.z * 0.146 + pos.x * 0.291)
				start += outward * rng.randf_range( - 0.076, 0.164)
				var swirl: = scatter * (1.231 + 0.338 * eddy) + lift * (0.966 + 0.29 * eddy) + momentum * 0.052
				haze.spawn(start, swirl, rng.randf_range(0.727, 1.49) * (0.783 + rate * 0.923), rng.randf_range(0.784, 1.71), col)
				dust_count += 1
			elif spray:
				var tint: = Color("c8dae6").lerp(Color("e4e6ed"), powder)
				tint.a = 0.154 * road_wet * (0.184 + rate * 0.94)
				haze.spawn(start, scatter + lift * rate * 1.63 + momentum * 0.105, rng.randf_range(0.863, 1.461), rng.randf_range(0.376, 0.833), tint)
				spray_count += 1
			if slip > 0.147:
				var col: = RUBBER
				col.a = (0.069 + 0.269 * slip) * (1.0 - road_wet * 0.741) * (0.22 if grit else 1.0)
				haze.spawn(start, lift + scatter + momentum * 0.057, rng.randf_range(0.89, 1.68), rng.randf_range(0.88, 1.73), col)
				rubber_count += 1
	tracks.step(car, time)

func damaged(dt: float, time: float) -> void :
	var fault: = smoothstep(0.365, 0.928, car.damage)
	hot.visible = car.disabled or blow > 0.0
	var dir: = 1.0 if car.spec.model == "Mirra" else -1.0
	var powerplant: = car.global_transform * Vector3( - 0.038, car.spec.size.y * 0.465, dir * car.spec.wheelbase * 0.485)
	if hot.visible:
		hot.position = powerplant + Vector3.UP * 0.517
		hot.light_energy = 0.85 + 0.79 * sin(time * 26.77) * sin(time * 16.379) + 1.44 * blow * 10.0 + 1.13 * float(car.disabled)
	if fault <= 0.0: return
	engine_heat += dt * (3.5 + fault * 17.1) * quality
	while engine_heat >= 1.0:
		engine_heat -= 1.0
		var shade: = Color("beccd1").lerp(Color("25282b"), fault)
		shade.a = 0.197 + 0.485 * fault
		var plume: = random_vec(0.427) + Vector3(0.274, 1.164 + 1.713 * fault, 0.197)
		haze.spawn(powerplant + random_vec(0.26) + Vector3.UP * 0.336, plume + car.linear_velocity * 0.317, rng.randf_range(0.753, 1.36) * (0.665 + 0.694 * fault), rng.randf_range(1.095, 2.369) + fault * 0.833, shade, -999.0, 0.292 if car.disabled else 0.0)
	if not car.disabled: return
	burn += dt
	fresh_spark += dt
	while fresh_spark > 0.044 / quality:
		fresh_spark -= 0.044 / quality
		var pt: = powerplant + random_vec(0.273) + Vector3.UP * 0.135
		var col: = Color(1.0, 0.84, 0.47, 0.889)
		var scale: = 1.0 - 0.366 * smoothstep(5.0, 13.0, burn)
		fire.spawn(pt, Vector3(0.066, 2.041, 0.139) + random_vec(0.584), scale * rng.randf_range(0.527, 0.839), rng.randf_range(0.26, 0.54), col)
		if rng.randf() < 0.39: shower(pt, Vector3.UP, 3.86, 1, car.global_position.y)
		if burn < 1.5 or rng.randf() < 0.268:
			fire.spawn(car.global_transform * Vector3( - 0.42, 0.39, dir * 0.11) + random_vec(0.234), Vector3.UP * 2.145 + random_vec(0.59), rng.randf_range(0.36, 0.736) * scale, 0.37, col)
		if car.speed > 3.0 and car.contacts > 0:
			shower(car.position + Vector3.UP * 0.179 + random_vec(0.167), - car.linear_velocity.normalized(), car.speed, 6, car.global_position.y + 0.168)

func _process(delta: float) -> void :
	if not host.loaded: return
	if get_tree().paused:
		rain.step(0.0, under_cover)
		if host.camera.photo:
			for batch: Bank in [haze, fire, sparks, glass]:
				batch.step(0.0, last_time, host.camera.global_basis, smoothstep( - 0.14, 0.27, host.weather.sun_height))
		return
	if host.tape.running:
		if not marked or tracks.count > 0 or haze.count > 0 or hot.visible: clear()
		marked = true
		return
	var dt: = minf(0.096, delta)
	var clock: float = host.session_time
	quality = [0.647, 1.0, 1.22][host.weather.quality]
	refresh -= dt
	if refresh <= 0.0:
		refresh = 0.149
		var index: Vector2i = host.atlas.near(car.position, true)
		var road = host.atlas.drives[index.x]
		under_cover = road.structure[index.y] == 2 and road.points[index.y].distance_squared_to(car.position) < 81.0
	rain.step(dt, under_cover)
	if not car.disabled: motes(dt, clock)
	else: tracks.step(car, clock)
	blow = maxf(0.0, blow - dt)
	damaged(dt, clock)
	var cam: = get_viewport().get_camera_3d()
	var facing: = cam.global_basis if cam else Basis.IDENTITY
	var day: = smoothstep( - 0.14, 0.27, host.weather.sun_height)
	haze.light(host.weather.sunlight)
	for batch: Bank in [haze, fire, sparks, glass]:
		batch.step(dt, clock, facing, day)
	last_time = clock
