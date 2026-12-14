extends RefCounted
class_name MaterialPalette

static var _cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func get_material(
	color: Color,
	roughness: float = 0.72,
	metallic: float = 0.0,
	emission_strength: float = 0.0,
	pattern: String = ""
) -> StandardMaterial3D:
	var key := "%s_%.2f_%.2f_%.2f_%s" % [color.to_html(true), roughness, metallic, emission_strength, pattern]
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
	if not pattern.is_empty():
		var tex := get_pattern_texture(pattern)
		if tex != null:
			mat.albedo_texture = tex
			if pattern == "terrazzo":
				mat.uv1_scale = Vector3(12.0, 12.0, 1.0)
			elif pattern == "wood":
				mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
			elif pattern == "fabric":
				mat.uv1_scale = Vector3(6.0, 6.0, 1.0)
	_cache[key] = mat
	return mat


static func get_pattern_texture(pattern: String) -> ImageTexture:
	if _tex_cache.has(pattern):
		return _tex_cache[pattern]

	var tex: ImageTexture = null
	match pattern:
		"terrazzo":
			tex = _make_terrazzo_texture()
		"wood":
			tex = _make_wood_texture()
		"fabric":
			tex = _make_fabric_texture()
		"book_cover":
			tex = _make_book_cover_texture()
		"cork":
			tex = _make_cork_texture()

	if tex != null:
		_tex_cache[pattern] = tex
	return tex


static func _make_terrazzo_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	for y in size:
		for x in size:
			var border := (x < 3 or y < 3)
			var base := 0.88 if border else 0.98
			var speckle := rng.randf_range(-0.025, 0.02)
			var c := clampf(base + speckle, 0.78, 1.0)
			img.set_pixel(x, y, Color(c, c * 0.99, c * 0.96, 1.0))
	# Add subtle warm terrazzo chips
	for _i in 65:
		var cx := rng.randi_range(4, size - 5)
		var cy := rng.randi_range(4, size - 5)
		var chip_col := Color(0.86, 0.82, 0.74, 1.0) if rng.randf() < 0.6 else Color(0.76, 0.84, 0.88, 1.0)
		img.set_pixel(cx, cy, chip_col)
		img.set_pixel(cx + 1, cy, chip_col)
		img.set_pixel(cx, cy + 1, chip_col)
	return ImageTexture.create_from_image(img)


static func _make_wood_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var wave := sin(float(y) * 0.32 + sin(float(x) * 0.09) * 2.2) * 0.07
			var grain := sin(float(y) * 1.15) * 0.03
			var v := clampf(0.92 + wave + grain, 0.76, 1.0)
			img.set_pixel(x, y, Color(v, v * 0.96, v * 0.90, 1.0))
	return ImageTexture.create_from_image(img)


static func _make_fabric_texture() -> ImageTexture:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var weave := 0.93 if ((x + y) % 4 == 0 or (x - y) % 4 == 0) else 1.0
			img.set_pixel(x, y, Color(weave, weave, weave, 1.0))
	return ImageTexture.create_from_image(img)


static func _make_book_cover_texture() -> ImageTexture:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var is_frame := (x >= 6 and x <= 57 and (y == 6 or y == 57)) or (y >= 6 and y <= 57 and (x == 10 or x == 57))
			var is_emblem := (x >= 26 and x <= 38 and y >= 24 and y <= 36)
			if is_frame or is_emblem:
				img.set_pixel(x, y, Color(1.0, 0.98, 0.88, 1.0))
			else:
				img.set_pixel(x, y, Color(0.92, 0.92, 0.92, 1.0))
	return ImageTexture.create_from_image(img)


static func _make_cork_texture() -> ImageTexture:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	for y in size:
		for x in size:
			var v := rng.randf_range(0.84, 1.0)
			img.set_pixel(x, y, Color(v, v * 0.95, v * 0.88, 1.0))
	return ImageTexture.create_from_image(img)
