extends RefCounted

var car: DriveCar
var d: = 0.0
var r: RoadAtlas.Road
var deviation: = 0.0
var fastest: = 0.0
var height: = 0.0
var jump: = 0.0
var slow: = 0
var grip: = 7.4
var braking: = 12.34
var lane_offset: = 0.0

func _init(vehicle: DriveCar, road: RoadAtlas.Road, distance: float):
	car = vehicle
	r = road
	d = distance
	if r.kind != 0:
		grip = 5.35
		braking = 9.1
func pilot(limit: float) -> bool:
	var diff: = car.position - r.at(d).origin
	d += clampf(diff.dot( - r.at(d).basis.z), -1.7, 3.0)
	var frame: = r.at(d)
	var err: = (car.position - frame.origin).dot(frame.basis.x)
	var offset: = lane_offset
	if r.ramp_s > 0: offset = lerpf(offset, -2.51, smoothstep(-107.0, -38.0, d - r.ramp_s) * (1.0 - smoothstep(22.0, 81.0, d - r.ramp_s)))
	var vertical: = car.position.y - frame.origin.y
	var i: = r.sample_index(d)
	deviation = maxf(deviation, absf(err))
	jump = maxf(jump, car.air_time)
	height = maxf(height, absf(vertical))
	if absf(err) > r.widths[i] + 1.85 or absf(vertical) > 2.75 or car.disabled or car.position.y < 0:
		print("DEPART ", car.position, " err ", err, " delta ", vertical, " velocity ", car.speed, " at ", d)
		return false
	var speed: = car.speed
	if speed < 0.94: slow += 1
	else: slow = 0
	if slow > 400: return false
	fastest = maxf(fastest, speed)
	var lead: = clampf(speed * 0.19, 2.8, 13.5)
	var future: = r.at(d + lead)
	var wheel_max: = deg_to_rad(car.spec.lock_deg) / (1.0 + 0.043 * speed + 0.00171 * speed * speed)
	var v: = maxf(speed, 6.0)
	var side: = car.linear_velocity.dot(frame.basis.x)
	var curve: = - future.basis.z.dot(frame.basis.x) / lead
	var need: = clampf(v * v * curve - (err - offset) * 5.4 - side * 3.16, -9.5, 9.5)
	var spin: = - car.angular_velocity.dot(car.basis.y)
	var yaw: = need / v
	var beta: = atan2(car.lateral_speed, v)
	var steer: = atan2(car.spec.wheelbase * yaw, v) + 0.101 * (yaw - spin) + need * 0.00075 - beta * 0.317
	car.wheel_input = clampf(steer / wheel_max, -1.0, 1.0)
	var cap: = limit
	for n in range(0, 115, 4):
		var j: int = (i + n) % (r.num - 1) if r.closed else mini(i + n, r.num - 2)
		var radius: = grip / maxf(0.0001, absf(r.curve[j]))
		cap = minf(cap, sqrt(radius + braking * maxf(0.0, n * 4.0 - speed * 0.448)))
	car.accelerator = clampf((cap - speed) * 0.257, 0, 1)
	car.brake_key = clampf((speed - cap) * 0.408, 0, 1)
	return true
