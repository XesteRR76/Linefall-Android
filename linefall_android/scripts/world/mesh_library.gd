extends RefCounted


static func slope_channels() -> Dictionary:
	var file: = FileAccess.open("res://art/geometry/strata.lfb", FileAccess.READ)
	var result: Dictionary = {}
	if not file or file.get_buffer(4).get_string_from_ascii() != "LFS1":
		push_error("Missing or invalid cliff transition file")
		return result
	for item in file.get_32():
		var key: = file.get_buffer(file.get_32()).get_string_from_utf8()
		result[key] = [file.get_var(false), file.get_var(false), file.get_var(false)]
	return result

const STREAMS: = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)

static func read(path: String) -> Dictionary:
	var file: = FileAccess.open("res://art/geometry/" + path + ".lfb", FileAccess.READ)
	var result: Dictionary = {}
	var version: = file.get_buffer(4).get_string_from_ascii() if file else ""
	if version != "LFV3" and version != "LFV4":
		push_error("Missing or invalid geometry " + path)
		return result
	var profiles: = slope_channels() if path == "habitat" else {}
	var detailed: = OS.get_cmdline_user_args().has("--full-trim")
	var count: = file.get_32()
	for i in count:
		var key: = file.get_buffer(file.get_32()).get_string_from_utf8()
		var data: Array = []
		data.resize(Mesh.ARRAY_MAX)
		for attribute: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
			data[attribute] = file.get_var(false)


		var levels: Dictionary = {}
		if version == "LFV4":
			for j in file.get_32():
				var threshold: = file.get_float()
				var indices: PackedInt32Array = file.get_var(false)
				if not detailed: levels[threshold] = indices
		var m: = ArrayMesh.new()
		var flags: = 0
		if profiles.has(key):
			var fields: Array = profiles[key]
			for j in 3:
				assert (fields[j] is PackedFloat32Array and fields[j].size() == data[Mesh.ARRAY_VERTEX].size() * 4)
				data[Mesh.ARRAY_CUSTOM0 + j] = fields[j]
			flags = STREAMS
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], levels, flags)
		m.resource_name = key
		result[key] = m
	return result
