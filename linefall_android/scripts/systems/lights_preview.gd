extends RefCounted



const ENERGY: = 0.0001

static func rig(parent: Node3D, shell: CarShell) -> void :
	for lamp: SpotLight3D in shell.lamps:
		var head: = lamp.duplicate(0) as SpotLight3D
		head.light_energy = ENERGY
		head.visible = true
		parent.add_child(head)
	var rear: = shell.spill.duplicate(0) as OmniLight3D
	rear.light_energy = ENERGY
	rear.visible = true
	parent.add_child(rear)
	for k in 3:
		var lamp: = OmniLight3D.new()
		parent.add_child(lamp)
		lamp.light_energy = ENERGY
		lamp.position = Vector3(0.0, 5.0, -24.0 * k)
		lamp.omni_range = 19.0

static func prepare(game: Linefall) -> void :
	var shell: = game.driver.shell
	if game.driver.lights_mode != 1 and not (game.weather.dark and game.driver.lights_mode == 0):
		var lamps: = Node3D.new()
		shell.add_child(lamps)
		rig(lamps, shell)
		RenderingServer.frame_post_draw.connect(lamps.queue_free, CONNECT_ONE_SHOT)
	var road: = game.atlas.roads[0]
	var entry: = road.structure.find(2)
	if entry < 0: return
	var entrance: = road.distances[entry]
	for offset in [11.0, 318.0]:
		var spot: = road.at(entrance + offset, 1, 0.0, 0.119)
		if spot.origin.distance_to(game.driver.position) < 135.0: continue
		var preview: = SubViewport.new()
		preview.size = Vector2i(64, 40)
		preview.render_target_update_mode = SubViewport.UPDATE_ONCE
		game.add_child(preview)
		var mount: = Node3D.new()
		mount.transform = spot
		preview.add_child(mount)
		rig(mount, shell)
		var viewer: = Camera3D.new()
		mount.add_child(viewer)
		viewer.position = Vector3(0.0, 3.83, 9.44)
		viewer.look_at(spot * Vector3(0.0, 1.0, -7.5))
		viewer.fov = 61.0
		viewer.far = 170.0
		viewer.current = true
		RenderingServer.frame_post_draw.connect(preview.queue_free, CONNECT_ONE_SHOT)
