extends RefCounted



var walks: Array = []
var clusters: Array[MultiMesh] = []
var characters: ShaderMaterial
var streets: RoadAtlas
var waiting: Array[Vector3] = []
var current_count: = 0
var shadows: MultiMesh
var shoe_count: = 0
var chairs: Array = []
var stallholders: Array = []
var detail_sq: = 34.0 * 34.0
var positions: = PackedVector3Array()
var corners: = PackedVector3Array()
var counts: = PackedInt32Array()

func populate(parent: Node3D, atlas: RoadAtlas, records: Array, guests: Array = [], vendors: Array = []) -> void :
	streets = atlas
	walks = records
	chairs = guests
	stallholders = vendors
	var meshes: = preload("res://scripts/world/mesh_library.gd").read("residents")
	characters = preload("res://scripts/world/finishes.gd").create(preload("res://shaders/walk.gdshader"))
	var capacities: = PackedInt32Array()
	capacities.resize(16)
	for pair: Array in chairs: capacities[int(pair[4]) + 8] += 1
	for clerk: Array in stallholders: capacities[int(clerk[4])] += 1
	for b: Array in walks:
		var road: = atlas.drives[int(b[0])]
		waiting.append(road.at(0.5 * (b[2] + b[3]), int(b[1]), b[4]).origin)
		capacities[int(b[5])] += 1
	if OS.get_cmdline_user_args().has("--all-portraits"): detail_sq = 320.0 * 320.0
	counts.resize(32)
	positions.resize(32)
	corners.resize(32)
	for id in 32:
		var group: = MultiMeshInstance3D.new()
		group.name = ("Walkers" if (id % 16) < 8 else "Terrace") + str(id)
		group.layers = 9
		var m: = MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.use_colors = RenderingServer.get_current_rendering_method() == &"gl_compatibility"
		m.mesh = meshes[str(id)]
		m.instance_count = maxi(1, capacities[id % 16])
		if m.use_colors:
			for slot in m.instance_count: m.set_instance_color(slot, Color.WHITE)
		m.visible_instance_count = 0
		group.multimesh = m
		group.material_override = characters
		parent.add_child(group)
		clusters.append(m)


	var contact: = MultiMeshInstance3D.new()
	contact.name = "Steps"
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var plane: = PlaneMesh.new()
	plane.size = Vector2(1.151, 1.724)
	var shade: = ShaderMaterial.new()
	shade.shader = preload("res://shaders/foot_shadow.gdshader")
	shade.render_priority = -111
	plane.material = shade
	shadows = MultiMesh.new()
	shadows.transform_format = MultiMesh.TRANSFORM_3D
	shadows.use_custom_data = true
	shadows.mesh = plane
	shadows.instance_count = maxi(1, walks.size())
	shadows.visible_instance_count = 0
	contact.multimesh = shadows
	parent.add_child(contact)



static func progress(t: float, duration: float) -> float:
	var rise: = minf(0.268, duration * 0.155)
	if t >= duration: return 1.0
	var near_end: = minf(t, duration - t)
	var a: = minf(1.0, near_end / rise)
	var distance: = near_end - 0.5 * rise if near_end > rise else rise * a * a * a * (1.0 - 0.5 * a)
	var f: = distance / (duration - rise)
	return f if t <= duration * 0.5 else 1.0 - f




func put(id: int, xf: Transform3D, ds: float, action: Color) -> void :
	var k: = id if ds < detail_sq else id + 16
	var slot: = counts[k]
	if slot == 0:
		positions[k] = xf.origin
		corners[k] = xf.origin
	else:
		positions[k] = positions[k].min(xf.origin)
		corners[k] = corners[k].max(xf.origin)
	clusters[k].set_instance_transform(slot, xf)
	clusters[k].set_instance_custom_data(slot, action)
	counts[k] += 1

func animate(viewer: Vector3, time: float, night: float, rain: float) -> void :
	if not characters: return
	characters.set_shader_parameter("wet", rain)
	counts.fill(0)
	shoe_count = 0
	for i in walks.size():
		if waiting[i].distance_squared_to(viewer) > 114.0 * 114.0: continue
		if night > 0.62 and i % 3 != 0 or rain > 0.642 and i % 4 != 0: continue
		var b: Array = walks[i]
		var side: = int(b[1])
		var start: = float(b[2])
		var length: = float(b[3]) - start
		var x: = float(b[4])
		var id: = int(b[5])
		var height: = float(b[6])
		var velocity: = float(b[8])
		var path_time: = length / velocity
		var turn: = 0.912
		var half: = path_time + turn
		var moment: = time + 2.0 * half * float(b[7])
		var phase: = fposmod(moment, 2.0 * half)
		var heading: = 1 if phase < half else -1
		var passed: = fmod(phase, half)
		var f: = progress(passed, path_time)
		var s: = start + length * (f if heading == 1 else 1.0 - f)
		var weight: = (1.0 - smoothstep(path_time - 0.24, path_time, passed)) * smoothstep(0.0, 0.26, passed)
		var road: = streets.drives[int(b[0])]
		var xf: = road.at(s, 1, x * side)
		var toward: = - xf.basis.z
		toward.y = 0.0
		toward = toward.normalized()
		var grade: = 0.0
		if b.size() > 9:


			var level: Array = b[9]
			var u: = (s - start) / length * float(level.size() - 1)
			var sample: = clampi(floori(u), 0, level.size() - 2)
			xf.origin.y = 0.001 * lerpf(level[sample], level[sample + 1], u - float(sample))
			var lo: = maxi(0, sample - 1)
			var hi: = mini(level.size() - 1, sample + 2)
			grade = 0.001 * float(level[hi] - level[lo]) * float(level.size() - 1) / (float(hi - lo) * length)
		else:
			var w: = road.widths[road.sample_index(s)]
			xf.origin.y += (w - x) * xf.basis.x.y * side + 0.14 + 0.009 * (x - w)
		var ds: = xf.origin.distance_squared_to(viewer)
		if ds < 2.57 * 2.57: continue
		var a: = PI * smoothstep(path_time + 0.03, path_time + turn - 0.03, passed)
		var normal: = (Vector3.UP - toward * grade - toward.cross(Vector3.UP) * 0.009 * side).normalized()
		xf.basis = Basis.looking_at(toward.slide(normal).normalized() * heading, normal).rotated(normal, a)
		xf.basis = xf.basis.scaled(Vector3.ONE * height)
		var steps: = fposmod((floorf(moment / half) * length + f * length) / (height * 1.216), 1.0)
		var turn_head: = 0.16 * sin(moment * 1.826 + float(id)) - 0.367 * sin(a)
		var action: = Color(steps, weight, turn_head, float(i % 6) * 0.192)
		put(id, xf, ds, action)
		if ds < 49.0 * 49.0:
			shadows.set_instance_transform(shoe_count, xf)
			shadows.set_instance_custom_data(shoe_count, action)
			shoe_count += 1
	if shadows.visible_instance_count != shoe_count: shadows.visible_instance_count = shoe_count


	if rain < 0.508:
		for i in chairs.size():
			var b: Array = chairs[i]
			var origin: = Vector3(b[0], b[1], b[2])
			var ds: = viewer.distance_squared_to(origin)
			if ds > 82.0 * 82.0 or ds < 1.53 * 1.53: continue
			if night > 0.762 and floori(i * 0.5) % 3 != 1: continue
			var id: = int(b[4]) + 8
			var height: = float(b[5])
			var xf: = Transform3D(Basis(Vector3.UP, b[3]).scaled(Vector3(height, 0.992 + height * 0.008, height)), origin)
			xf.origin.y += 0.004 * (1.0 - height)
			var moment: = time + float(b[6])
			var phase: = fposmod(moment * 0.216, 1.0)
			var glance: = 0.198 * sin(moment * 1.131) + 0.095 * cos(moment * 3.06) + 0.056

			var left: = float(b[7]) if b.size() > 8 else 0.0
			var right: = float(b[8]) if b.size() > 8 else 0.0
			put(id, xf, ds, Color(phase, left, right, 2.5 + glance))


	if night < 0.69 and rain < 0.908:
		for b: Array in stallholders:
			var origin: = Vector3(b[0], b[1], b[2])
			var ds: = viewer.distance_squared_to(origin)
			if ds > 91.0 * 91.0 or ds < 1.53 * 1.53: continue
			var id: = int(b[4])
			var height: = float(b[5])
			var xf: = Transform3D(Basis(Vector3.UP, b[3]).scaled(Vector3.ONE * height), origin)
			var moment: = time + float(b[6])
			var phase: = fposmod(moment * 0.126, 1.0)
			var glance: = 0.307 * sin(moment * 1.11) + 0.089 * cos(moment * 2.39)
			put(id, xf, ds, Color(phase, 0.0, glance, 4.0 + float(id % 5) * 0.216))
	current_count = 0
	for k in clusters.size():
		var n: = counts[k]
		current_count += n
		if n > 0:
			var start: = (positions[k] - Vector3(1.0, 0.26, 1.0)).floor()
			var end: = (corners[k] + Vector3(1.0, 2.176, 1.0)).ceil()
			var box: = AABB(start, end - start)
			if not clusters[k].custom_aabb.is_equal_approx(box):
				clusters[k].custom_aabb = box
		if clusters[k].visible_instance_count != n:
			clusters[k].visible_instance_count = n
