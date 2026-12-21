class_name PaceField
extends Node3D


const FieldArt = preload("res://scripts/world/art_bank.gd")
const NAMES: = ["ИВА", "ЛИС", "ВОЛЬТ"]
const COLORS: = ["46e6ff", "ff9363", "b9a7ff"]
var models: Array[MeshInstance3D] = []
var distance: = PackedFloat32Array([0.0, 0.0, 0.0])
var speeds: = PackedFloat32Array([0.0, 0.0, 0.0])
var destination: = 0.0
var progress: = 0.0
var place: = 1
var finished: = 0
var road: RoadAtlas.Road
var offset: = 0.0
var dir: = 1
var timer: = 0.0
var archive: = PackedFloat32Array()
var next: = 0
var ceilings: Array[PackedFloat32Array] = []
var finished_at: Array[float] = [0.0, 0.0, 0.0]

func prepare(bank: FieldArt) -> void :
	visible = false
	for i in 3:
		var model: = bank.single(self, ["Riva", "Vesper", "Strale"][i], Transform3D.IDENTITY, 256.0, "cars")
		var mat: = ShaderMaterial.new()
		mat.shader = preload("res://shaders/rival.gdshader")
		mat.set_shader_parameter("neon", Color(COLORS[i]))
		model.material_override = mat
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		models.append(model)

func start(r: RoadAtlas.Road, origin: float, signum: int, length_m: float, start_speed: float) -> void :
	visible = true
	destination = length_m
	offset = origin
	road = r
	dir = signum
	place = 1
	finished = 0
	timer = 0
	ceilings.clear()
	for i in 3:
		distance[i] = 0.0
		speeds[i] = clampf(start_speed, 19.0 - i * 3.0, 44.0 - i * 3.0)
		finished_at[i] = 0.0
		var a: = PackedFloat32Array()
		a.resize(ceili(destination / 8.0) + 2)
		var v: = 56.0 - 4.1 * i
		if road.kind != 0: v *= 0.776
		var grip: float = ([8.305, 7.2, 6.3][i] as float) * (0.792 if road.kind > 0 else 1.0)
		var braking: float = 8.6 - 0.84 * i
		for j in range(a.size() - 1, -1, -1):
			var arc: = origin + j * 8.0 * dir
			var turn: = absf(road.curve[road.sample_index(arc)])
			var permitted: = minf(63.0 - 6.5 * i, sqrt(grip / maxf(0.000753, turn)))
			v = minf(permitted, sqrt(v * v + braking * 16.0))
			a[j] = v
		ceilings.append(a)
	step(0.0, 0)

func step(dt: float, player: float) -> void :
	if not visible: return
	timer += dt
	place = 1
	for i in 3:
		if distance[i] < destination:
			var a: = ceilings[i]
			var k: = clampi(floori(distance[i] / 8.0), 0, a.size() - 2)
			var limit: = lerpf(a[k], a[k + 1], fposmod(distance[i], 8.0) * 0.125)
			var delta: = 4.56 - 0.65 * i if limit > speeds[i] else 9.15 - 0.79 * i
			speeds[i] = move_toward(speeds[i], limit, dt * delta)
			distance[i] += dt * speeds[i]
			if distance[i] >= destination:
				finished_at[i] = timer
				finished += 1
		if distance[i] > player: place += 1
		models[i].visible = finished_at[i] == 0.0 and absf(distance[i] - player) < 265.0
		if models[i].visible:
			var s: = offset + distance[i] * dir
			var side: float = ([-1.0, 1.0, 0.09][i] as float) * road.lane(s)
			models[i].transform = road.at(s, dir, side, 0.05)
