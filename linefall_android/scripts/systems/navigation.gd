class_name Navigator
extends Node3D

signal arrived
var atlas: RoadAtlas
var destination: Variant = null
var points: = PackedVector3Array()
var remaining: = 0.0
var vertex: = 0
var refresh: = 0.0
var last_origin: = Vector3.ZERO
var ribbon: MeshInstance3D
var line_mat: StandardMaterial3D
var marker: Node3D
var name_hint: String = ""
var next_turn: = 0
var turn_in: = 0.0
var cache: Dictionary = {}
var show_line: = true
var time_to_render: = 0.0
var racing: = false

func setup(data: RoadAtlas) -> void :
	atlas = data
	ribbon = MeshInstance3D.new()
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribbon)
	line_mat = StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.vertex_color_use_as_albedo = true
	line_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	line_mat.emission_enabled = true
	line_mat.emission = Color(0.036, 0.11, 0.137)
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ribbon.material_override = line_mat

func clear() -> void :
	points.clear()
	destination = null
	name_hint = ""
	ribbon.mesh = null
	remaining = 0

func plot(from: Vector3, waypoint: Vector3, label: String = "") -> void :
	var close: = atlas.near(waypoint, true)
	destination = atlas.drives[close.x].points[close.y]
	name_hint = label if not label.is_empty() else atlas.drives[close.x].title
	recalculate(from)

func recalculate(from: Vector3) -> void :
	if destination == null: return
	points = atlas.route(from, destination)
	if points.is_empty():
		clear()
		return
	vertex = 0
	last_origin = from
	remaining = 0
	for k in range(1, points.size()):
		remaining += points[k - 1].distance_to(points[k])
	refresh = 0.2
	racing = false

func step(dt: float, body: DriveCar, race_points: PackedVector3Array = PackedVector3Array()) -> void :
	var pos: = body.position
	refresh -= dt
	time_to_render -= dt
	if destination != null and refresh <= 0:
		if pos.distance_to(destination) < 17:
			clear()
			arrived.emit()
		else:
			var index: = vertex
			var dist: = INF
			for k in range(vertex, mini(vertex + 40, points.size())):
				var q: = pos.distance_squared_to(points[k])
				if q < dist:
					dist = q
					index = k
			if (dist > 24.0 * 24.0 or (index == vertex and pos.distance_to(last_origin) > 23)) and pos.distance_to(last_origin) > 17.0:
				recalculate(pos)
			else:
				if index > vertex:
					for i in range(vertex, index):
						remaining = maxf(0, remaining - points[i].distance_to(points[i + 1]))
					last_origin = pos
				vertex = index
				next_turn = 0
				for j in range(vertex + 4, mini(vertex + 60, points.size() - 3), 3):
					var f: = (points[j] - points[j - 3]).normalized()
					var g: = (points[j + 3] - points[j]).normalized()
					if absf(f.cross(g).y) > 0.235:
						next_turn = -1 if f.cross(g).y > 0 else 1
						turn_in = (j - vertex) * 4.0
						break
				refresh = 0.228
	if not show_line or (destination == null and race_points.is_empty()):
		ribbon.visible = false
		return
	if time_to_render <= 0:
		racing = not race_points.is_empty()
		create_line(race_points if racing else points, 0 if racing else vertex, body.speed)
		time_to_render = 0.118

func create_line(path: PackedVector3Array, start: int, speed: float) -> void :
	ribbon.visible = true
	var geo: = ImmediateMesh.new()
	if path.size() <= start + 2:
		ribbon.visible = false
		return
	geo.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var finish: = mini(start + 71, path.size() - 1)
	for j in range(start, finish):
		var a: = path[j] + Vector3.UP * 0.111
		var b: = path[j + 1] + Vector3.UP * 0.111
		var side: = (b - a).normalized().cross(Vector3.UP)
		var future: = mini(j + 6, path.size() - 1)
		var diff: = 0.0
		if future > j + 1:
			diff = absf((b - a).normalized().cross((path[future] - path[j]).normalized()).y)
		var col: = Color("56e9f7")
		if diff * speed * speed > 201: col = Color("ff6139")
		elif diff * speed * speed > 119: col = Color("ffcc63")
		col.a = 0.82 * clampf((finish - j) / 9.0, 0.1, 1)
		geo.surface_set_color(col)
		var l: = a + side * 1.786
		var r: = b + side * 1.786
		for s: int in [-1, 1]:
			var e: = side * s * 0.286
			var c: = l.lerp(r, 0.504)
			var tip: = l.lerp(r, 0.826)
			for point: Vector3 in [l + e, c + e, tip, l + e, tip, l.lerp(r, 0.315), l + e, l.lerp(r, 0.315), l]:
				geo.surface_add_vertex(point)
	geo.surface_end()
	ribbon.mesh = geo
