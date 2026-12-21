class_name Roadworks
extends Node3D

var atlas: RoadAtlas
var material: ShaderMaterial
var active_lamps: Array[Vector3] = []
var bridge_ends: Array[Transform3D] = []
var portals: Array[Transform3D] = []
var portal_widths: = PackedFloat32Array()
var lining: Array[Transform3D] = []
var conduits: Array[Transform3D] = []
var ventilation: Array[Transform3D] = []
var guard_transforms: Array[Transform3D] = []
var guard_samples: Array[Vector3i] = []
var structure_materials: Array[Material] = []
var dry_run: = false
var driveways: Array = []
var ramp_positions: Array[Transform3D] = []
var decks: Dictionary = {}
var protected_faces: = PackedVector3Array()
var structure_geo: Array = []
var inner_uv: Array[PackedVector2Array] = []
var inner_aux: Array[PackedVector2Array] = []
var arch_section: = false
var path_start: = Vector3.ZERO
var path_end: = Vector3.ZERO
var start_distance: = 0.0
var chunk_count: = 0




static func joint_code(q: Quaternion) -> Vector2:
	var high: = clampi(roundi(q.y * 1000.0), -31, 31) + 32
	var x: = clampi(roundi(q.x * 20000.0), -127, 127) + 128
	var z: = clampi(roundi(q.z * 20000.0), -127, 127) + 128
	return Vector2((high & 7) * 256 + x, (high >> 3) * 256 + z)

func guard_cuts() -> Dictionary:
	var ordinals: Dictionary = {}
	var cuts: Dictionary = {}
	for i in guard_transforms.size():
		var frame: = guard_transforms[i]
		var key: = guard_samples[i]
		var prev: = key - Vector3i(0, 1, 0)
		var pair: = Color(0, 0, 0, 0)
		if ordinals.has(prev):
			var other: Transform3D = ordinals[prev]
			var basis_a: = other.basis.orthonormalized().get_rotation_quaternion()
			var basis_b: = frame.basis.orthonormalized().get_rotation_quaternion()
			var turn: = Quaternion.IDENTITY.slerp(basis_a.inverse() * basis_b, 0.5)
			var a: = joint_code(turn)
			var b: = joint_code(turn.inverse())
			var old: Color = cuts[other.origin]
			if key.z > 0:
				old.b = a.x
				old.a = a.y
				pair.r = b.x
				pair.g = b.y
			else:
				old.r = a.x
				old.g = a.y
				pair.b = b.x
				pair.a = b.y
			cuts[other.origin] = old
		cuts[frame.origin] = pair
		ordinals[key] = frame
	return cuts

func setup(data: RoadAtlas, physics_only: = false) -> void :
	atlas = data
	dry_run = physics_only
	if not dry_run:
		material = Landscape.shader_mat(preload("res://shaders/road.gdshader"))
		for i in 4:
			var surface: = Landscape.shader_mat(preload("res://shaders/civil_works.gdshader"))
			surface.set_shader_parameter("section", i)
			structure_materials.append(surface)
		structure_materials.append(Landscape.shader_mat(preload("res://shaders/fields.gdshader")))
	for i in 4:
		decks[i] = PackedVector3Array()
	for n in atlas.drives.size():
		var r: = atlas.drives[n]
		for start in range(0, r.num - 1, 64):
			draw_piece(n, start, mini(r.num - 1, start + 64))
	for i: int in decks:
		build_collider(decks[i], 1, i)
	decks.clear()
	build_collider(protected_faces, 2, -1)
	protected_faces.clear()
	print("Roadworks / ", chunk_count, " batches / ", portals.size(), " portals / ", guard_transforms.size(), " guard segments")

func build_collider(faces: PackedVector3Array, layer: int, surf: int) -> void :
	if faces.is_empty():
		return
	var shape: = ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var body: = StaticBody3D.new()
	body.name = "Layer%d_surface%d" % [layer, surf]
	body.collision_layer = layer
	body.collision_mask = 0
	body.set_meta(&"surface", surf)
	var c: = CollisionShape3D.new()
	c.shape = shape
	body.add_child(c)
	add_child(body)

static func add_quad(faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void :
	faces.append(a)
	faces.append(b)
	faces.append(d)
	faces.append(d)
	faces.append(b)
	faces.append(c)

func structure_quad(idx: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, collision: = false) -> void :
	if not dry_run:
		add_quad(structure_geo[idx], a, b, c, d)
		if idx != 4:
			var chord: = path_end - path_start
			var width_sq: = maxf(0.001, chord.x * chord.x + chord.z * chord.z)
			for point: Vector3 in [a, b, d, d, b, c]:
				if arch_section:
					var v: = point - path_start
					var t: float = (v.x * chord.x + v.z * chord.z) / width_sq
					var h: = v.y - chord.y * t
					var radius: = Vector2(v.x - chord.x * t, v.z - chord.z * t).length()
					var height: = h if h <= 2.43 else 2.43 + atan2(h - 2.43, radius) * 4.576
					inner_uv[idx].append(Vector2(start_distance + t * chord.length(), height))
					inner_aux[idx].append(Vector2(1.0, h))
				else:
					inner_uv[idx].append(Vector2.ZERO)
					inner_aux[idx].append(Vector2.ZERO)
	if collision:
		add_quad(protected_faces, a, b, c, d)

func add_structure() -> void :
	if dry_run:
		return
	var m: = ArrayMesh.new()
	for index in 5:
		var v: PackedVector3Array = structure_geo[index]
		if v.is_empty():
			continue
		var normals: = PackedVector3Array()
		normals.resize(v.size())
		for k in range(0, v.size(), 3):
			var normal: = (v[k + 2] - v[k]).cross(v[k + 1] - v[k]).normalized()
			normals[k] = normal
			normals[k + 1] = normal
			normals[k + 2] = normal
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = normals
		if index < 4:
			arrays[Mesh.ARRAY_TEX_UV] = inner_uv[index]
			arrays[Mesh.ARRAY_TEX_UV2] = inner_aux[index]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(m.get_surface_count() - 1, structure_materials[index])
	if m.get_surface_count() > 0:
		var item: = MeshInstance3D.new()
		item.mesh = m
		item.layers = 5
		add_child(item)

static func salt_road(n: int, d: float) -> bool:
	return n == 0 and ((d > 17454.0 and d < 17905.0) or (d > 15468.0 and d < 15765.0) or (d > 16695.0 and d < 17059.0))

func draw_piece(n: int, start: int, end: int) -> void :
	var r: = atlas.drives[n]
	var pos: = PackedVector3Array()
	var norm: = PackedVector3Array()
	var tangent: = PackedFloat32Array()
	var uv: = PackedVector2Array()
	var attrs: = PackedVector2Array()
	var color: = PackedColorArray()
	var indices: = PackedInt32Array()
	var across: Array = [-1.17, -1.1, -1.04, -1.0, - 0.866, 0.866, 1.0, 1.04, 1.1, 1.17]
	var span: = across.size()
	structure_geo = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	inner_uv.clear()
	inner_aux.clear()
	for k in 4:
		inner_uv.append(PackedVector2Array())
		inner_aux.append(PackedVector2Array())
	for i in range(start, end + 1):
		var p: = r.points[i]
		var right: = r.side[i]
		var fwd: = (r.points[mini(i + 1, r.num - 1)] - r.points[maxi(0, i - 1)]).normalized()
		var up: = right.cross(fwd).normalized()
		var half: = r.widths[i]
		var kind: = 1 if r.structure[i] != 0 else r.kind
		var lift: = (0.0028 * (atlas.roads.size() - n)) * maxf(0.0, 1.0 - r.crossing[i] * 0.0125)
		if not dry_run:


			var terrain_edge: = r.structure[i] == 0 and r.structure[maxi(0, i - 1)] == 0 and r.structure[mini(i + 1, r.num - 1)] == 0



			var curb: = n == 0 and r.distances[i] >= 15124.0 and r.distances[i] <= 15428.0
			for edge: float in across:
				var x: = edge * half
				var y: = lift
				var normal: = up
				if curb and absf(edge) > 0.99 and absf(edge) < 1.07:
					var extension: = maxf(0.0, 6.214 - half) if absf(edge) > 1.0 else 0.0
					x = signf(edge) * (half + extension)
					y = maxf(lift, 0.009 + extension * (0.009 - right.y * signf(edge)))
				elif absf(edge) > 1.01:
					if terrain_edge:
						var s: = signf(edge)
						var t: = 0.38 if absf(edge) < 1.07 else 1.0
						var span_m: = 1.079 + 0.237 * sin(p.x * 0.543 + p.z * 0.728) + 0.164 * s * cos(p.z * 1.021 - p.x * 0.313)
						var extra: = span_m * t
						x = s * (half + extra)
						var sample_at: = p + right * x
						var delta: = atlas.height(sample_at.x, sample_at.z) - sample_at.y
						y = lerpf(lift, clampf(delta - 0.061, - 0.591, 0.013), t)
						normal = (up - right * s * clampf((y - lift) / extra, - 0.473, 0.115)).normalized()
						if absf(edge) > 1.15:
							y = minf(-1.57, delta - 0.391)
							x += s * 0.019
					else:
						var f: = (absf(edge) - 1.0) / 0.17
						x = signf(edge) * half * (1.0 + 0.062 * f)
						y -= 1.57 * f
				pos.append(p + right * x + Vector3.UP * y)
				norm.append(normal)
				tangent.append_array(PackedFloat32Array([right.x, right.y, right.z, 1.0]))
				uv.append(Vector2(x, r.distances[i]))
				attrs.append(Vector2(half, kind))
				color.append(Color(clampf(r.crossing[i] / 19, 0, 1), clampf(absf(r.curve[i]) * 206, 0, 1), float(r.structure[i] == 2), float(n) / 31.0))
			if i < end:
				for j in span - 1:
					var a: = (i - start) * span + j
					indices.append_array(PackedInt32Array([a, a + span, a + 1, a + 1, a + span, a + span + 1]))
		if i >= end:
			continue
		var next: = r.points[i + 1]
		var other: = r.side[i + 1]
		var hw: = r.widths[i + 1]
		add_quad(decks[kind], p - right * half, next - other * hw, next + other * hw, p + right * half)
		arch_section = r.structure[i] == 2
		if arch_section:
			path_start = p
			path_end = next
			start_distance = r.distances[i]
		if r.structure[i] == 1:
			if i == 0 or r.structure[i - 1] != 1:
				bridge_ends.append(r.at(r.distances[i]))
			bridge_geo(r, i, p, right, half, next, other, hw)
		elif r.structure[i] == 2:
			tunnel_geo(r, i, p, right, half, next, other, hw)
		if r.crossing[i] > 22 and r.structure[i] != 2:
			for s: int in [-1, 1]:
				var guard: = r.structure[i] == 1
				if not guard and r.kind == 0:
					var edge_point: = p + right * s * (half + 4.0)
					guard = (p.y - atlas.height(edge_point.x, edge_point.z) > 2.53 or (absf(r.curve[i]) > 0.007 and s * signf(r.curve[i]) < 0)) and r.crossing[i] > 30
				if s == -1 and salt_road(n, r.distances[i]) and r.crossing[i] > 30.0: guard = true
				if r.id in ["belltown", "lane"]: guard = false
				if n == 3 and s == -1 and absi(i - atlas.branches[17][1]) <= 3: guard = false
				if n == 5 and s == -1 and (absi(i - atlas.branches[17][0]) < 3 or absi(i - atlas.branches[18][1]) < 3): guard = false
				if r.id == "promontory": guard = s == 1
				if r.id == "millpass": guard = guard and (r.distances[i] > 69.0 and r.distances[i] < 225.0)
				if n == 0 and s == -1:
					for gate: int in atlas.branches[15]:
						if absi(i - gate) < 3: guard = false
				if n == 3 and s == 1:
					for gate: int in atlas.branches[16]:
						if absi(i - gate) < 3: guard = false
				if guard and r.structure[i] == 0:
					for cut: Array in driveways:
						if n == int(cut[0]) and s == int(cut[2]) and absf(r.distances[i] - float(cut[1])) < float(cut[3]):
							guard = false
							break
				if guard:
					var side: float = half - 0.277
					var a: = p + right * side * s
					var b: = next + other * (hw - 0.277) * s
					var ab: = b - a
					if ab.length() < 0.01: continue

					var frame: = Transform3D(Basis.looking_at(ab.normalized(), Vector3.UP), 0.5 * (a + b))
					frame.basis = frame.basis.scaled_local(Vector3(1, 1, ab.length() / 4.0))
					if s == 1: frame.basis = frame.basis * Basis(Vector3.UP, PI)
					guard_transforms.append(frame)
					guard_samples.append(Vector3i(n, i, s))
					add_quad(protected_faces, a - Vector3.UP * 0.48, a + Vector3.UP * 0.83, b + Vector3.UP * 0.83, b - Vector3.UP * 0.48)
	if not dry_run:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = pos
		arrays[Mesh.ARRAY_NORMAL] = norm
		arrays[Mesh.ARRAY_TANGENT] = tangent
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = attrs
		arrays[Mesh.ARRAY_COLOR] = color
		arrays[Mesh.ARRAY_INDEX] = indices
		var m: = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var segment: = MeshInstance3D.new()
		segment.mesh = m
		segment.material_override = material
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		segment.visibility_range_end = 1730
		add_child(segment)
		add_structure()
	chunk_count += 1

func bridge_geo(r: RoadAtlas.Road, i: int, p: Vector3, right: Vector3, w: float, q: Vector3, other: Vector3, h: float) -> void :
	for s: int in [-1, 1]:
		var a: = p + right * w * s
		var b: = q + other * h * s
		structure_quad(1, a + Vector3.UP * 0.119, b + Vector3.UP * 0.119, b + Vector3.DOWN * 1.639, a + Vector3.DOWN * 1.639)

		var c: = a + right * s * 0.023
		var d: = b + other * s * 0.023
		structure_quad(2, c + Vector3.DOWN * 0.304, d + Vector3.DOWN * 0.304, d + Vector3.DOWN * 0.78, c + Vector3.DOWN * 0.78)
		structure_quad(1, a + Vector3.UP * 0.125 - right * 0.28 * s, b + Vector3.UP * 0.125 - other * 0.28 * s, b + Vector3.UP * 0.125, a + Vector3.UP * 0.125)
	structure_quad(0, p - right * w + Vector3.DOWN * 1.639, p + right * w + Vector3.DOWN * 1.639, q + other * h + Vector3.DOWN * 1.639, q - other * h + Vector3.DOWN * 1.639)
	if i % 10 == 0:
		var dir: = (q - p).normalized()
		for s: int in [-1, 1]:
			var base: = p + right * float(s) * w * 0.583
			var feet: = base + Vector3.DOWN * maxf(4.0, base.y - atlas.height(base.x, base.z) + 3.0)
			var side: = right * 1.17
			var forward: = dir * 0.971
			var corners: Array[Vector3] = [ - side - forward, side - forward, side + forward, - side + forward]
			for j in 4:
				var a: = corners[j]
				var b: = corners[(j + 1) % 4]
				structure_quad(1, base + a + Vector3.DOWN * 0.6, base + b + Vector3.DOWN * 0.6, feet + b, feet + a, true)

func tunnel_geo(r: RoadAtlas.Road, i: int, p: Vector3, right: Vector3, w: float, q: Vector3, other: Vector3, h: float) -> void :
	if i == 0 or r.structure[i - 1] != 2:
		portals.append(r.at(r.distances[i]))
		portal_widths.append(w - 0.16)
		var stop: = i + 1
		while stop < r.num - 1 and r.structure[stop] == 2: stop += 1
		ridge(r, i, stop)
	if r.structure[i + 1] != 2:
		portals.append(r.at(r.distances[i + 1], -1))
		portal_widths.append(h - 0.16)
	var mid: = r.at((r.distances[i] + r.distances[i + 1]) * 0.5)
	var scale_x: = (w - 0.16) / 5.0
	mid.basis = mid.basis.scaled_local(Vector3(scale_x, 1, p.distance_to(q) * 0.25))
	conduits.append(mid)
	if i % 13 == 3 and i >= 2 and i + 2 < r.num and r.structure[i - 2] == 2 and r.structure[i + 2] == 2:
		ventilation.append(mid)
	if i % 2 == 0:
		var frame: = r.at(r.distances[i])
		frame.basis = frame.basis.scaled_local(Vector3((w - 0.16) / 5.0, 1, 1))
		lining.append(frame)
	for s: int in [-1, 1]:
		var a: = p + right * (w - 0.16) * s
		var b: = q + other * (h - 0.16) * s
		structure_quad(1, a - Vector3.UP, a + Vector3.UP * 2.43, b + Vector3.UP * 2.43, b - Vector3.UP, true)
		structure_quad(2, a - right * 0.04 * s + Vector3.UP * 0.24, b - other * 0.04 * s + Vector3.UP * 0.24, b - other * 0.04 * s + Vector3.UP * 0.87, a - right * 0.04 * s + Vector3.UP * 0.87)
		structure_quad(3, a - right * 0.05 * s + Vector3.UP * 0.895, b - other * 0.05 * s + Vector3.UP * 0.895, b - other * 0.05 * s + Vector3.UP * 0.97, a - right * 0.05 * s + Vector3.UP * 0.97)
	for j in 12:
		var a: = PI * j / 12
		var b: = PI * (j + 1) / 12
		var a0: = p + right * (w - 0.16) * cos(a) + Vector3.UP * (2.43 + sin(a) * 4.22)
		var a1: = q + other * (h - 0.16) * cos(a) + Vector3.UP * (2.43 + sin(a) * 4.22)
		var b0: = p + right * (w - 0.16) * cos(b) + Vector3.UP * (2.43 + sin(b) * 4.22)
		var b1: = q + other * (h - 0.16) * cos(b) + Vector3.UP * (2.43 + sin(b) * 4.22)
		structure_quad(2 if i % 4 == 0 else 0, a0, a1, b1, b0, true)
		if (j == 2 or j == 9) and i % 3 == 0:
			structure_quad(3, a0 + Vector3.DOWN * 0.044, a1 + Vector3.DOWN * 0.044, a1.lerp(b1, 0.27) + Vector3.DOWN * 0.044, a0.lerp(b0, 0.27) + Vector3.DOWN * 0.044)
	if i % 6 == 0:
		active_lamps.append(p + Vector3.UP * 4.97)



func ridge(r: RoadAtlas.Road, begin: int, stop: int) -> void :
	var last: = PackedVector3Array()
	for i in range(begin, stop + 1):
		var origin: = r.points[i]
		var along: = minf(r.distances[stop] - r.distances[i], r.distances[i] - r.distances[begin])
		var t: = smoothstep(-8.0, 66.0, along)
		var lateral: = r.side[i].normalized()
		var lt: = origin - lateral * 31.0
		var rt: = origin + lateral * 31.0
		var l: = maxf(atlas.height(lt.x, lt.z) - origin.y, 14.0)
		var u: = maxf(atlas.height(rt.x, rt.z) - origin.y, 14.0)
		var outer: = PackedVector3Array()
		var inner: = PackedVector3Array()
		var ends: = i == begin or i == stop
		for j in range(-4, 17):
			var a: = PI * clampf(float(j), 0.0, 12.0) / 12.0
			var x: = - float(j - 6) * 3.0
			var m: = clampf(1.0 - absf(x) / 30.0, 0.0, 1.0)
			var along_rock: = sin(origin.x * 0.118 + origin.z * 0.153 + x * 0.044)
			var rough: = sin(float(i) * 0.671 + j * 1.4108) + 0.666 * cos(float(i) * 0.341 - j * 0.67)
			var section: = lerpf(l, u, 0.5 + x / 60.0)
			var crest: = lerpf(9.47 + m * 2.85, section + 6.36 * m, t)
			var height: = crest + along_rock * (1.12 + 2.0 * t) + rough * (0.809 + t)
			if absf(x) > 18.0:
				var v: = origin + lateral * x
				height = lerpf(height, atlas.height(v.x, v.z) - origin.y - 3.67, smoothstep(19.0, 30.0, absf(x)))
			var c: = origin + lateral * x + Vector3.UP * height
			outer.push_back(c)
			if ends:
				var e: = origin + lateral * (r.widths[i] - 0.16) * cos(a) + Vector3.UP * (2.43 + sin(a) * 4.22)
				if j < 0 or j > 12:
					var wing: = float(maxi( - j, j - 12))
					e = origin + lateral * (r.widths[i] - 0.16 + maxf(0.0, wing - 1.0) * 8.4) * signf(x) - Vector3.UP * 2.93
				inner.push_back(e)
		for j in outer.size() - 1:
			if i > begin:
				structure_quad(4, last[j], outer[j], outer[j + 1], last[j + 1])
				add_quad(decks[3], last[j], outer[j], outer[j + 1], last[j + 1])
			if ends:
				if i == begin:
					structure_quad(4, inner[j], outer[j], outer[j + 1], inner[j + 1], true)
				else:
					structure_quad(4, inner[j + 1], outer[j + 1], outer[j], inner[j], true)
		last = outer
