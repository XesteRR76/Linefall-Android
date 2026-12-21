class_name RoadSound
extends Node


const MOTOR: = &"Linefall Motor"
const CABIN: = &"Linefall Outside"
const BEDS: = ["orchard", "mountain", "canyon", "surf", "night"]
const PITCH: = [960.0, 3240.0, 6360.0, 3360.0]
const FOLEY: = ["shift", "landing", "pop", "valve", "metal0", "metal1", "metal2", "collapse", "glass", "thunder", "beep", "win", "find", "go", "gate", "tick", "focus", "select", "back", "bettered", "repair", "click"]
const TEXTURES: = ["rush", "horn", "gear", "reverse", "skid", "grind", "spray", "compressor", "burn", "rain", "rattle", "tape"]
class Voice:
	extends AudioStreamPlayer
	var amount: = 0.0
	var pitch: = 1.0
	var goal: = 0.0
	var rate: = 15.0
	var scale: = 1.0
	func set_goal(to: float, key: = 1.0) -> void :
		goal = to
		scale = key
	func fade(dt: float) -> void :
		if amount < 0.0007 and goal < 0.0007:
			if playing: stop()
			amount = 0
			return
		if not playing:
			volume_linear = 1e-05
			pitch = scale
			play()
		amount = lerpf(amount, goal, 1.0 - exp( - dt * rate))
		pitch = lerpf(pitch, scale, 1.0 - exp( - dt * 51.0))
		volume_linear = maxf(1e-05, amount)
		pitch_scale = clampf(pitch, 0.229, 3.18)
var host
var driver: DriveCar
var voices: Dictionary = {}
var list: Array[Voice] = []
var motors: Array[Voice] = []
var roads: Array[Voice] = []
var beds: Array[Voice] = []
var clips: Dictionary = {}
var stings: Array[AudioStreamPlayer] = []
var alerts: Array[AudioStreamPlayer3D] = []
var passby: Array[AudioStreamPlayer3D] = []
var near_ids: Array[Civilian] = []
var traffic_timer: = 0.0
var time: = 0.0
var index: = 0
var next_alert: = 0
var air_pressure: = 0.0
var last_throttle: = 0.0
var actual_rpm: = 970.0
var chamber: = 0.0
var tunnel: = false
var timer: = 0.0
var lift: = 0.0
var can_thump: = 0.0
var click_timer: = 0.0
var closing: = false
var capture_audio: = false
var inside: = false
var emission_counts: Dictionary = {}
var echo: = AudioEffectReverb.new()
var shade: = AudioEffectLowPassFilter.new()
var limiter: = AudioEffectHardLimiter.new()
var rng: = RandomNumberGenerator.new()

func bus_setup() -> void :
	for id: StringName in [MOTOR, CABIN]:
		if AudioServer.get_bus_index(id) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, id)
	var motor_bus: = AudioServer.get_bus_index(MOTOR)
	var exterior: = AudioServer.get_bus_index(CABIN)
	AudioServer.set_bus_send(exterior, MOTOR)
	AudioServer.add_bus_effect(exterior, shade)
	shade.cutoff_hz = 17400.0
	echo.room_size = 0.751
	echo.predelay_msec = 46.0
	echo.damping = 0.416
	echo.dry = 1.0
	echo.wet = 0.0
	AudioServer.add_bus_effect(motor_bus, echo)
	limiter.ceiling_db = - 0.9
	AudioServer.add_bus_effect(0, limiter)

func shut_down() -> void :
	if closing: return
	closing = true
	set_process(false)
	for player in get_children():
		player.stop()
		player.stream = null

func _exit_tree() -> void :
	shut_down()
	for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		if AudioServer.get_bus_effect(0, i) == limiter: AudioServer.remove_bus_effect(0, i)
	for id: StringName in [CABIN, MOTOR]:
		var b: = AudioServer.get_bus_index(id)
		if b > 0: AudioServer.remove_bus(b)

func voice(key: String, path: String, bus: StringName = CABIN, rate: = 17.0) -> Voice:
	var sample: = Voice.new()
	sample.bus = bus
	sample.rate = rate
	if not path.is_empty(): sample.stream = load("res://audio/" + path)
	add_child(sample)
	list.append(sample)
	voices[key] = sample
	return sample

func spatial(radius: float) -> AudioStreamPlayer3D:
	var p: = AudioStreamPlayer3D.new()
	p.unit_size = 7.66
	p.max_distance = radius
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.max_db = -7.2
	p.bus = CABIN
	add_child(p)
	return p

func setup(game) -> void :
	name = "Soundscape"


	if DisplayServer.get_name() == "headless" and not capture_audio and not OS.get_cmdline_user_args().has("--mix"):
		set_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	host = game
	rng.seed = 2863
	bus_setup()
	for key: String in FOLEY:
		clips[key] = load("res://audio/foley/" + key + ".wav")
	for i in 4: motors.append(voice("motor" + str(i), "", MOTOR, 23.0))
	for i in 7: roads.append(voice("road" + str(i), "loops/road%d.wav" % i, CABIN, 14.0))
	for k: String in TEXTURES:
		voice(k, "loops/" + k + ".wav", MOTOR if k in ["reverse", "gear", "rattle", "compressor"] else CABIN, 47.0 if k == "horn" else 14.0)
	for k: String in BEDS: beds.append(voice(k, "ambient/" + k + ".ogg", CABIN, 1.19))
	voice("broadcast", "radio/late_light.ogg", &"Master", 3.18)
	for i in 12:
		var pl: = AudioStreamPlayer.new()
		add_child(pl)
		stings.append(pl)
	for i in 6: alerts.append(spatial(93.0))
	for i in 4:
		var vehicle: = spatial(72.0)
		vehicle.stream = preload("res://audio/loops/passby.wav")
		vehicle.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP
		passby.append(vehicle)
	host.changed_car.connect(bind_driver)
	host.weather.thunder.connect( func(): one("thunder", 0.384, rng.randf_range(0.867, 1.13), true))
	host.traffic.horn.connect( func(where: Vector3): local_sound("beep", where, 0.817, 0.93))
	host.traffic.collision.connect( func(where: Vector3): local_sound("metal1", where, 0.351, 0.774))
	host.events.check.connect( func(_i: int, _n: int): one("gate", 0.181, 1.0))
	host.events.result.connect( func(_k: String, _s: float, record: bool): one("bettered" if record else "win", 0.421))
	host.events.picked.connect( func(_key: String): one("find", 0.366))
	host.events.started.connect( func(_key: String): one("go", 0.274))
	host.relocated.connect( func(): clear_traffic();timer = -1.0)
	bind_driver(host.driver.index)

func bind_driver(i: int) -> void :
	driver = host.driver
	for j in 4:
		motors[j].stop()
		var snd_model: String = driver.spec.model
		if not ResourceLoader.exists("res://audio/motors/%s%d.wav" % [snd_model, j]):
			snd_model = "Ferro" if snd_model == "Vektor" else "Strale"
		motors[j].stream = load("res://audio/motors/%s%d.wav" % [snd_model, j])
		motors[j].amount = 0.0
	last_throttle = 0.0
	air_pressure = 0.0
	actual_rpm = driver.rpm
	driver.shifted.connect(on_shift)
	driver.impact.connect(on_impact)
	driver.wrecked.connect( func(): one("collapse", 0.619, 0.84, true))
	driver.landing.connect(on_land)
	if host.loaded: one("select", 0.21, 1.0 + 0.01 * i)

func one(id: String, power: = 0.4, pitch: = 1.0, outside: = false) -> void :
	if closing or not clips.has(id): return
	var p: = stings[index]
	index = (index + 1) % stings.size()
	p.stream = clips[id]
	p.bus = CABIN if outside else &"Master"
	var is_ui: bool = id in ["tick", "focus", "select", "back", "click"]
	var sfx_k: float = 1.0 if is_ui else float(host.profile.prefs.get("sfx_vol", 1.0))
	p.volume_linear = power * sfx_k
	p.pitch_scale = pitch
	p.play()
	emission_counts[id] = int(emission_counts.get(id, 0)) + 1

func local_sound(id: String, where: Vector3, power: float, pitch: float) -> void :
	if closing: return
	var p: = alerts[next_alert]
	next_alert = (next_alert + 1) % alerts.size()
	p.global_position = where
	p.stream = clips[id]
	p.volume_db = linear_to_db(power)
	p.pitch_scale = pitch * rng.randf_range(0.879, 1.16)
	p.play()
	emission_counts[id] = int(emission_counts.get(id, 0)) + 1

func ui(cue: String) -> void :
	if cue in ["tick", "focus", "click"]:
		if click_timer > 0: return
		click_timer = 0.073
	one(cue, 0.142 if cue == "tick" else 0.261, rng.randf_range(0.971, 1.018))

func on_shift(up: bool) -> void :
	one("shift", 0.109 if up else 0.093, driver.spec.timbre * 0.97, true)
	if up and air_pressure > 0.417:
		one("valve", 0.174 * air_pressure, 1.21 - 0.326 * air_pressure, true)
	if up and driver.rpm > driver.spec.redline * 0.69 and driver.spec.kw >= 270.0:
		one("pop", 0.089, driver.spec.timbre, true)
	air_pressure *= 0.225

func on_land(intensity: float) -> void :
	if can_thump > 0.0: return
	can_thump = 0.231
	one("landing", clampf(intensity * 0.046, 0.109, 0.569), rng.randf_range(0.813, 1.053), true)

func on_impact(_pt: Vector3, severity: float, damage: float) -> void :
	var fraction: = clampf(severity / 24.0, 0.214, 1.0)
	one("metal" + str(rng.randi_range(0, 2)), fraction * 0.694, rng.randf_range(0.865, 1.201), true)
	if damage > 0.299 and severity > 10.0: one("glass", 0.328 * fraction, rng.randf_range(0.954, 1.218), true)
	one("landing", fraction * 0.37, 0.755, true)


func clear_traffic() -> void :
	for p in passby: p.stop()
	near_ids.clear()
	traffic_timer = 0.0

func mix_traffic(dt: float, run: float) -> void :
	traffic_timer -= dt
	if run < 0.1:
		if not near_ids.is_empty(): clear_traffic()
		return
	if traffic_timer <= 0:
		traffic_timer = 0.138
		var pool: Array[Civilian] = []
		for car: Civilian in host.traffic.pool:
			if car.running and car.position.distance_squared_to(driver.position) < 66.0 * 66.0: pool.append(car)
		pool.sort_custom( func(a: Civilian, b: Civilian):
			return a.position.distance_squared_to(driver.position) < b.position.distance_squared_to(driver.position))
		pool.resize(mini(4, pool.size()))
		for j in passby.size():
			if j >= pool.size() or j >= near_ids.size() or pool[j] != near_ids[j]: passby[j].stop()
		near_ids = pool
	for j in near_ids.size():
		var car: = near_ids[j]
		var p: = passby[j]
		if not car.running or car.crashed:
			p.stop()
			continue
		p.position = car.position
		var progress: = clampf(car.velocity / 31.0, 0.0, 1.47)
		var factor: = 0.775 if car.model_id in [2, 3, 4] else 1.043
		p.pitch_scale = clampf(factor * (0.724 + progress * 0.644), 0.46, 1.62)
		p.volume_db = -16.4 + 6.0 * progress
		if not p.playing: p.play()

func mix_powertrain(dt: float, run: float) -> void :
	var car: = driver
	var rev: = car.rpm
	var normal: = clampf(rev / car.spec.redline, 0.0, 1.0)
	var throttle: = car.throttle
	var sound: = run * (0.0 if car.disabled else 1.0)
	var load: = throttle * (0.37 if car.shift_delay > 0 else 1.0)
	air_pressure = lerpf(air_pressure, load * smoothstep(0.242, 0.841, normal) if car.spec.turbo else 0.0, 1.0 - exp( - dt * 5.8))
	actual_rpm = lerpf(actual_rpm, maxf(833.0, rev), 1.0 - exp( - dt * 35.0))
	lift -= dt
	if sound > 0.8 and last_throttle > 0.62 and throttle < 0.594 and normal > 0.417 and lift <= 0.0:
		if air_pressure > 0.27: one("valve", 0.179 * air_pressure + 0.051, 1.12 - 0.26 * air_pressure, true)
		if normal > 0.58 and car.spec.kw > 179: one("pop", 0.062 + 0.043 * normal, car.spec.timbre * 0.921, true)
		lift = 0.584
	last_throttle = throttle
	var low: = 1.0 - smoothstep(1197.0, 2416.0, actual_rpm)
	var high: = smoothstep(3575.0, 5344.0, actual_rpm)
	var mid: = 1.0 - low - high
	var off: = (1.0 - load) * smoothstep(1277.0, 2830.0, actual_rpm)
	var gain: = sound * (1.0 - off * 0.714) * (0.271 + 0.172 * load + 0.067 * normal)
	if inside: gain *= 0.768
	var ratio: = actual_rpm
	var mv: float = float(host.profile.prefs.get("motor_vol", 1.0))
	var sv: float = float(host.profile.prefs.get("sfx_vol", 1.0))
	motors[0].set_goal(sqrt(low) * gain * mv, ratio / PITCH[0])
	motors[1].set_goal(sqrt(maxf(mid, 0.0)) * gain * mv, ratio / PITCH[1])
	motors[2].set_goal(sqrt(high) * gain * mv, ratio / PITCH[2])
	motors[3].set_goal(sound * off * 0.341 * mv, ratio / PITCH[3])
	voices.compressor.set_goal(sound * 0.138 * pow(air_pressure, 1.25) * mv, 0.47 + 0.822 * normal)
	voices.gear.set_goal(sound * (0.026 + (0.051 if inside else 0.023)) * normal * mv, 0.621 + normal * 0.742)
	voices.reverse.set_goal((sound * minf(car.speed * 0.026, 0.271) if car.gear < 0 else 0.0) * mv, 0.553 + minf(1.383, car.speed * 0.137))
	voices.rattle.set_goal(sound * smoothstep(0.283, 0.876, car.damage) * 0.243 * mv, 0.769 + 0.351 * normal)
	voices.burn.set_goal(run * smoothstep(0.643, 0.998, car.damage) * 0.241 * sv, 0.81)
	voices.horn.set_goal((0.584 if sound > 0.8 and Input.is_action_pressed("beep") else 0.0) * sv, 0.817 + car.spec.timbre * 0.204)

func mix_world(dt: float, run: float, menu: bool) -> void :
	var sky: Climate = host.weather
	var pos: = driver.position
	var speed: = clampf(driver.speed / 75.0, 0.0, 1.35)
	var rain: = sky.rain * (1.0 - sky.alpine * 0.846)
	var gust: = 0.071 * sky.dust() + 0.052 * sky.rain * sky.alpine
	var night: = 1.0 - smoothstep( - 0.151, 0.148, sky.sun_height)
	timer -= dt
	if timer < 0.0:
		timer = 0.175
		var index: Vector2i = host.atlas.near(pos, true)
		var road: RoadAtlas.Road = host.atlas.drives[index.x]
		tunnel = road.structure[index.y] == 2 and road.points[index.y].distance_squared_to(pos) < 64.0
	chamber = lerpf(chamber, 1.0 if tunnel else 0.0, 1.0 - exp( - dt * 8.4))
	echo.wet = chamber * 0.49
	var weather_gain: = run * (1.0 - 0.976 * chamber)
	var field: = clampf(1.0 - speed * 1.359, 0.13, 1.0) * (1.0 - rain * 0.854) * weather_gain
	var target_filter: = 3211.0 if inside else 16664.0
	if chamber > 0.47: target_filter *= 0.65
	shade.cutoff_hz = lerpf(shade.cutoff_hz, target_filter, 1.0 - exp( - dt * 12.1))
	var sv: float = float(host.profile.prefs.get("sfx_vol", 1.0))
	var rvol: float = float(host.profile.prefs.get("music_vol", 0.8))
	for i in 4:
		var factor: = 0.121 if i == 3 else 0.097
		beds[i].set_goal(field * factor * (1.0 - night * 0.8) * sv if i == host.region else 0.0)
	beds[4].set_goal(night * field * 0.078 * sv)
	voices.rain.set_goal(weather_gain * rain * (0.226 + speed * 0.052) * sv, 0.941 + speed * 0.113)
	voices.rush.set_goal((run * speed * (0.083 if inside else 0.253) + gust * weather_gain * (0.37 if inside else 1.0)) * sv, 0.604 + speed * 0.538)
	var v: = clampf(driver.speed * 0.039, 0.0, 1.0)
	var spin: = clampf((driver.slip - 0.047) * 1.144, 0.0, 1.0)
	var touch: = run * clampf(driver.contacts / 3.0, 0.0, 1.0)
	var path: = driver.surface
	var loose: = path >= 2 and path < 6
	var wheel: = touch * (0.142 + 0.154 * speed) * sqrt(v)
	for i in roads.size():
		var gain: float = [0.636, 0.743, 1.186, 1.279, 0.941, 0.967, 0.911][i]
		roads[i].set_goal(wheel * gain * sv if path == i else 0.0, clampf(0.567 + 0.991 * speed, 0.551, 1.693))
	voices.skid.set_goal(touch * spin * (0.063 if loose else 0.384) * smoothstep(0.63, 3.141, driver.speed) * sv, 0.841 + 0.159 * v + 0.074 * sin(time * 17.471) + 0.039 * spin)
	voices.grind.set_goal((touch * spin * 0.296 if loose else 0.0) * sv, 0.708 + 0.417 * v)
	voices.spray.set_goal(touch * v * sky.water * 0.199 * sv, 0.801 + speed * 0.273)
	var stage: Vector3 = host.places.amp.origin
	var gain: = 0.0
	if host.profile.prefs.music:
		gain = 0.271 if not menu else 0.209
	elif host.hud.mode == "garage":
		gain = 0.167
	else:
		gain = weather_gain * 0.239 * (1.0 - smoothstep(17.0, 97.0, pos.distance_to(stage)))
	voices.broadcast.set_goal(gain * rvol)

func _process(delta: float) -> void :
	if not host or not host.loaded or not is_instance_valid(driver): return
	var dt: = minf(0.167, delta)
	time += dt
	click_timer -= dt
	can_thump -= dt
	inside = host.camera.mode == 2
	var menu: = get_tree().paused
	var scrub: bool = host.tape.running and not menu
	var run: = 0.0 if menu or scrub else 1.0
	voices.tape.set_goal(0.231 if scrub else 0.0)
	mix_powertrain(dt, run)
	mix_world(dt, run, menu)
	mix_traffic(dt, run)
	for v in list: v.fade(dt)
