extends RefCounted



var queue: Array[Patch] = []
var table: Dictionary = {}

class Patch:
	var data: Array
	var args: PackedFloat32Array
	var painted: bool
	var count: int
	var state: = -1
	var streams: Array
	var encoded: = false

static func stamp(data: Array, params: PackedFloat32Array, painted: bool) -> int:
	var old: Variant = data[Mesh.ARRAY_COLOR]
	if painted:
		var tint: = PackedColorArray()
		tint.resize((data[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		data[Mesh.ARRAY_COLOR] = tint
	var state: int = ClassDB.class_call_static(&"LinefallPress", &"stamp", data, params)
	if painted and state < 2: data[Mesh.ARRAY_COLOR] = old
	return state

func add(id: String, records: Array, params: PackedFloat32Array, paints: PackedByteArray, buffers: Array) -> void :
	var patches: Array[Patch] = []
	for k in records.size():
		var p: = Patch.new()
		p.data = records[k].duplicate()
		p.count = (p.data[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		p.painted = paints[k] != 0
		patches.append(p)
		if not params.is_empty():


			p.args = params.duplicate()
			p.args[10] = float(p.painted)
			if not buffers.is_empty() and ( not p.painted or (buffers[k].format & Mesh.ARRAY_FORMAT_COLOR) == 0):
				p.streams = [buffers[k].vertex_data, null, null]
			queue.append(p)
	table[id] = patches

func solve(k: int) -> void :
	var p: = queue[k]
	p.state = stamp(p.data, p.args, p.painted)
	if p.state < 1 or p.streams.is_empty(): return
	if p.state == 2:
		var attr: = PackedByteArray()
		attr.resize(p.count * 12)
		p.streams[1] = attr
	p.encoded = ClassDB.class_call_static(&"LinefallPress", &"encode", p.data, p.streams) == 1

func run() -> void :
	if queue.is_empty(): return
	var n: = mini(4, OS.get_processor_count() - 1)
	if n < 2 or queue.size() < 12 or OS.get_cmdline_user_args().has("--serial-folds"):
		for i in queue.size(): solve(i)
		return


	queue.sort_custom( func(a: Patch, b: Patch) -> bool: return a.count > b.count)
	var group: = WorkerThreadPool.add_group_task(solve, queue.size(), n, true, "Body deformation")
	WorkerThreadPool.wait_for_group_task_completion(group)
