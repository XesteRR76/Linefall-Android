class_name Catalog
extends RefCounted

const FLEET: = ["Pico", "Vesper", "Ferro", "Strale", "Caligo", "Mirra", "Riva", "Skarn", "Bison", "Lido", "Vektor"]
const SURFACES: = ["asphalt", "concrete", "dirt", "gravel", "grass", "sand", "wet"]
const WEATHER: = ["clear", "cloudy", "rain", "fog", "storm"]
const FINISHES: = ["Глянец", "Матовый", "Металлик"]
const UPGRADES: = ["engine", "tires", "springs", "brakes", "weight", "aero"]
const TUNING: = ["gearing", "pressure", "camber", "springs", "damp", "roll", "aero", "bias"]
const CHIPS: = ["ff571c", "edcf2d", "e42b4b", "32d0bc", "0078f5", "303a8b", "9657e7", "83925a", "edf0f1", "a3b3be", "212832", "914427"]
const ALLOYS: = ["c2ced6", "232b38", "ba8b4a", "f4eee6", "f13a35", "3391ba"]
const ASSISTS: = {"tcs": true, "esc": true, "abs": true, "steer": true, "auto": true, "line": true}
static var cars: Array[CarSpec] = []
static var surfaces: Array[SurfaceSpec] = []
static var weather: Array[WeatherSpec] = []
static var upgrades: Array[UpgradeSpec] = []
static var tunes: Array[TuningSpec] = []

static func boot() -> void :
	if not cars.is_empty():
		return
	for id: String in FLEET:
		cars.append(load("res://data/cars/" + id + ".tres"))
	for id: String in SURFACES:
		surfaces.append(load("res://data/surfaces/" + id + ".tres"))
	for id: String in WEATHER:
		weather.append(load("res://data/weather/" + id + ".tres"))
	for id: String in UPGRADES:
		upgrades.append(load("res://data/upgrades/" + id + ".tres"))
	for id: String in TUNING:
		tunes.append(load("res://data/tuning/" + id + ".tres"))

static func standard(index: int) -> Dictionary:
	var d: = {"paint": cars[index].paint.to_html(false), "finish": 0, "rim": 1 if FLEET[index] in ["Strale", "Vektor"] else 0, "style": 0, "stripe": false, "stages": {}, "tune": {}}
	for key: String in UPGRADES:
		d.stages[key] = 0
	for t in tunes:
		d.tune[t.key] = t.standard
	return d

static func computed(i: int, config: Dictionary) -> Dictionary:
	var c: = cars[i]
	var f: = {}
	for u in upgrades:
		f[u.key] = 1.0 + float(config.stages[u.key]) * u.effect
	var t: Dictionary = config.tune
	var pressure: float = t.pressure
	var camber: float = t.camber
	var rubber: float = f.tires * (1.0 - absf(pressure - 2.25) * 0.052) * (1.0 - absf(camber + 1.25) * 0.01)
	return {
		"kw": c.kw * f.engine, "torque": c.peak_torque * f.engine, "mass": c.mass_kg * f.weight, 
		"grip": rubber, "loose": 1.0 + (0.025 * (2.2 - pressure)), "camber": camber, 
		"gear": c.final_drive * t.gearing, 
		"speed": c.vmax * minf(pow(float(f.engine), 0.329), 1.055 / float(t.gearing)), 
		"spring": c.stiffness * f.springs * t.springs, 
		"damp": c.damping * sqrt(float(f.springs)) * t.damp, 
		"bar": c.roll_bar * t.roll, "df": c.downforce * f.aero * t.aero, 
		"drag": c.drag + 0.046 * (f.aero * t.aero - 1.0), 
		"brake": f.brakes, "bias": clampf(c.brake_bias + t.bias, 0.42, 0.78)
	}
