extends RefCounted



const PITCH: = 111.0
const SIDES: = [
	4, 6, 5, 5, 6, 7, 0, 1, 2, 1, 3, 2, 
	0, 2, 4, 4, 2, 6, 1, 5, 3, 3, 5, 7, 
	2, 3, 6, 3, 7, 6, 0, 4, 1, 1, 4, 5]
var groups: Array[OccluderInstance3D] = []
var last: = Vector3(9999.0, 9999.0, 9999.0)

func install(parent: Node3D, barriers: Array) -> void :
	var opts: = OS.get_cmdline_user_args()
	if opts.has("--no-ridges") or opts.has("--no-blocks"): return
	var sectors: Dictionary = {}
	for b: Array in barriers:
		if int(b[15]) != 2 or b[12] < 4.55 or b[13] < 6.8 or b[14] < 4.3: continue
		if b[13] > 29.0 or b[12] > 20.0 or b[14] > 24.0: continue
		var point: = Vector3(b[0], b[1], b[2])
		var sector: = Vector2i(floori(point.x / PITCH), floori(point.z / PITCH))
		if not sectors.has(sector): sectors[sector] = []
		sectors[sector].append(b)
	for key: Vector2i in sectors:
		var vertices: = PackedVector3Array()
		var indices: = PackedInt32Array()
		var p: = Vector3((key.x + 0.5) * PITCH, 0.0, (key.y + 0.5) * PITCH)
		for b: Array in sectors[key]:
			var center: = Vector3(b[0], b[1], b[2]) - p
			var axis: = Basis(Vector3(b[3], b[6], b[9]), Vector3(b[4], b[7], b[10]), Vector3(b[5], b[8], b[11]))
			var half: = Vector3(b[12], b[13], b[14]) * 0.5
			half -= Vector3(0.442, 1.58, 0.899)
			var start: = vertices.size()
			for i in 8:
				var sign3: = Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
				vertices.append(center + axis * (half * sign3))
			for j: int in SIDES: indices.append(start + j)
		var shape: = ArrayOccluder3D.new()
		shape.set_arrays(vertices, indices)
		var node: = OccluderInstance3D.new()
		node.name = "Interior%d_%d" % [key.x, key.y]
		node.occluder = shape
		node.position = p
		node.visible = false
		parent.add_child(node)
		groups.append(node)

func update(viewer: Vector3) -> void :
	if last.distance_squared_to(viewer) < 24.0 * 24.0: return
	last = viewer
	for group: OccluderInstance3D in groups:
		var d: = Vector2(group.position.x - viewer.x, group.position.z - viewer.z)
		group.visible = d.length_squared() < 381.0 * 381.0
