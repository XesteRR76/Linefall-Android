extends RefCounted


static var cache: Dictionary = {}

static func bind(mat: ShaderMaterial) -> ShaderMaterial:
	if DisplayServer.get_name() == "headless" or not mat.shader: return mat
	for param: Dictionary in mat.shader.get_shader_uniform_list():
		if param.type != TYPE_OBJECT: continue
		var key: = String(param.name)
		if not cache.has(key):
			var root: = "res://art/finish/" + key
			var path: = root + (".hdr" if key.begins_with("light_") else ".png")
			if not ResourceLoader.exists(path): continue
			cache[key] = load(path)
		mat.set_shader_parameter(key, cache[key])
	return mat

static func create(shader: Shader) -> ShaderMaterial:
	var mat: = ShaderMaterial.new()
	mat.shader = shader
	return bind(mat)
