class_name CarShell
extends Node3D

signal shattered(center: Vector3, extent: Vector3, momentum: Vector3, force: float)

const Batch = preload("res://scripts/vehicle/coach_batch.gd")
var batch: Batch
const Windscreen = preload("res://scripts/vehicle/windscreen.gd")
var wipers: Windscreen
const Racer = preload("res://scripts/vehicle/racer.gd")
var racer: Racer
const WreckParts = preload("res://scripts/vehicle/wreck_parts.gd")
const TAGS: = ["FL", "FR", "RL", "RR"]
const PANELS: = ["Bumper_F", "Bumper_R", "Panel_FL", "Panel_FR", "Panel_RL", "Panel_RR", "Door_L", "Door_R", "Hood", "Hatch", "Sill_L", "Sill_R", "Roof", "Spoiler", "Engine", "Body", "Scoop", "Rack", "Trim", "Vents"]
var nodes: Dictionary = {}
var mats: Dictionary = {}
var enamels: Dictionary = {}
var glazing: = ShaderMaterial.new()
var tyre: ShaderMaterial
var alloy: ShaderMaterial
var rotor: ShaderMaterial
var dampness: = -2.0
var cracks: Dictionary = {}
var fresh: Dictionary = {}
var mirror_layout: Dictionary = {}
var originals: Dictionary = {}
var origins: Dictionary = {}
var stocks: Dictionary = {}
var templates: Dictionary = {}
var strains: Dictionary = {}
var lost: Dictionary = {}
var bends: Array[Dictionary] = []
var wheels: Array[Node3D] = []
var hubs: Array[Node3D] = []
var disc: Array[MeshInstance3D] = []
const Optics = preload("res://scripts/vehicle/optics.gd")
var optics: Optics
var spill: OmniLight3D
var twin_spill: OmniLight3D
var lamps: Array[SpotLight3D] = []
var axle: Array[Vector3] = []
var car: CarSpec
var damage: float = 0.0
var variant: Dictionary
var headlamps: = false
var cockpit: = false
var readouts: Array[Label3D] = []
var last_speed: = -1
var last_gear: = -5
var last_rpm: = -1
var imperial: = false
var light_state: = -1
var sunlight_meter: = 0.0
var original_color: = Color.WHITE
var shadow: MeshInstance3D
var debris: Array[RigidBody3D] = []
var loose_paint: Dictionary = {}
var rng: = RandomNumberGenerator.new()

func build(spec: CarSpec, config: Dictionary) -> void :
	car = spec
	glazing = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/glazing.gdshader"))
	glazing.set_shader_parameter("touring", spec.model in ["Strale", "Vektor"])
	tyre = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/radial.gdshader"))
	alloy = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/rim.gdshader"))
	rotor = alloy.duplicate() as ShaderMaterial
	rotor.set_shader_parameter("brake", true)
	rng.seed = 9817
	var file: = "res://art/geometry/" + spec.model + "Touring.glb"
	var res: = load(file) as PackedScene
	var assembly: = res.instantiate()
	add_child(assembly)
	for child in assembly.find_children("*", "MeshInstance3D", true, false):
		var node: = child as MeshInstance3D
		var key: = String(node.name).get_slice("__", 1)
		nodes[key] = node
		node.layers = 2
		origins[key] = node.transform
		originals[key] = node.mesh
		var table: Array[Material] = []
		for k in node.mesh.get_surface_count():
			var original: = node.mesh.surface_get_material(k) as StandardMaterial3D
			var id: = original.resource_name


			if id in ["CabinMirror", "Mirrors"]:
				mirror_layout[key] = {"slot": k, "uv": node.mesh.surface_get_arrays(k)[Mesh.ARRAY_TEX_UV]}
			if id.begins_with("Paint_"):
				id = "Paint"
			if not mats.has(id):
				var material: = original.duplicate() as StandardMaterial3D
				material.resource_name = id
				if id == "Glass":
					material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					material.albedo_color = Color(0.068, 0.149, 0.227, 0.43)
					material.roughness = 0.148
					material.metallic = 0.37
					material.cull_mode = BaseMaterial3D.CULL_BACK
				elif id == "Dials":
					var face: = preload("res://art/finish/instruments.png")
					material.albedo_texture = face
					material.albedo_color = Color(0.462, 0.462, 0.462)
					material.emission_enabled = true
					material.emission_texture = face
					material.emission = Color.WHITE
					material.emission_energy_multiplier = 1.171
				elif id == "Plate" and car.model in ["Strale", "Vektor"]:
					material.albedo_texture = preload("res://art/finish/registry.png")
					material.albedo_color = Color(0.842, 0.842, 0.842)
				elif id in ["LED", "Tail", "Reverse", "Dial"]:
					material.emission_enabled = true
					material.emission = material.albedo_color
				mats[id] = material
			table.append(mats[id])
			node.set_surface_override_material(k, mats[id])
		fresh[key] = table
		if key.begins_with("Glass"):
			var fracture: = ShaderMaterial.new()
			fracture.shader = preload("res://shaders/fracture.gdshader")
			fracture.set_shader_parameter("side", key in ["Glass_L", "Glass_R"])
			fracture.set_shader_parameter("lean", 1.0 if key == "Glass_F" else -1.0)
			cracks[key] = fracture
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for tag: String in TAGS:
		var tp: Vector3 = nodes["Wheel_" + tag].position
		axle.append(tp)
		var hub: = Node3D.new()
		hub.name = "Suspension" + tag
		hub.position = tp
		add_child(hub)
		hubs.append(hub)
		var wheel: = Node3D.new()
		hub.add_child(wheel)
		wheels.append(wheel)
		for prefix: String in ["Wheel_", "Spokes_", "Aero_", "Disc_"]:
			var segment: MeshInstance3D = nodes[prefix + tag]
			segment.reparent(hub if prefix == "Disc_" else wheel, false)
			segment.position = Vector3.ZERO
			if prefix == "Disc_":
				disc.append(segment)
	var lenses: Array = Optics.CENTRES[spec.model]
	var projected: = RenderingServer.get_current_rendering_method() == "forward_plus" and DisplayServer.get_name() != "headless"
	for side in [-1, 1]:
		var lamp: = SpotLight3D.new()
		add_child(lamp)
		lamp.light_color = Color("e6f6ff")
		lamp.position = lenses[0] * Vector3(side, 1.0, 1.0) + Vector3.FORWARD * 0.234
		lamp.rotation_degrees = Vector3(-3.5, - side * 3.569, 0)
		lamp.spot_angle = 36.0 if projected else 24.7
		lamp.spot_range = 86.0
		lamp.spot_attenuation = 0.464
		lamp.light_energy = 17.4 if projected else 15.8
		if projected:
			lamp.light_projector = preload("res://art/finish/low_beam.png")
			lamp.shadow_enabled = true
			lamp.shadow_bias = 0.046
			lamp.shadow_normal_bias = 0.84
			lamp.shadow_blur = 1.414
			lamp.shadow_opacity = 0.818
			lamp.shadow_caster_mask = 1 | 8
		lamp.light_specular = 0.098
		lamp.light_volumetric_fog_energy = 0.025
		lamp.spot_angle_attenuation = 1.31
		lamp.visible = false
		lamps.append(lamp)
	spill = OmniLight3D.new()
	spill.position = lenses[1] + Vector3.BACK * 0.302
	spill.omni_attenuation = 0.669
	spill.omni_range = 3.563


	spill.light_cull_mask &= ~ 2
	spill.light_specular = 0.082
	spill.light_volumetric_fog_energy = 0.25
	spill.visible = false
	add_child(spill)
	twin_spill = spill.duplicate(0) as OmniLight3D
	twin_spill.position.x *= -1.0
	add_child(twin_spill)
	if DisplayServer.get_name() != "headless":
		optics = Optics.new()
		add_child(optics)
		optics.setup(spec.model)
	shadow = MeshInstance3D.new()
	var contact: = BoxMesh.new()
	var reach: = Vector2(spec.size.x * 0.803, spec.size.z * 0.772)
	contact.size = Vector3(reach.x * 2.0, 0.68, reach.y * 2.0)
	shadow.mesh = contact
	var mat: = ShaderMaterial.new()
	mat.shader = preload("res://shaders/contact.gdshader")
	mat.set_shader_parameter("half_extent", reach)
	mat.set_shader_parameter("tyres", Vector2(spec.track_width, spec.wheelbase) * 0.5 / reach)
	shadow.material_override = mat
	shadow.layers = 2
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position.y = 0.026
	add_child(shadow)
	if not OS.get_cmdline_user_args().has("--separate-panels"):
		batch = Batch.new()
		add_child(batch)
		batch.create(spec.model, nodes)
		batch.detail_panels(spec.model, nodes, fresh, originals)

	for id: String in nodes:
		for k in fresh[id].size():
			if fresh[id][k] == mats.Paint:
				var skin: = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/distressed.gdshader"))
				skin.set_shader_parameter("heritage", 1.0 if car.model in ["Strale", "Vektor"] else 0.0)
				skin.set_shader_parameter("offset", origins[id].origin)
				enamels[id] = skin
				fresh[id][k] = skin
			elif fresh[id][k] == mats.Glass:
				fresh[id][k] = glazing
			elif id.get_slice("_", 0) in ["Wheel", "Spokes", "Aero"]:
				var wheel_part: String = fresh[id][k].resource_name
				if wheel_part in ["Rubber", "Tread"]: fresh[id][k] = tyre
				elif wheel_part == "Rim": fresh[id][k] = alloy
				elif wheel_part == "Steel": fresh[id][k] = rotor
			nodes[id].set_surface_override_material(k, fresh[id][k])


	for id: String in nodes:
		if id in PANELS or id.get_slice("_", 0) in ["Glass", "Lights", "Mirror", "Interior", "Steering", "Stripes"]:
			var records: Array[Array] = []
			var base: Mesh = originals[id]
			for i in base.get_surface_count():
				records.append(base.surface_get_arrays(i))
			stocks[id] = records
			_templates(id, base)
	customize(config)
	lights(false, false, false)
	_mount_dials()
	if DisplayServer.get_name() != "headless":
		wipers = Windscreen.new()
		wipers.fit(self, spec.model)

func seat_driver() -> void :
	racer = Racer.new()
	add_child(racer)
	racer.fit(car)
	racer.interior(cockpit)

func _mount_dials() -> void :
	var a: Vector3 = nodes.Needle_RPM.position
	var b: Vector3 = nodes.Needle_Speed.position
	var centers: Array[Vector3] = [a, b, a.lerp(b, 0.5)]
	var retro: = car.model in ["Lido", "Ferro"]
	for i in 3:
		var item: = Label3D.new()
		item.visible = false
		item.layers = 16
		item.name = ["RevDigits", "SpeedDigits", "GearDigits"][i]
		item.font = preload("res://art/fonts/OpenSans-ExtraBold.ttf")
		item.font_size = 37 if i < 2 else 45
		item.pixel_size = 0.000591 if i < 2 else 0.000704
		item.position = centers[i] + Vector3(0.0, - 0.02 if i < 2 else 0.016, 0.017 if i < 2 else 0.026)
		item.modulate = Color("ffcf8f") if retro else (Color("ccefff") if i < 2 else Color("deff47"))
		item.outline_size = 7
		item.outline_modulate = Color("06131e")
		item.shaded = false
		item.double_sided = false
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(item)
		readouts.append(item)

func _counters(rpm: float, speed_mps: float, gear: int) -> void :
	var value: = 0 if speed_mps < 0.48 else roundi(speed_mps * (2.236936 if imperial else 3.6))
	var rev: = roundi(rpm / 100.0)
	if last_speed != value:
		readouts[1].text = "%03d" % value
		last_speed = value
	if last_rpm != rev:
		readouts[0].text = "%.1f" % (rev * 0.1)
		readouts[0].modulate = Color("ff5024") if rpm > car.redline * 0.879 else Color("ffb280")
		last_rpm = rev
	if last_gear != gear:
		readouts[2].text = "R" if gear < 0 else str(gear)
		last_gear = gear

func customize(config: Dictionary) -> void :
	variant = config
	original_color = Color(config.paint)
	var p: StandardMaterial3D = mats.Paint
	p.albedo_color = Color("302c2a") if damage >= 1.0 else original_color.darkened(0.356 * damage)
	p.roughness = [0.216, 0.761, 0.294][int(config.finish)]
	p.metallic = [0.32, 0.115, 0.708][int(config.finish)]
	p.clearcoat_enabled = int(config.finish) != 1
	p.clearcoat = 0.625
	p.clearcoat_roughness = 0.18
	p.roughness = minf(0.929, p.roughness + damage * 0.478)
	if batch:
		batch.varnish(p)
		batch.paint.set_shader_parameter("charred", damage >= 1.0)
	for panel: ShaderMaterial in enamels.values():
		panel.set_shader_parameter("paint", p.albedo_color)
		panel.set_shader_parameter("finish", Vector3(p.roughness, p.metallic, p.clearcoat if p.clearcoat_enabled else 0.0))
	mats.Rim.albedo_color = Color(Catalog.ALLOYS[int(config.rim)])
	alloy.set_shader_parameter("finish", mats.Rim.albedo_color)
	nodes.Stripes.visible = config.stripe and not (lost.has("Hood") or lost.has("Hatch"))
	for tag: String in TAGS:
		nodes["Spokes_" + tag].visible = int(config.style) == 0
		nodes["Aero_" + tag].visible = int(config.style) == 1
	mats.Stripe.albedo_color = Color("1a2433") if original_color.get_luminance() > 0.47 else Color("f6eed9")

func moisten(wet: float) -> void :
	if absf(wet - dampness) < 0.009: return
	dampness = wet
	glazing.set_shader_parameter("wet", wet)
	tyre.set_shader_parameter("wet", wet)
	alloy.set_shader_parameter("wet", wet)
	rotor.set_shader_parameter("wet", wet)
	if batch: batch.paint.set_shader_parameter("wet", wet)
	for panel: ShaderMaterial in enamels.values(): panel.set_shader_parameter("wet", wet)



func meter_lights(day: float) -> void :
	var level: = snappedf(day, 0.04)
	if is_equal_approx(level, sunlight_meter): return
	sunlight_meter = level
	glazing.set_shader_parameter("daylight", level)
	if optics: optics.power = 1.0 - 0.878 * level
	for light in lamps: light.light_energy = (17.4 if light.light_projector else 15.8) * (1.0 - 0.853 * level)
	light_state = -1

func lights(on: bool, braking: bool, reversing: bool) -> void :
	var flag: = int(on) + int(braking) * 2 + int(reversing) * 4
	if light_state == flag:
		return
	light_state = flag
	headlamps = on
	mats.LED.emission_energy_multiplier = 3.95 if on else 0.44
	mats.Tail.emission_energy_multiplier = 6.33 if braking else (2.281 - 2.013 * sunlight_meter if on else 0.048)
	mats.Reverse.emission_energy_multiplier = 2.92 if reversing else 0.0
	if batch: batch.lamps(mats.LED.emission_energy_multiplier, mats.Tail.emission_energy_multiplier, mats.Reverse.emission_energy_multiplier)
	spill.visible = (on or braking or reversing) and not lost.has("Lights_R")
	spill.light_color = Color("e5f6ff") if reversing else Color("ff2b13")
	spill.light_energy = (1.051 if reversing else (0.614 if braking else 0.154)) * (1.0 - 0.817 * sunlight_meter)
	twin_spill.light_color = spill.light_color
	twin_spill.light_energy = spill.light_energy
	twin_spill.visible = spill.visible
	if optics: optics.set_lamps(on and not lost.has("Lights_F"), (on or braking) and not lost.has("Lights_R"), braking)
	for light in lamps:
		light.visible = on and not lost.has("Lights_F")

func set_cockpit(enabled: bool) -> void :
	if cockpit == enabled:
		return
	cockpit = enabled
	if racer: racer.interior(enabled)
	glazing.set_shader_parameter("inside", enabled)
	for item in readouts: item.visible = cockpit and damage < 1.0
	for key: String in cracks: cracks[key].set_shader_parameter("inside", enabled)
	var g: StandardMaterial3D = mats.Glass
	g.albedo_color = Color(0.13, 0.22, 0.28, 0.046) if enabled else Color(0.068, 0.149, 0.227, 0.43)

func animate(steer: float, spin: PackedFloat32Array, bounce: PackedFloat32Array, camber: float, rpm: = 0.0, speed_mps: = 0.0, gear: = 1) -> void :
	for k in 4:
		var hub: = hubs[k]
		hub.position.y = axle[k].y + bounce[k]
		hub.rotation.y = - steer if k < 2 else 0.0
		hub.rotation.z = deg_to_rad(camber * (1.0 if k % 2 == 0 else -1.0))
		wheels[k].rotation.x = - spin[k]
	nodes.Steering.rotation.z = - steer * 3.05
	if racer: racer.pose( - steer * 3.05, damage)
	if damage < 1.0:
		if cockpit: _counters(rpm, speed_mps, gear)
		nodes.Needle_RPM.rotation.z = PI * (1.25 - 1.5 * clampf(rpm / car.redline, 0.0, 1.0))
		nodes.Needle_Speed.rotation.z = PI * (1.25 - 1.5 * clampf(speed_mps * 3.6 / (ceilf(car.vmax / 40.0) * 40.0), 0.0, 1.0))

func _warp(v: Vector3, bend: Dictionary) -> Vector3:
	var p: Vector3 = bend.p
	var depth: float = bend.d
	var fade: = clampf(1.0 - v.distance_to(p) / float(bend.r), 0, 1)
	if fade <= 0:
		return v
	var crease: = sin(v.dot(Vector3(12.41, 7.93, 10.73))) * 0.071 + sin(v.z * 18.6 - v.x * 7.92) * 0.112
	var dir: Vector3 = bend.dir
	var dv: = dir * depth * fade * (1.0 + crease)
	dv.y += (absf(dir.z) * 0.295 + 0.127 + crease * 1.76) * depth * fade
	if v.y > car.size.y * 0.71:
		dv.y -= depth * fade * 0.535
	return v + dv

func _brace(v: Vector3, p: Vector3) -> Vector3:



	var from_eye: = absf(v.z - car.cockpit.z)
	if from_eye > 0.967 or v.y < car.cockpit.y - 0.441: return p
	var cage: = (1.0 - smoothstep(0.336, 0.967, from_eye)) * smoothstep(car.cockpit.y - 0.441, car.cockpit.y - 0.134, v.y)
	var delta: = p - v
	var spring: = 1.0 / sqrt(1.0 + delta.length_squared() * 512.0)
	return v + delta * lerpf(1.0, spring, cage)

func _shrink(p: Vector3) -> Vector3:

	var at: = absf(p.z) / car.size.z * 2.0
	var height: = smoothstep(car.size.y * 0.506, car.size.y, p.y)
	var end: = smoothstep(0.45, 0.97, at)
	p.y += end * (0.099 + 0.046 * sin(9.0 * p.x + 4.01 * p.z)) - height * car.size.y * (0.213 + 0.061 * cos(6.0 * p.z + 2.0 * p.x))
	p.x = p.x * (1.0 - end * 0.178) + height * 0.073 * sin(p.z * 8.42)
	p.z *= 1.0 - 0.133 * end
	return p

func _glass(id: String) -> void :
	var bb: AABB = originals[id].get_aabb()
	var local: Transform3D = origins[id].affine_inverse()
	var highest: = 0.0
	var hit: = Vector3.ZERO
	for b in bends:
		var p: Vector3 = local * b.p
		var edge: = p.clamp(bb.position, bb.end)
		var strength: float = (0.422 + 1.77 * b.d) * (1.0 - smoothstep(0.14, float(b.r) * 1.061, edge.distance_to(p)))
		if strength > highest:
			highest = strength
			hit = edge.lerp(bb.get_center(), 0.312)
	if highest > 0.107:
		var crack: ShaderMaterial = cracks[id]
		crack.set_shader_parameter("spread", clampf(highest, 0.186, 1.0))
		crack.set_shader_parameter("origin", hit)
		nodes[id].set_surface_override_material(0, crack)



var fast_press: = ClassDB.class_exists(&"LinefallPress") and not OS.get_cmdline_user_args().has("--script-folds")




const PLAIN: = Mesh.ARRAY_FORMAT_VERTEX | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_TANGENT | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_INDEX
const FINISHED: = PLAIN | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV2
var fast_upload: = fast_press and ClassDB.class_has_method(&"LinefallPress", &"encode", true) and not OS.get_cmdline_user_args().has("--plain-arrays")

func _templates(id: String, base: Mesh) -> void :
	if not fast_upload or not base is ArrayMesh or Engine.get_version_info().minor != 7: return
	for k in base.get_surface_count():
		var fmt: int = base.surface_get_format(k)
		if (fmt & 4294967295) not in [PLAIN, FINISHED]: return
	var serial: Variant = base.get("_surfaces")
	if serial is Array and serial.size() == base.get_surface_count(): templates[id] = serial

func _assemble(id: String, items: Array) -> ArrayMesh:
	if not templates.has(id): return null
	var parts: Array = templates[id].duplicate()
	for k in parts.size():
		var item: Press.Patch = items[k]
		if item.state == 0: continue
		if not item.encoded: return null
		var copy: Dictionary = parts[k].duplicate()
		copy.vertex_data = item.streams[0]
		copy.aabb = item.streams[2]
		if item.state == 2:
			copy.attribute_data = item.streams[1]
			copy.format = copy.format | Mesh.ARRAY_FORMAT_COLOR
		parts[k] = copy
	var body: = ArrayMesh.new()
	body.set("_surfaces", parts)
	return body if body.get_surface_count() == parts.size() else null

func _instructions(pivot: Vector3, remains: bool) -> PackedFloat32Array:
	var eye: = car.cockpit
	var dims: = car.size
	var args: = PackedFloat32Array([pivot.x, pivot.y, pivot.z, eye.x, eye.y, eye.z, dims.x, dims.y, dims.z, float(remains), 0.0, float(damage < 1.0)])
	for b: Dictionary in bends:
		args.append_array(PackedFloat32Array([b.p.x, b.p.y, b.p.z, b.dir.x, b.dir.y, b.dir.z, b.r, b.d]))
	return args

func _script_stamp(data: Array, xf: Transform3D, remains: bool, painted: bool) -> int:
	var inv: = xf.affine_inverse()
	var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var chips: = PackedColorArray()
	if painted: chips.resize(v.size())
	var state: = 0
	for j in v.size():
		var original: = xf * v[j]
		var p: = original
		for bend in bends: p = _warp(p, bend)
		if remains: p = _shrink(p)
		elif damage < 1.0 and p != original: p = _brace(original, p)
		if p != original:
			v[j] = inv * p
			if not state: state = 1
		if painted:
			var wear: = smoothstep(0.002, 0.156, p.distance_to(original))
			chips[j] = Color(wear, 1, 1, 1)
			if wear > 0.018: state = 2
	if not state: return 0
	if state == 2: data[Mesh.ARRAY_COLOR] = chips
	data[Mesh.ARRAY_VERTEX] = v

	var normals: = PackedVector3Array()
	normals.resize(v.size())
	var ix: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	for j in range(0, v.size() if ix.is_empty() else ix.size(), 3):
		var a: = j if ix.is_empty() else ix[j]
		var b: = j + 1 if ix.is_empty() else ix[j + 1]
		var c: = j + 2 if ix.is_empty() else ix[j + 2]
		var n: = (v[c] - v[a]).cross(v[b] - v[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	var before: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	for j in normals.size():

		var q: = normals[j].length_squared()
		if q <= 1.6e-09:
			normals[j] = before[j]
			continue
		var clean: = normals[j].normalized()
		if q < 1.96e-08:


			clean = before[j].lerp(clean, smoothstep(0.16, 1.96, q * 100000000.0))
			clean = clean.normalized() if clean.length_squared() > 1e-10 else before[j]
		normals[j] = clean
	data[Mesh.ARRAY_NORMAL] = normals
	return state

const Press = preload("res://scripts/vehicle/panel_work.gd")
func _shape(ids: Array[String]) -> void :
	var work: = Press.new()
	for id in ids:
		var remains: = damage >= 1.0 and id in ["Engine", "Body", "Roof", "Interior", "Steering"]
		var xf: Transform3D = origins[id]
		var settings: = _instructions(xf.origin, remains) if fast_press and xf.basis == Basis.IDENTITY else PackedFloat32Array()
		var paints: = PackedByteArray()
		for mat: Material in fresh[id]: paints.append(int(mat == enamels.get(id)))
		work.add(id, stocks[id], settings, paints, templates.get(id, []))
	work.run()
	for id in ids: _deform(id, work.table[id])

func _deform(id: String, items: Array) -> void :
	var node: MeshInstance3D = nodes[id]
	var base: Mesh = originals[id]
	var changed: = false
	var remains: = damage >= 1.0 and id in ["Engine", "Body", "Roof", "Interior", "Steering"]
	for item: Press.Patch in items:
		if item.state < 0: item.state = _script_stamp(item.data, origins[id], remains, item.painted)
		if item.state > 0:
			changed = true
			item.data[Mesh.ARRAY_TANGENT] = null
	if changed:
		var out: = _assemble(id, items)
		if not out:
			out = ArrayMesh.new()
			for k in items.size():
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, items[k].data)
				out.surface_set_material(k, base.surface_get_material(k))
		node.mesh = out
	else:
		node.mesh = base
	for k in items.size():
		if items[k].painted: enamels[id].set_shader_parameter("strained", items[k].state == 2)
		node.set_surface_override_material(k, fresh[id][k])
	if id.begins_with("Glass_"): _glass(id)

func _eject(id: String, vel: Vector3, power: float) -> void :
	if not nodes.has(id) or lost.has(id):
		return
	lost[id] = true
	var node: MeshInstance3D = nodes[id]
	if not node.is_visible_in_tree():
		return
	node.visible = false
	if id in ["Hood", "Hatch"]: nodes.Stripes.visible = false
	if id.begins_with("Glass_"):
		var bounds: = node.get_aabb()
		shattered.emit(node.global_transform * bounds.get_center(), bounds.size, vel, power)
	else:
		WreckParts.fly(self, id, vel, power, loose_paint)

func strike(p: Vector3, power: float, vel: Vector3, total: float) -> void :
	if batch: batch.separate(true)
	damage = total
	var longitudinal: = absf(p.z) / (car.size.z * 0.5)
	var lateral: = absf(p.x) / (car.size.x * 0.5)
	var front: = p.z < 0
	var side: = "L" if p.x < 0 else "R"
	var end: = "F" if front else "R"
	var hard: = power > 13.25
	var dz: = - signf(p.z)
	var dx: = clampf( - p.x * 2.54, -1.0, 1.0)
	var amount: = clampf((power - 2.45) * 0.028, 0.064, 0.88)
	var dir: = Vector3(dx * (0.32 if longitudinal > 0.73 else 0.91), - 0.04, dz * (0.954 if longitudinal > 0.66 else 0.295)).normalized()
	if p.y > car.size.y * 0.78:
		dir = Vector3(0, -1, 0)
	var point: = p.clamp(Vector3( - car.size.x * 0.48, 0.25, - car.size.z * 0.496), Vector3(car.size.x * 0.48, car.size.y, car.size.z * 0.496))
	var b: = {"p": point, "d": amount, "dir": dir, "r": 1.13 + amount * 1.22}
	bends.append(b)
	if bends.size() > 12:
		bends.remove_at(0)
	var queue: Array[String] = []
	if damage >= 1.0: queue.assign(["Interior", "Steering"])
	for id: String in PANELS:
		if not nodes.has(id) or lost.has(id):
			continue
		var bb: AABB = origins[id] * originals[id].get_aabb()
		if (damage >= 1.0 and id in ["Body", "Engine", "Roof"]) or bb.grow(b.r).has_point(point):
			queue.append(id)
	for id: String in ["Glass_F", "Glass_Back", "Glass_L", "Glass_R", "Lights_F", "Lights_R", "Lights_Reverse", "Mirror_L", "Mirror_R", "Stripes"]:
		if nodes.has(id) and not lost.has(id):
			queue.append(id)
	_shape(queue)
	var major: = "Bumper_" + end if longitudinal > 0.59 else "Door_" + side
	strains[major] = float(strains.get(major, 0)) + power
	var strain: float = strains[major]
	if longitudinal > 0.59:
		if strain > 10.75:
			_eject(major, vel, power)
			_eject("Lights_" + end, vel, power)
			if not front:
				_eject("Lights_Reverse", vel, power)
				_eject("Spoiler", vel, power)
		if strain > 16.25:
			_eject("Hood" if front else "Hatch", vel, power)
			_eject("Scoop" if front else "Vents", vel, power)
		if strain > 19.0 or (hard and lateral > 0.61):
			_eject("Panel_" + end + side, vel, power)
			if lateral < 0.343 and strain > 21.8: _eject("Panel_" + end + ("R" if side == "L" else "L"), vel, power)
		if strain > 21.0:
			_eject("Glass_F" if front else "Glass_Back", vel, power)
	if longitudinal > 0.64 and lateral < 0.34 and power > 25.0:
		for k: String in ["Mirror_L", "Mirror_R", "Glass_L", "Glass_R"]: _eject(k, vel, power)
	if lateral > 0.61:
		if power > 6.3:
			_eject("Mirror_" + side, vel, power)
		if power > 9.3:
			_eject("Glass_" + side, vel, power)
		if longitudinal < 0.63 and strain > 13:
			_eject("Door_" + side, vel, power)
			_eject("Sill_" + side, vel, power)
	if damage >= 1.0:
		for id: String in ["Bumper_R", "Bumper_F", "Hood", "Hatch", "Lights_R", "Lights_F", "Lights_Reverse", "Door_R", "Door_L", "Mirror_L", "Mirror_R", "Spoiler", "Panel_FL", "Panel_RR", "Panel_FR", "Panel_RL", "Rack", "Glass_L", "Glass_R", "Glass_Back", "Glass_F", "Scoop", "Vents", "Step", "Spare", "Sill_L", "Sill_R", "Trim"]:
			_eject(id, vel, power)
		for k in 4:
			_eject("Wheel_" + TAGS[k], vel, power)
			hubs[k].visible = false
		nodes.Needle_RPM.visible = false
		nodes.Needle_Speed.visible = false
		mats.Graphite.albedo_color = Color("1f2023")
	loose_paint.clear()
	customize(variant)
	light_state = -1

func restore() -> void :
	if racer: racer.pose(0.0, 0.0)
	for panel: ShaderMaterial in enamels.values(): panel.set_shader_parameter("strained", false)
	if batch: batch.separate(false)
	for n: String in nodes:
		nodes[n].mesh = originals[n]
		nodes[n].visible = true
		for k in fresh[n].size(): nodes[n].set_surface_override_material(k, fresh[n][k])
	for hub in hubs:
		hub.visible = true
	WreckParts.dissolve(debris)
	lost.clear()
	bends.clear()
	strains.clear()
	damage = 0
	light_state = -1
	mats.Graphite.albedo_color = Color("17212c")
	customize(variant)


func snapshot() -> Dictionary:
	if damage <= 1e-05: return {}
	var folds: Array = []
	for b: Dictionary in bends:
		folds.append([b.p.x, b.p.y, b.p.z, b.dir.x, b.dir.y, b.dir.z, b.r, b.d])
	return {"value": damage, "folds": folds, "lost": lost.keys(), "strains": strains.duplicate()}

func restore_state(data: Dictionary) -> void :
	restore()
	if data.is_empty(): return
	if not (data.get("value") is float or data.get("value") is int): return
	damage = clampf(float(data.value), 0.0, 1.0)
	if batch: batch.separate(damage > 0)
	if data.get("folds") is Array:
		for a: Variant in data.folds:
			if bends.size() >= 12: break
			if not a is Array or a.size() != 8: continue
			var valid: = true
			for x: Variant in a:
				if not (x is float or x is int) or absf(float(x)) > 4.0:
					valid = false
					break
			if valid:
				bends.append({"p": Vector3(a[0], a[1], a[2]), "dir": Vector3(a[3], a[4], a[5]).limit_length(), "r": clampf(a[6], 0.01, 2.45), "d": clampf(a[7], 0, 0.88)})
	if data.get("strains") is Dictionary:
		for k: String in ["Bumper_R", "Bumper_F", "Door_L", "Door_R"]:
			var n: Variant = data.strains.get(k)
			if n is float or n is int: strains[k] = clampf(n, 0.0, 150.0)
	if data.get("lost") is Array:
		for id: Variant in data.lost:
			if id is String and nodes.has(id) and id not in ["Body", "Roof", "Interior", "Steering", "Needle_RPM", "Needle_Speed"]:
				lost[id] = true
				nodes[id].visible = false
	var queue: Array[String] = []
	for id: String in nodes:
		if lost.has(id): continue
		if (damage >= 1.0 and id in ["Interior", "Steering"]) or id in PANELS or id.begins_with("Glass_") or id.begins_with("Lights_") or id in ["Mirror_L", "Mirror_R", "Stripes"]:
			queue.append(id)
	_shape(queue)
	customize(variant)
	if damage >= 1:
		for hub in hubs: hub.visible = false
		nodes.Needle_RPM.visible = false
		nodes.Needle_Speed.visible = false
		mats.Graphite.albedo_color = Color("1f2023")

	light_state = -1
