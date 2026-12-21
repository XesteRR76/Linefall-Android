class_name RoadAtlas
extends RefCounted

const REGIONS: = ["Янтарная долина", "Белые вершины", "Медный каньон", "Лазурный берег"]
const POI: = {
	"valley": ["Янтарная долина", 1, 1826.0, 1], 
	"mountain": ["Белые вершины", 0, 7264.0, 1], 
	"canyon": ["Медный каньон", 0, 1856.0, 1], 
	"coast": ["Лазурный берег", 0, 15704.0, 1], 
	"crash": ["Полигон удара", 0, 18800.0, 1], 
	"highway": ["Меридиан", 1, 32.0, 1], 
	"loop": ["Кольцо ветров", 0, 20980.0, 1], 
	"pass": ["Серпантин", 0, 4946.0, 1], 
	"tunnel": ["Северная галерея", 0, 8734.0, 1], 
	"bridge": ["Виадук Чаек", 0, 16136.0, 1], 
	"lighthouse": ["Маяк Соль", 1, 5063.0, 1], 
	"harbor": ["Порт Лира", 0, 14702.0, 1], 
	"village": ["Село Лён", 3, 1148.0, 1], 
	"ruins": ["Старый форт", 0, 10139.0, 1], 
	"windfarm": ["Ветряки", 1, 2042.0, 1], 
	"festival": ["Парк LINEFALL", 1, 1875.0, 1], 
	"gravel": ["Карьер", 7, 80.0, 1], 
	"dirt": ["Красный ручей", 6, 119.0, 1], 
	"jump": ["Трамплин Карст", 12, 430.0, 1], 
	"fuel": ["АЗС Рубин", 0, 1850.0, 1], 
	"cafe": ["Кафе Аква", 9, 802.0, 1], 
	"pier": ["Причалы Лиры", 0, 14814.0, 1], 
	"farm": ["Ферма Ива", 3, 493.0, 1], 
	"vista": ["Смотровая Зенит", 0, 10588.0, 1], 
}


const DISTRICTS: = {
	"surf": ["Спуск к прибою", 15, 355.2, 1], 
	"cape": ["Северный мыс", 15, 629.653, 1], 
	"cliff": ["Морские скалы", 0, 17660.0, -1], 
	"palms": ["Пальмовый бульвар", 0, 14688.273, 1], 
	"mainst": ["Главная улица", 3, 1811.48, 1], 
	"oldtown": ["Старые мастерские", 0, 15345.0, 1], 
	"woodlane": ["Лесная петля", 16, 33.0, 1], 
	"square": ["Старая ратуша", 5, 2090.8, 1], 
	"bell": ["Площадь у церкви", 17, 160.85, 1], 
	"lane": ["Рыночный переулок", 18, 22.0, 1], 
}
static var destinations: Dictionary = POI.merged(DISTRICTS)
const EXTENT: = 2000.0
const RES: = 2.5
const COUNT: = 1601
const HEX: = 40.0

class Road:
	var id: String
	var title: String
	var closed: bool
	var kind: int
	var speed: int
	var width: float
	var points: = PackedVector3Array()
	var side: = PackedVector3Array()
	var distances: = PackedFloat32Array()
	var curve: = PackedFloat32Array()
	var widths: = PackedFloat32Array()
	var crossing: = PackedFloat32Array()
	var structure: = PackedByteArray()
	var node: = PackedInt32Array()
	var gids: = PackedInt32Array()
	var junction_indices: = PackedInt32Array()
	var num: = 0
	var length: = 0.0
	var ramp_s: = -1.0

	func setup(raw: Dictionary) -> void :
		id = raw.id
		title = raw.title
		closed = raw.closed
		kind = int(raw.kind)
		width = raw.width
		speed = int(raw.speed)
		for s: Array in raw.samples:
			points.push_back(Vector3(s[0], s[1], s[2]))
			side.push_back(Vector3( - s[4], s[5], s[3]))
			widths.push_back(s[6])
			curve.push_back(s[7])
			crossing.push_back(s[8])
			structure.push_back(int(s[9]))
			node.push_back(int(s[10]))
			if s[10] >= 0:
				junction_indices.push_back(num)
			distances.push_back(s[11])
			num += 1
		length = distances[num - 1]

	func distance_on_road(s: float) -> float:
		return fposmod(s, length) if closed else clampf(s, 0, length)

	func progress(delta: float) -> float:
		return wrapf(delta, - length * 0.5, length * 0.5) if closed else delta

	func sample_index(s: float) -> int:
		return clampi(distances.bsearch(distance_on_road(s)) - 1, 0, num - 2)

	func at(distance: float, dir: int = 1, lateral: float = 0.0, lift: float = 0.0) -> Transform3D:
		var d: = distance_on_road(distance)
		var k: = clampi(distances.bsearch(d) - 1, 0, num - 2)
		var t: = clampf((d - distances[k]) / (distances[k + 1] - distances[k]), 0, 1)
		var p: = points[k].lerp(points[k + 1], t)
		var right: = side[k].lerp(side[k + 1], t) * dir
		var segment: = points[k + 1] - points[k]
		var f: = Vector3(right.z, dir * segment.y / maxf(0.05, Vector2(segment.x, segment.z).length()), - right.x).normalized()
		var up: = right.cross(f).normalized()
		return Transform3D(Basis(f.cross(up).normalized(), up, - f), p + right * lateral + up * lift)

	func lane(distance: float, outer: bool = false) -> float:
		var n: = sample_index(distance)
		if width > 8.5:
			return 6.27 if outer else 2.21
		if id in ["promontory", "millpass"]: return widths[n] * 0.384
		if id in ["belltown", "lane"]: return widths[n] * 0.342
		return minf(widths[n] * 0.435, 2.4)

	func traffic_lane(s: float, signum: int, outer: = false) -> float:
		var standard: = lane(s, outer)
		if ramp_s < 0: return standard
		var gap: = s - ramp_s
		var merge: = smoothstep(-54.0, -24.0, gap) * (1.0 - smoothstep(6.0, 36.0, gap))
		return lerpf(standard, -2.165 * signum, merge)

	func nearest_junction(s: float, signum: int) -> int:
		var want: = INF
		var result: = -1
		for i in junction_indices:
			var delta: float = (distances[i] - s) * signum
			if closed:
				delta = fposmod(delta, length)
			if delta < - 0.15:
				continue
			if delta < want:
				want = delta
				result = i
		return result



var roads: Array[Road] = []
var drives: Array[Road] = []
var parents: Dictionary = {}
var branches: Dictionary = {}
var addresses: Dictionary = {}
var junctions: Array = []
var detail: = PackedFloat32Array()
var buckets: Dictionary = {}
var graph: = AStar3D.new()
var mid_by_grid: Dictionary = {}
var total: = 0.0
var road_by_point: Dictionary = {}
var scenic: Dictionary = {}
var node_count: = 0

func read() -> void :
	var file: = FileAccess.open("res://data/world/relief.lfb", FileAccess.READ)
	detail = file.get_buffer(file.get_length()).to_float32_array()
	assert (detail.size() == COUNT * COUNT)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/network.json"))
	node_count = data.nodes.size()
	for i in node_count:
		junctions.append([])
	graph.reserve_space(16000)
	var cursor: = node_count
	for rec: Dictionary in data.roads:
		var r: = Road.new()
		r.setup(rec)
		var n: = roads.size()
		roads.append(r)
		addresses[r.id] = n
		total += r.length
		for k in r.num:
			var point: = r.points[k]
			var id: = r.node[k]
			if id >= 0 and ( not r.closed or k != r.num - 1):
				junctions[id].append(Vector2i(n, k))
			if id < 0:
				id = cursor
				cursor += 1
			if r.closed and k == r.num - 1:
				id = r.gids[0]
			if not graph.has_point(id):
				graph.add_point(id, point)
				road_by_point[id] = Vector2i(n, k)
			r.gids.append(id)
			if k > 0 and r.gids[k - 1] != id:
				graph.connect_points(r.gids[k - 1], id)
			var cell: = Vector2i(floori(point.x / HEX), floori(point.z / HEX))
			if not buckets.has(cell):
				buckets[cell] = []
			buckets[cell].append(Vector2i(n, k))
	drives.assign(roads)


	for description: Array in [[Vector2i(0, 0), "promontory"], [Vector2i(3, 3), "millpass"], [Vector2i(5, 3), "belltown"], [Vector2i(17, 5), "lane"]]:
		var parent: Vector2i = description[0]
		var path: = "res://data/world/" + str(description[1]) + ".json"
		var access: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var branch: = Road.new()
		branch.setup(access)
		var gates: = PackedInt32Array(access.connections)
		var local_id: = drives.size()
		drives.append(branch)
		parents[local_id] = parent
		branches[local_id] = gates
		total += branch.length


		for k in branch.num:
			var id: = cursor
			if k == 0 or k == branch.num - 1:
				var side: = 0 if k == 0 else 1
				id = drives[parent[side]].gids[gates[side]]
			else:
				var p: = branch.points[k]
				graph.add_point(id, p)
				cursor += 1
				road_by_point[id] = Vector2i(local_id, k)
				var cell: = Vector2i(floori(p.x / HEX), floori(p.z / HEX))
				if not buckets.has(cell): buckets[cell] = []
				buckets[cell].append(Vector2i(local_id, k))
			branch.gids.append(id)
			if k > 0: graph.connect_points(branch.gids[k - 1], id)
		print("Access / ", branch.title, " / ", snappedf(branch.length, 0.1), " m")
	print("Atlas / ", drives.size(), " roads / ", snappedf(total, 0.1), " m / ", node_count, " junctions")

func height(x: float, z: float) -> float:
	var ix: = clampf((x + EXTENT) / RES, 0, COUNT - 1.001)
	var iz: = clampf((z + EXTENT) / RES, 0, COUNT - 1.001)
	var k: = int(ix) + int(iz) * COUNT
	var u: = ix - int(ix)
	return lerpf(lerpf(detail[k], detail[k + 1], u), lerpf(detail[k + COUNT], detail[k + COUNT + 1], u), iz - int(iz))

static func region(pos: Vector3) -> int:
	if pos.x > 1090:
		return 3
	if pos.z < -301 and pos.x < 176:
		return 1
	if pos.x < -342 and pos.z > 272:
		return 2
	return 0

func near(p: Vector3, with_access: = false, heading: = Vector3.ZERO) -> Vector2i:
	var forward: = Vector2(heading.x, heading.z).normalized()
	var directed: = forward.length_squared() > 0.9
	var c: = Vector2i(floori(p.x / HEX), floori(p.z / HEX))
	var best: = INF
	var pair: = Vector2i(-1, -1)
	for x in range(c.x - 1, c.x + 2):
		for z in range(c.y - 1, c.y + 2):
			var cell: = Vector2i(x, z)
			if not buckets.has(cell):
				continue
			for address: Vector2i in buckets[cell]:
				if not with_access and address.x >= roads.size(): continue
				var t: = drives[address.x].points[address.y]
				var diff: = p - t
				var sq: = diff.x * diff.x + diff.z * diff.z + minf(25, diff.y * diff.y * 0.04)


				if directed and sq < 24.0 and address.x >= 17:
					var right: = drives[address.x].side[address.y]
					var alignment: = absf(forward.x * right.z - forward.y * right.x)
					sq += minf(8.7, 18.3 * (1.0 - alignment))
				if sq < best:
					best = sq
					pair = address
	if pair.x < 0 or best > HEX * HEX:
		pair = road_by_point[graph.get_closest_point(Vector3(p.x, height(p.x, p.z), p.z))]
		while not with_access and pair.x >= roads.size():
			var parent: Vector2i = parents[pair.x]
			var gates: PackedInt32Array = branches[pair.x]
			var a: = drives[parent.x].points[gates[0]]
			var b: = drives[parent.y].points[gates[1]]
			var side: = 0 if p.distance_squared_to(a) < p.distance_squared_to(b) else 1
			pair = Vector2i(parent[side], gates[side])
	return pair

func closest_pose(p: Vector3, forward: = Vector3.ZERO) -> Transform3D:
	var addr: = near(p, true, forward)
	var road: = drives[addr.x]
	var d: = road.distances[addr.y]
	var t: = road.at(d)
	var signum: = 1 if forward.dot( - t.basis.z) >= 0 else -1
	return road.at(d, signum, road.traffic_lane(d, signum), 0.12)

func poi_pose(key: String) -> Transform3D:
	if scenic.has(key): return scenic[key]
	var record: Array = destinations.get(key, POI.valley)
	var r: = drives[int(record[1])]
	var d: float = record[2]


	var lane: = 1.454 if key == "oldtown" else r.lane(d)

	if key == "cape": lane = 1.798


	if key == "palms": lane = 1.351
	if key == "mainst": lane = 1.647
	if key == "bell": lane = 1.586
	return r.at(d, record[3], lane, 0.119)

func route(a: Vector3, b: Vector3) -> PackedVector3Array:
	var first: = near(a, true)
	var last: = near(b, true)
	return graph.get_point_path(drives[first.x].gids[first.y], drives[last.x].gids[last.y])

func candidates(position: Vector3, radius: float) -> Array[Vector2i]:
	var results: Array[Vector2i] = []
	var cell: = Vector2i(floori(position.x / HEX), floori(position.z / HEX))
	var size: = ceili(radius / HEX)
	for i in range(cell.x - size, cell.x + size + 1):
		for j in range(cell.y - size, cell.y + size + 1):
			var key: = Vector2i(i, j)
			if buckets.has(key):
				var a: Array = buckets[key]
				for index in range(0, a.size(), 7):
					var loc: Vector2i = a[index]
					if loc.x >= roads.size(): continue
					if roads[loc.x].points[loc.y].distance_squared_to(position) < radius * radius:
						results.append(loc)
	return results
