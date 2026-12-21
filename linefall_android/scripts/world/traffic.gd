class_name TrafficFlow
extends Node3D
const AI = preload("res://scripts/world/civilian.gd")
const POOL_TYPES: Array[int] = [0, 1, 0, 5, 2, 0, 3, 5, 1, 0, 4, 5, 2, 0, 1, 0, 5, 3, 1, 4, 0, 2, 5, 0, 1, 3, 0, 2, 1, 0, 5, 0]
var pool: Array[AI] = []
var density: = 0.626
var atlas: RoadAtlas
var player: DriveCar
var camera: Camera3D
var active: = 0
var nearby: = 0
var spawned: = 0
var pooled: = 0
var collisions: = 0
var yields: = 0
var turns: = 0
var braking_events: = 0
var passes: = 0
var returns: = 0
var current_hour: = 14.0
var wet: = 0.0
var night: = false
var spawn_timer: = 0.0
var seeded_frame: = -2
var reservations: Dictionary = {}
var rng: = RandomNumberGenerator.new()
var time: = 0.0
var mute: = false
var disabled: = false
var hide_near: = false
signal horn(where: Vector3)
signal collision(where: Vector3)

func setup(network: RoadAtlas, view: Camera3D) -> void :
	atlas = network
	camera = view
	rng.seed = 612096
	for i in POOL_TYPES.size():
		var car: = AI.new()
		add_child(car)
		car.construct(i, POOL_TYPES[i])
		car.park()
		car.bumped.connect(_bump)
		pool.append(car)

func _bump(car: AI) -> void :
	collisions += 1
	collision.emit(car.position)

func set_density(amount: float) -> void :
	density = clampf(amount, 0.0, 1.0)
	if density <= 0.001:
		clear()
	else:
		spawn_timer = 0.0

func clear() -> void :
	for car in pool:
		if car.running:
			car.park()
			pooled += 1
	active = 0
	nearby = 0
	reservations.clear()

func desired() -> int:
	if not player or density <= 0.001:
		return 0
	var reg: = RoadAtlas.region(player.position)
	var factor: float = [1.0, 0.723, 0.789, 0.957][reg]
	var clock: = 0.604 if current_hour < 6 or current_hour > 21 else (1.09 if current_hour >= 16 and current_hour < 19 else 1.0)
	return clampi(roundi(density * 32.0 * clock * factor), 1, POOL_TYPES.size())

func seed_around(promenade: = false) -> void :
	clear()
	if desired() < 1:
		return
	var pair: = atlas.near(player.position)
	var r: = atlas.roads[pair.x]
	var d: = r.distances[pair.y]
	var signum: = -1 if r.at(d).basis.z.dot( - player.global_basis.z) > 0.0 else 1
	var k: = 0



	for off in [112.0, 54.25 if promenade else 182.0, -107.0, -172.0, 256.0, -245.0, 318.0, -314.0]:
		if k >= desired():
			break
		var dest: = r.distance_on_road(d + float(off) * signum)
		if absf(r.progress(dest - d)) < 52.0: continue
		if spawn_at(pair.x, dest, signum * (1 if k % 2 == 0 else -1), false, promenade and k == 1):
			k += 1
	replenish(true)
	seeded_frame = Engine.get_physics_frames()
	spawn_timer = 0.137

func spawn_at(id: int, at: float, signum: int, check_camera: = true, passenger: = false) -> bool:
	var road: = atlas.roads[id]
	if road.ramp_s > 0 and absf(road.ramp_s - at) < 70.0: return false
	var idx: = road.sample_index(at)
	if road.crossing[idx] < 26 or ( not road.closed and minf(road.length - at, at) < 25):
		return false
	var spot: = road.points[idx]
	if spot.distance_squared_to(player.position) < 48.0 * 48.0:
		return false
	if check_camera and is_instance_valid(camera) and camera.is_position_in_frustum(spot + Vector3.UP * 1.47):
		return false
	for c in pool:
		if c.running and c.position.distance_squared_to(spot) < 33.0 * 33.0:
			return false



	var junction: = road.nearest_junction(at, signum)
	var approach: = road.progress((road.distances[junction] - at) * signum) if junction >= 0 else INF
	var setback: = stop_offset(id, road, junction, road.lane(at, true)) if approach < 124.0 else 0.0
	var first: = rng.randi_range(0, pool.size() - 1)
	for j in pool.size():
		var c: = pool[(j + first) % pool.size()]
		if c.running: continue
		if passenger and c.model_id not in [0, 5]: continue
		if c.model_id == 4 and not (id in [3, 4, 5, 12, 13, 14] and current_hour > 5 and current_hour < 21): continue
		if c.model_id in [2, 3] and road.kind >= 2: continue
		var room: = approach - setback - c.z_length * 0.5
		if room < 1.0: continue
		c.wake(id, road, at, signum, rng)
		if approach < 124.0:


			var limit: = sqrt(1.44 + 12.0 * room) - 1.2
			if limit < c.velocity:
				c.velocity = limit
				c.goal = limit
				c.command_velocity = - c.target.basis.z * limit
		spawned += 1
		active += 1
		return true
	return false

func replenish(initial: bool = false) -> void :
	var need: = desired() - active
	if need <= 0: return
	var list: = atlas.candidates(player.position, 449.0)
	if list.is_empty(): return
	var bias: = atlas.near(player.position)
	for i in range(mini(63, need * 5 + 8)):
		var address: Vector2i = list[rng.randi_range(0, list.size() - 1)]
		var road: = atlas.roads[address.x]
		var d: = float(road.distances[address.y])
		if i % 3 == 0:
			address = bias
			road = atlas.roads[bias.x]
			d = road.distance_on_road(road.distances[bias.y] + (1 if rng.randf() < 0.5 else -1) * rng.randf_range(139.0, 417.0))
		var gap: = road.at(d).origin.distance_to(player.position)
		if gap < 86 or gap > 454.0: continue
		if spawn_at(address.x, d, 1 if rng.randf() < 0.5 else -1, not initial):
			need -= 1
			if need <= 0 or ( not initial and i > 12):
				return

func _physics_process(delta: float) -> void :
	if not is_instance_valid(player) or disabled: return
	time += delta



	if Engine.get_physics_frames() <= seeded_frame + 1:
		for car in pool:
			if car.running and not car.simulating and not car.crashed and car.position.distance_squared_to(car.target.origin) > 4.0:
				car.global_transform = car.target
				car.reset_physics_interpolation()
	spawn_timer -= delta
	var want: = desired()
	if spawn_timer < 0:
		spawn_timer = 0.32
		replenish()
	var cnt: = 0
	nearby = 0
	for car in pool:
		if not car.running: continue
		var range2: = player.position.distance_squared_to(car.position)
		var past: = not is_instance_valid(camera) or camera.is_position_behind(car.position)
		if range2 > 590.0 * 590.0 or (range2 > 450.0 * 450.0 and past) or (active > want and past and range2 > 70.0 * 70.0) or car.position.y < -3.0:
			drop(car)
			continue
		if car.crashed:
			car.crash_time += delta
			if car.crash_time > 8.0 and (past or range2 > 170.0 * 170.0):
				drop(car)
				continue
			cnt += 1
			continue
		car.set_simulated(range2 < (108.0 * 108.0 if car.simulating else 92.0 * 92.0))
		if car.simulating: nearby += 1
		var dt: = delta
		if not car.simulating and range2 > 245.0 * 245.0:
			car.lod_timer += dt
			if car.lod_timer < 0.051:
				cnt += 1
				continue
			dt = car.lod_timer
			car.lod_timer = 0
		var r: = atlas.roads[car.road_id]
		car.tick -= dt
		car.beep_timer = maxf(car.beep_timer - dt, 0)
		car.lock_timer = maxf(car.lock_timer - dt, 0)
		if car.tick <= 0:
			var interval: = 0.081 if car.simulating else 0.189
			plan(car, r, interval)
			car.tick = interval
			r = atlas.roads[car.road_id]
		if car.stuck > 16.0 and past:
			drop(car)
			continue
		car.drive(dt, r, night, wet)
		cnt += 1
	active = cnt

func drop(car: AI) -> void :
	pooled += 1
	active = maxi(active - 1, 0)
	car.park()

func plan(car: AI, r: RoadAtlas.Road, period: float) -> void :
	var k: = r.sample_index(car.s)
	var base: = minf(r.speed / 3.6, AI.VMAX[car.model_id]) * car.cruise * (1.0 - wet * 0.213)
	var curvature: = maxf(absf(r.curve[k]), absf(r.curve[r.sample_index(car.s + car.dir * maxf(13.0, car.velocity * 1.43))]))
	car.goal = minf(base, sqrt(3.75 / maxf(curvature, 0.0001)))
	if r.ramp_s > 0 and absf(car.s - r.ramp_s) < 113.0:
		ramp_yield(car, r)
	var last: = r.nearest_junction(car.s, car.dir)
	if last >= 0 and car.lock_timer < 0.01:
		var within: = r.progress((r.distances[last] - car.s) * car.dir)
		if within >= 0 and within < 123:
			intersection(car, r, last, within, period)
	if not r.closed and ((car.dir > 0 and car.s > r.length - 1.5) or (car.dir < 0 and car.s < 1.5)):
		if car.lock_timer <= 0.0:
			choose_exit(car, r, 0 if car.dir < 0 else r.num - 1, true)
	if car.turn_length > 0:
		car.goal = minf(car.goal, 10.55)
	if r.width > 8.5 and car.model_id in [0, 1, 5] and car.turn_length <= 0.0 and car.lane_time <= 0.0 and car.lane_lock <= 0.0 and car.lock_timer <= 0.0 and car.velocity > 11.0 and r.crossing[k] > 104.0 and curvature < 0.0031:
		passing_lane(car, r)

	if player.position.distance_squared_to(car.position) < 123.0 * 123.0:
		path_obstacle(car, r, player.position, player.linear_velocity, player.spec.size.z, true)
	for other in pool:
		if not other.running or other == car: continue
		if car.road_id == other.road_id and car.dir == other.dir and (car.outer == other.outer or car.lane_time > 0.0 or other.lane_time > 0.0) and not other.crashed:
			var gap: = r.progress((other.s - car.s) * car.dir)
			if gap > 0 and gap < 87.0:
				brake_for(car, gap - (other.z_length + car.z_length) * 0.5, other.velocity, false)
		elif other.crashed and other.position.distance_squared_to(car.position) < 110.0 * 110.0:
			path_obstacle(car, r, other.position, other.linear_velocity, other.z_length, false)
		elif other.position.distance_squared_to(car.position) < 42.0 * 42.0:
			var p: = car.target.affine_inverse() * other.position
			if p.z < 0 and absf(p.x) < 2.36 and absf(p.y) < 2.35:
				brake_for(car, - p.z - (other.z_length + car.z_length) * 0.5, 0.0, false)



func path_obstacle(car: AI, r: RoadAtlas.Road, point: Vector3, v: Vector3, length: float, is_player: bool) -> void :
	var local: = car.target.affine_inverse() * point
	if local.z >= 0.0: return
	var d: float = - local.z
	var lane: = car.target
	if d > 11.0 and car.turn_length <= 0.0:
		for i in 2:
			var arc: = car.s + car.dir * d
			lane = r.at(arc, car.dir, r.traffic_lane(arc, car.dir, car.outer))
			local = lane.affine_inverse() * point
			d -= local.z
			if absf(local.z) < 0.41: break
	if d > 0.0 and absf(local.y) < 3.38 and absf(local.x) < 2.39:
		var ahead: = maxf(0.0, - lane.basis.z.dot(v))
		brake_for(car, d - (length + car.z_length) * 0.5, ahead, is_player)



func passing_lane(car: AI, r: RoadAtlas.Road) -> void :
	if not car.outer and not car.passing: return
	var to_outer: = not car.outer
	var desire: = to_outer
	for other in pool:
		if other == car or not other.running or other.road_id != car.road_id: continue
		var gap: float = r.progress((other.s - car.s) * car.dir)
		if absf(gap) > 115.0: continue
		if other.crashed or other.turn_length > 0.0: return
		if other.dir != car.dir: continue
		if other.lane_time > 0.0 and absf(gap) < 52.0: return
		var closing: float = car.velocity - other.velocity
		if other.outer == to_outer:

			var rear: = 19.5 + maxf(0.0, - closing) * 3.56
			var front: = 32.0 + maxf(0.0, closing) * 3.42
			if to_outer and other.velocity < car.goal - 1.6: front = maxf(front, 68.0)
			if gap > - rear and gap < front: return
		elif car.outer and gap > 20.0 and gap < 59.0 and car.goal > other.velocity + 3.1 and other.velocity > 5.5:
			desire = true
	if not desire: return
	if car.position.distance_squared_to(player.position) < 307.0 * 307.0:
		var nearest: = atlas.near(player.position)
		if nearest.x == car.road_id:
			var d: = r.distances[nearest.y]
			var basis_frame: = r.at(d, car.dir, r.lane(d, to_outer))
			var p: = basis_frame.affine_inverse() * player.position
			if absf(p.x) < 3.29 and absf(p.y) < 3.9:
				var gap: = r.progress((d - car.s) * car.dir) - p.z
				var diff: float = - basis_frame.basis.z.dot(player.linear_velocity) - car.velocity
				if gap > -34.0 - maxf(0.0, diff) * 3.48 and gap < 42.0 + maxf(0.0, - diff) * 3.26: return
		elif car.position.distance_squared_to(player.position) < 86.0 * 86.0: return
	car.lane_time = AI.CHANGE_SECONDS
	if to_outer: returns += 1
	else: passes += 1

func brake_for(car: AI, gap: float, leader: float, is_player: bool) -> void :
	var buffer: = 2.97 + car.velocity * 0.711
	if gap < buffer + maxf(9.0, (car.velocity - leader) * 2.35):
		car.goal = minf(car.goal, clampf(leader + (gap - buffer) * 0.675, 0, sqrt(maxf(0.0, (gap - 3.861) * 11.26))))
		if gap < 6.25 and leader < 0.42: car.goal = 0.0
		braking_events += 1
		if gap < 10 and car.beep_timer < 0.001 and is_player:
			car.beep_timer = 3.2
			if not mute: horn.emit(car.position)


func stop_offset(road_id: int, r: RoadAtlas.Road, i: int, lane: float) -> float:
	var back: = 8.57
	for junction: Vector2i in atlas.junctions[r.node[i]]:
		if junction.x == road_id: continue
		var crossroad: = atlas.roads[junction.x]
		var cosine: = minf(1.0, absf(r.side[i].dot(crossroad.side[junction.y])))
		var sine: = maxf(0.31, sqrt(1.0 - cosine * cosine))
		back = maxf(back, (crossroad.width + 1.01 + lane * cosine) / sine)
	return minf(back, 34.0)

func intersection(car: AI, r: RoadAtlas.Road, i: int, dist: float, period: float) -> void :
	var id: = r.node[i]
	if id < 0: return
	var required: = not r.closed and (i == 0 or i == r.num - 1)
	if car.junction_lock != id:
		car.junction_lock = id
		car.intending_turn = required or rng.randf() < 0.264
		car.wait = 0.0
		car.stop_line = stop_offset(car.road_id, r, i, r.lane(car.s, car.outer)) + car.z_length * 0.5
	var highest: = 0
	for w: Vector2i in atlas.junctions[id]:
		highest = maxi(highest, atlas.roads[w.x].speed)
	var priority: = r.speed >= highest and not car.intending_turn
	var p: = r.points[i]
	var taken: = false
	var committed: = false
	if reservations.has(id):
		var reservation: Vector2 = reservations[id]
		taken = reservation.y > time and int(reservation.x) != car.tag
		committed = reservation.y > time and int(reservation.x) == car.tag
	if not committed and not priority and not taken:
		for other in pool:
			if other == car or not other.running: continue
			if other.road_id == car.road_id and ( not car.intending_turn or other.dir == car.dir): continue
			var delta: = p - other.position
			var approaching: bool = delta.dot( - other.target.basis.z) > 0.0 or delta.length_squared() < 225.0
			if approaching and delta.length_squared() < pow(18.0 + other.velocity * 2.38, 2) and other.velocity > 2.5:
				taken = true
				break
		if player.position.distance_squared_to(p) < 24.0 * 24.0: taken = true
	if not priority:
		car.goal = minf(car.goal, sqrt(55.0 + maxf(0.0, dist - 12.0) * 9.96))
	if taken or ( not priority and car.wait < 0.53):

		var clearance: = car.stop_line
		if taken or car.wait < 6.3:
			car.goal = minf(car.goal, sqrt(maxf(0.0, dist - clearance) * 9.81))
			if dist < clearance + 2.7:
				car.wait += period
				yields += 1
			return
	if dist < maxf(24.0, car.stop_line + 4.0):
		reservations[id] = Vector2(car.tag, time + (2.58 if car.intending_turn else 1.55))
	if dist < 9.66:
		choose_exit(car, r, i, required)

func choose_exit(car: AI, r: RoadAtlas.Road, index: int, necessary: bool) -> void :
	var opts: Array[Vector2i] = []
	var id: = r.node[index]
	if id >= 0:
		for branch: Vector2i in atlas.junctions[id]:
			if branch.x == car.road_id: continue
			var route: = atlas.roads[branch.x]
			if route.kind >= 2 and car.model_id in [2, 3] and not necessary: continue
			if branch.y > 1 or route.closed: opts.append(Vector2i(branch.x, -1))
			if branch.y < route.num - 2 or route.closed: opts.append(Vector2i(branch.x, 1))
	car.lock_timer = 3.45
	car.wait = 0.0
	car.junction_lock = -1
	if not necessary and (opts.is_empty() or not car.intending_turn):
		return
	var new_dir: = - car.dir
	var new_id: = car.road_id
	var next_idx: = index
	if not opts.is_empty():
		var choice: = opts[rng.randi_range(0, opts.size() - 1)]
		new_dir = choice.y
		new_id = choice.x
		for w: Vector2i in atlas.junctions[id]:
			if w.x == new_id: next_idx = w.y
	var target: = atlas.roads[new_id]
	car.turn_from = car.target
	car.turn_progress = 0
	car.turn_length = 17.5
	car.s = target.distance_on_road(target.distances[next_idx] - new_dir * 6.7)
	car.dir = new_dir
	car.road_id = new_id
	car.outer = false
	car.passing = false
	car.lane_time = 0.0
	car.lane_lock = 0.0
	car.goal = 8.9
	turns += 1




func ramp_yield(car: AI, r: RoadAtlas.Road) -> void :
	var x: = car.s - r.ramp_s
	if absf(x) < 67.0: car.goal = minf(car.goal, 12.0)
	var approach: = x < -50.0 if car.dir > 0 else x > 33.0
	if not approach: return
	for c in pool:
		if c == car or not c.running or c.road_id != car.road_id or c.dir == car.dir: continue
		var y: = c.s - r.ramp_s
		if (car.dir > 0 and y > -54.0 and y < 102.0) or (car.dir < 0 and y >= -50.0 and y < 34.0):
			var stop: = ( - x - 51.0) if car.dir > 0 else (x - 34.0)
			car.goal = minf(car.goal, sqrt(maxf(0.0, stop - 4.1) * 9.17))
			yields += 1
			break
