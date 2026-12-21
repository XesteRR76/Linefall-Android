extends RefCounted


const LIMIT: = 32

static func copy_part(source: MeshInstance3D, anchor: Node3D, center: Vector3, detached: Dictionary, basis: = Basis.IDENTITY) -> void :
	var child: = MeshInstance3D.new()
	child.mesh = source.mesh
	child.transform = Transform3D(basis, - center)
	for k in child.mesh.get_surface_count():
		var surf: = source.get_active_material(k)
		if not surf: continue




		if not detached.has(surf):
			var mat: = surf.duplicate() as Material
			if mat is StandardMaterial3D:
				mat.emission_enabled = false
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			elif mat is ShaderMaterial and mat.shader == preload("res://shaders/coach.gdshader"):
				mat.set_shader_parameter("lamps", Vector3.ZERO)
			detached[surf] = mat
		if surf is ShaderMaterial and surf.shader == preload("res://shaders/coach.gdshader"):
			child.set_instance_shader_parameter("panel_pivot", source.position)
		child.set_surface_override_material(k, detached[surf])
	anchor.add_child(child)

static func fly(shell: Node3D, id: String, velocity: Vector3, power: float, detached: Dictionary) -> void :
	var source: MeshInstance3D = shell.nodes[id]
	var xf: = source.global_transform
	var bb: = source.get_aabb()
	var center: = bb.get_center()
	var wheel: = id.begins_with("Wheel_")
	var rng: RandomNumberGenerator = shell.rng
	var wreck: = RigidBody3D.new()
	wreck.name = "Loose_" + id
	wreck.mass = 22.3 if wheel else (4.2 if id.begins_with("Lights") else 12.0)
	wreck.collision_layer = 16
	wreck.collision_mask = 3
	wreck.continuous_cd = true
	wreck.physics_material_override = PhysicsMaterial.new()
	wreck.physics_material_override.bounce = 0.29 if wheel else 0.19
	wreck.physics_material_override.friction = 0.78 if wheel else 0.53
	var shape: = CollisionShape3D.new()
	var anchor: = Node3D.new()
	wreck.add_child(anchor)
	copy_part(source, anchor, center, detached)
	if wheel:
		var tire: = CylinderShape3D.new()
		tire.radius = shell.car.radius
		tire.height = bb.size.x
		shape.shape = tire
		shape.rotation.z = PI * 0.5
		var tag: = id.right(2)
		for type: String in ["Spokes_", "Aero_", "Disc_"]:
			var piece: MeshInstance3D = shell.nodes[type + tag]
			if piece.visible: copy_part(piece, anchor, center, detached, xf.basis.inverse() * piece.global_basis)
	else:
		var collider: = BoxShape3D.new()
		collider.size = bb.size.max(Vector3.ONE * 0.052)
		shape.shape = collider
	wreck.add_child(shape)
	shell.get_parent().get_parent().add_child(wreck)
	wreck.global_transform = Transform3D(xf.basis, xf * center + Vector3.UP * 0.107)
	var outward: Vector3 = ((xf * center) - shell.global_position).normalized()
	var heaviness: = 0.71 if wheel else (1.151 if id.begins_with("Lights") else 1.0)
	var spread: = Vector3(rng.randf_range( - 0.43, 0.43), rng.randf_range(0.41, 1.069), rng.randf_range( - 0.46, 0.46))

	wreck.linear_velocity = velocity * 0.565 + (outward + spread) * clampf(power * 0.254, 2.4, 9.2) * heaviness
	wreck.angular_velocity = Vector3(rng.randf_range(-11, 11), rng.randf_range(-7, 7), rng.randf_range(-9, 9))
	var debris: Array[RigidBody3D] = shell.debris
	for x in range(debris.size() - 1, -1, -1):
		if not is_instance_valid(debris[x]): debris.remove_at(x)
	debris.append(wreck)
	while debris.size() > LIMIT:
		var first: RigidBody3D = debris.pop_front()
		if is_instance_valid(first): first.queue_free()
	var tween: = wreck.create_tween()
	tween.tween_interval(13.6 + rng.randf_range( - 0.51, 0.65))
	tween.tween_property(anchor, "scale", Vector3.ONE * 0.002, 0.66)
	tween.tween_callback(wreck.queue_free)

static func dissolve(debris: Array[RigidBody3D]) -> void :
	for chunk in debris:
		if is_instance_valid(chunk): chunk.queue_free()
	debris.clear()
