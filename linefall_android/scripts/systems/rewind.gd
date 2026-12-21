class_name RewindTape
extends RefCounted


class Frame:
	var xf: Transform3D
	var v: Vector3
	var w: Vector3
	var gear: int
	var rpm: float
	var spin: PackedFloat32Array
	var steer: float
	var damaged: float
	var state: Dictionary
var frames: Array[Frame] = []
var stride: = 0
var running: = false
var cursor: = 0.0
var available: = 0.0
var active: Frame
var remaining: = 0.0

func clear() -> void :
	frames.clear()
	running = false
	active = null
	stride = 0
	available = 0.0

func record(car: DriveCar) -> void :
	stride = (stride + 1) % 4
	if stride != 0: return
	if car.disabled and frames.size() > 1 and frames[-1].damaged >= 1: return
	if not frames.is_empty() and car.speed < 0.1 and frames[-1].v.length() < 0.1 and frames[-1].damaged == car.damage: return
	var f: = Frame.new()
	f.xf = car.global_transform
	f.v = car.linear_velocity
	f.w = car.angular_velocity
	f.gear = car.gear
	f.rpm = car.rpm
	f.spin = car.spin.duplicate()
	f.steer = car.steer
	f.damaged = car.damage
	if frames.is_empty() or car.damage != frames[-1].damaged:
		f.state = car.shell.snapshot()
	else: f.state = frames[-1].state
	frames.append(f)
	if frames.size() > 300: frames.pop_front()
	available = frames.size() * 0.04

func start(car: DriveCar) -> bool:
	if frames.size() < 2: return false
	running = true
	car.freeze = true
	cursor = frames.size() - 1.0
	car.generation += 1
	car.remove_debris()
	active = frames[-1]
	return true

func scrub(dt: float, car: DriveCar) -> void :
	cursor = maxf(0.0, cursor - dt * 62.0)
	var i: = floori(cursor)
	var f: = frames[i]
	var r: = frames[mini(i + 1, frames.size() - 1)]
	var k: = cursor - i
	active = f
	remaining = cursor * 0.04
	var xf: = f.xf.interpolate_with(r.xf, k)
	car.global_transform = xf
	car.linear_velocity = f.v
	car.speed = f.v.length()
	car.spin = f.spin.duplicate()
	car.rpm = f.rpm
	car.gear = f.gear
	car.steer = f.steer
	if absf(car.damage - f.damaged) > 0.0001: car.load_damage(f.state)

func release(car: DriveCar) -> void :
	if not running: return
	running = false
	frames.resize(floori(cursor) + 1)
	var f: = active
	car.freeze = false
	car.teleport(f.xf, f.v, f.w)
	car.gear = f.gear
	car.steer = f.steer
	car.rpm = f.rpm
	car.spin = f.spin.duplicate()
	active = null
	available = frames.size() * 0.04
