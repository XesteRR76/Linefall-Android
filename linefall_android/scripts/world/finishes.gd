extends RefCounted


static var cache: Dictionary = {}
# Huge secondary AO lookup maps (~595 MB VRAM combined); shaders safely fall back to hint_default_black/white.
const MOBILE_SKIP: = ["root_shade", "cobble_shade", "understory", "cape_soil"]

static func bind(mat: ShaderMaterial) -> ShaderMaterial:
	if DisplayServer.get_name() == "headless" or not mat.shader: return mat
	var is_mobile: = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--touch")
	for param: Dictionary in mat.shader.get_shader_uniform_list():
		if param.type != TYPE_OBJECT: continue
		var key: = String(param.name)
		if is_mobile and key in MOBILE_SKIP: continue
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
