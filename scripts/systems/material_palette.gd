extends RefCounted
class_name MaterialPalette

static var _cache: Dictionary = {}


static func get_material(color: Color, roughness: float = 0.78, metallic: float = 0.0, emission_strength: float = 0.0) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f_%.2f" % [color.to_html(true), roughness, metallic, emission_strength]
	if _cache.has(key):
		return _cache[key]

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_strength
	_cache[key] = mat
	return mat
