extends Node3D


static var library: Dictionary = {}
static var fabric: ShaderMaterial
static var measurements: Dictionary = {}
var seat: MeshInstance3D
var helmet: MeshInstance3D
var hands: Array[MeshInstance3D] = []
var upper: Array[MeshInstance3D] = []
var forearms: Array[MeshInstance3D] = []
var shoulder: = Vector3.ZERO
var centre: = Vector3.ZERO
var left: = 0.175
var rim: = 0.151
var flat_bottom: = false
var last_steer: = -5.0
var fitting: = 0.0
var eye: = Vector3.ZERO

func piece(key: String) -> MeshInstance3D:
	var part: = MeshInstance3D.new()
	part.name = key
	part.mesh = library[key]
	part.layers = 2
	add_child(part)
	return part

func fit(car: CarSpec) -> void :
	name = "Racer"
	if library.is_empty():
		measurements = JSON.parse_string(FileAccess.get_file_as_string("res://art/geometry/driver.json"))
		library = preload("res://scripts/world/mesh_library.gd").read("driver")
		fabric = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/motorsuit.gdshader"))
		for mesh: ArrayMesh in library.values(): mesh.surface_set_material(0, fabric)
	seat = piece("Seat")
	helmet = piece("CrashHelmet")
	var rig: Dictionary = measurements[car.model if measurements.has(car.model) else "Strale"]
	flat_bottom = rig.flat
	rim = rig.rim
	fitting = rig.tilt
	centre = Vector3(rig.wheel[0], rig.wheel[1], rig.wheel[2])
	shoulder = Vector3(rig.shoulder[0], rig.shoulder[1], rig.shoulder[2])
	left = 0.175 * rig.sx
	seat.transform = Transform3D(Basis.from_scale(Vector3(rig.sx, rig.sy, 1.0)), shoulder)
	eye = shoulder + Vector3(0.0, 0.229 * rig.sy, - 0.043)
	helmet.position = eye
	if car.model == "Mirra": helmet.scale = Vector3.ONE * 0.96
	for i: int in 2:
		upper.append(piece("Upper"))
		forearms.append(piece("Forearm"))
		hands.append(piece("GauntletL" if i == 0 else "GauntletR"))
	pose(0.0, 0.0)

func interior(enabled: bool) -> void :
	helmet.visible = not enabled
	seat.visible = not enabled
	for sleeve: MeshInstance3D in upper: sleeve.visible = not enabled

func segment(mesh: MeshInstance3D, start: Vector3, finish: Vector3) -> void :
	var line: = finish - start
	var forward: = line.normalized()
	var across: = Vector3.RIGHT.slide(forward).normalized()
	var upright: = forward.cross(across)
	mesh.transform = Transform3D(Basis(across, upright, line), start)

func pose(turn: float, damage: float) -> void :
	visible = damage < 0.998
	if not visible or absf(last_steer - turn) < 0.00014: return
	last_steer = turn
	var glance: = clampf(turn * 0.196, - 0.275, 0.275)
	helmet.rotation = Vector3(fitting, glance, glance * 0.32)
	helmet.position = eye + Vector3.LEFT * glance * 0.056
	for i: int in 2:
		var hand: = hands[i]
		var side: = float(i * 2 - 1)


		var lower: = smoothstep(0.683, 1.893, - turn * side)
		var upper_limit: = smoothstep(1.218, 2.079, turn * side)
		var grip: = turn + side * (0.452 + 1.457 * lower - 0.583 * upper_limit)
		var roll: = Basis(Vector3.BACK, grip)
		var anchor: = centre + roll * Vector3(rim * side, 0.0, 0.002)
		if flat_bottom: anchor.y += 0.079 * clampf( - sin(grip) * side - 0.811, 0.0, 1.0)
		hand.transform = Transform3D(roll, anchor)
		var wrist: = hand.transform * Vector3(0.026 * side, - 0.037, 0.091)
		var pivot: = shoulder + Vector3(side * left, - 0.008, - 0.013)

		var reach: = wrist - pivot
		var d: = maxf(0.01, reach.length())
		var axis: = reach / d
		var pole: = Vector3(side * 0.333, - 0.957, 0.287).slide(axis).normalized()
		var humerus: = 0.296
		var ulna: = 0.266
		var a: = minf(d * 0.83, (humerus * humerus - ulna * ulna + d * d) / (2.0 * d))
		var height: = sqrt(maxf(0.00186, humerus * humerus - a * a))
		var elbow: = pivot + axis * a + pole * height
		segment(upper[i], pivot, elbow)
		segment(forearms[i], elbow, wrist)
