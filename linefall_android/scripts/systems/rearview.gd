extends Node




const PANES: = {"Interior": "CabinMirror", "Mirror_L": "Mirrors", "Mirror_R": "Mirrors"}
var host: Node
var target: SubViewport
var lens: Camera3D
var shell: CarShell
var lenses: Dictionary = {}
var base_parts: Dictionary = {}
var elapsed: = 0.0

func setup(game: Node) -> void :
	if DisplayServer.get_name() == "headless": return
	host = game
	process_priority = 33
	target = SubViewport.new()
	target.name = "RearWindow"
	target.size = Vector2i(832, 240)
	target.positional_shadow_atlas_size = 0
	target.render_target_update_mode = SubViewport.UPDATE_DISABLED
	target.mesh_lod_threshold = 3.0
	add_child(target)
	lens = Camera3D.new()
	lens.name = "RearView"
	lens.fov = 34.42
	lens.near = 0.23
	lens.far = 426.0
	lens.cull_mask = 1 | 4 | 8
	target.add_child(lens)
	lens.current = true

func detach() -> void :
	for pane: Variant in lenses.values():
		if is_instance_valid(pane):
			pane.material_override = null
			pane.queue_free()
	lenses.clear()
	base_parts.clear()
	shell = null

func _exit_tree() -> void :
	detach()

func reframe(id: String) -> void :


	var part: MeshInstance3D = shell.nodes[id]
	base_parts[id] = part.mesh
	var pane: MeshInstance3D = lenses.get(id)
	for k in part.mesh.get_surface_count():
		if not shell.mirror_layout.has(id) or shell.mirror_layout[id].slot != k: continue
		if not pane:
			pane = MeshInstance3D.new()
			pane.layers = 16
			pane.name = "Silvered" + id
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat: = ShaderMaterial.new()
			mat.shader = preload("res://shaders/rearview.gdshader")
			mat.set_shader_parameter("rear_map", target.get_texture())
			mat.set_shader_parameter("side", 0.0 if id == "Interior" else -1.0 if id == "Mirror_L" else 1.0)
			pane.material_override = mat
			shell.add_child(pane)
			lenses[id] = pane
		var copy: = ArrayMesh.new()
		var data: = part.mesh.surface_get_arrays(k)
		data[Mesh.ARRAY_TEX_UV] = shell.mirror_layout[id].uv
		copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		pane.mesh = copy
		pane.transform = part.transform
		return

func _process(dt: float) -> void :
	if not target or not is_instance_valid(host) or not host.loaded: return
	var body: DriveCar = host.driver
	var is_mobile: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	var enable: bool = is_instance_valid(body) and body.shell.cockpit and not host.camera.orbit and not host.camera.photo and not body.disabled and (not is_mobile or host.weather.quality > 0)
	if not enable:
		if not lenses.is_empty(): detach()
		return
	if not is_instance_valid(shell) or shell != body.shell:
		detach()
		shell = body.shell
		elapsed = 1.0
	for id: String in PANES:
		if not shell.nodes.has(id): continue
		if not base_parts.has(id) or base_parts[id] != shell.nodes[id].mesh: reframe(id)
		if lenses.has(id): lenses[id].visible = not shell.lost.has(id) and shell.damage < 1.0
	var quality: int = host.weather.quality
	elapsed += dt
	var period: float = ([0.125, 0.0667, 0.0333] if is_mobile else [0.0667, 0.0333, 0.01666])[quality]
	if elapsed < period: return
	elapsed = fmod(elapsed, period)
	var dim: Vector2i = ([Vector2i(320, 96), Vector2i(512, 148), Vector2i(768, 224)] if is_mobile else [Vector2i(528, 152), Vector2i(832, 240), Vector2i(1104, 320)])[quality]
	if target.size != dim: target.size = dim
	var frame: = body.global_transform
	var from: = Vector3(0, body.spec.cockpit.y + 0.021, body.spec.size.z * 0.334)
	lens.global_transform = frame * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, - 0.074), from)
	target.render_target_update_mode = SubViewport.UPDATE_ONCE
