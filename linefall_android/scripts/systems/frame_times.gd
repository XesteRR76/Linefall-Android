extends RefCounted



var stages: Array[Dictionary] = []
var history: Array[PackedFloat64Array] = []
var tree: SceneTree
var draw_start: = 0
var draw_end: = 0
var first_physics: = 0
var physics_ticks: = 0
var enabled: = false
const COLUMNS: = "t_us dt_us before_draw_us draw_us after_draw_us physics_window_us ticks gpu_ms viewport_cpu_ms x y z kmh traffic tiles growth_queue growth_ms street_update capture_face canvas mesh surface draw specialization"

func attach(host: Linefall) -> void :
	tree = host.get_tree()
	tree.physics_frame.connect(physics)
	RenderingServer.frame_pre_draw.connect(begin)
	RenderingServer.frame_post_draw.connect(end)

func begin() -> void :
	if enabled: draw_start = Time.get_ticks_usec()

func end() -> void :
	if enabled: draw_end = Time.get_ticks_usec()

func physics() -> void :
	if not enabled: return
	if first_physics == 0: first_physics = Time.get_ticks_usec()
	physics_ticks += 1

func start(title: String) -> void :
	history = []
	stages.append({"title": title, "samples": history})
	first_physics = 0
	physics_ticks = 0
	enabled = true

func record(game: Linefall, t: int, now: int) -> void :
	var v: = game.get_viewport().get_viewport_rid()
	var pos: = game.driver.position
	var valid: = t <= draw_start and draw_start <= draw_end and draw_end <= now
	history.append(PackedFloat64Array([now, now - t, draw_start - t if valid else -1, draw_end - draw_start if valid else -1, now - draw_end if valid else -1, 
		now - first_physics if first_physics else 0, physics_ticks, RenderingServer.viewport_get_measured_render_time_gpu(v), 
		RenderingServer.viewport_get_measured_render_time_cpu(v), pos.x, pos.y, pos.z, game.driver.speed * 3.6, game.traffic.active, 
		game.ground.full_mesh.size(), game.groves.pending.size(), game.groves.last_stream_ms, game.street_glass.next, game.local_reflections.slice, 
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS), 
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH), 
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE), 
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW), 
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)]))
	first_physics = 0
	physics_ticks = 0

func save(path: String) -> bool:
	enabled = false
	RenderingServer.frame_pre_draw.disconnect(begin)
	RenderingServer.frame_post_draw.disconnect(end)
	tree.physics_frame.disconnect(physics)
	var file: = FileAccess.open(path, FileAccess.WRITE)
	if not file: return false
	file.store_string(JSON.stringify({"format": 1, "columns": COLUMNS.split(" "), "stages": stages}))
	file.close()
	return true
