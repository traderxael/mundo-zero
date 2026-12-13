class_name MaterialsRealistic
extends RefCounted

## Materiales PBR reales (texturas CC0 de Poly Haven) para props,
## vegetación, casas, telas y criaturas. Carga lazy con caché.

static var _cache: Dictionary = {}
static var _tex_dir: String = "res://assets/textures/"

static func _load_tex(filename: String) -> Texture2D:
	if _cache.has(filename):
		return _cache[filename] as Texture2D
	var path: String = _tex_dir + filename
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
		if tex == null and not path.ends_with(".exr"):
			# Fallback SOLO para JPG/PNG (Image.load no soporta EXR/DDS):
			# cargar imagen directamente del archivo si aún falta el .import.
			var img: Image = Image.new()
			var err: int = img.load(path)
			if err == OK:
				tex = ImageTexture.create_from_image(img)
		# Si es EXR y todavía no importó, devuelve null sin spam de errores:
		# el material simplemente queda sin normal map hasta el próximo arranque.
	_cache[filename] = tex
	return tex


## Material PBR completo: albedo tintado * textura + normal + roughness.
static func pbr(base_name: String, tint: Color = Color.WHITE, uv_scale: float = 1.0, rough_mult: float = 1.0, metallic: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s|%s|%.2f|%.2f|%.2f" % [base_name, str(tint), uv_scale, rough_mult, metallic]
	if _cache.has("mat_" + key):
		return _cache["mat_" + key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	var alb: Texture2D = _load_tex(base_name + "_diff.jpg")
	var nor: Texture2D = _load_tex(base_name + "_nor.png")
	var rgh: Texture2D = _load_tex(base_name + "_rough.jpg")
	if alb != null:
		mat.albedo_texture = alb
		# Tinte multiplicativo: si no es blanco, mezcla con el color base
		if tint != Color.WHITE:
			mat.albedo_color = tint
			mat.vertex_color_use_as_albedo = false
			# Para tintar sin perder detalle, se usa albedo_color como multiplicador (Godot lo hace)
	else:
		mat.albedo_color = tint
	if nor != null:
		mat.normal_texture = nor
		mat.normal_enabled = true
		mat.normal_scale = 1.0
	if rgh != null:
		mat.roughness_texture = rgh
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.roughness = rough_mult
	mat.metallic = metallic
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Escala UV vía triplanar no disponible en StandardMaterial por-prop;
	# se usa uv1_scale
	mat.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	mat.uv1_triplanar = true
	_cache["mat_" + key] = mat
	return mat


static func bark_willow() -> StandardMaterial3D:
	return pbr("bark_willow", Color(0.92, 0.88, 0.80), 1.6, 1.0)


static func bark_brown() -> StandardMaterial3D:
	return pbr("bark_brown", Color.WHITE, 1.6, 1.0)


static func bark_platanus() -> StandardMaterial3D:
	return pbr("bark_platanus", Color.WHITE, 1.6, 1.0)


static func bamboo() -> StandardMaterial3D:
	return pbr("bamboo_wall", Color(0.85, 1.0, 0.78), 2.0, 0.8)


static func wood_planks() -> StandardMaterial3D:
	return pbr("wood", Color.WHITE, 1.4, 1.0)


static func stone_wall() -> StandardMaterial3D:
	return pbr("rock_wall", Color.WHITE, 1.2, 1.0)


static func plaster_worn() -> StandardMaterial3D:
	return pbr("worn_plaster", Color(0.98, 0.95, 0.88), 1.2, 1.0)


static func cobble() -> StandardMaterial3D:
	return pbr("cobble", Color.WHITE, 1.5, 1.0)


static func rock_solid() -> StandardMaterial3D:
	return pbr("rock", Color.WHITE, 1.3, 1.0)


static func mossy_rock() -> StandardMaterial3D:
	return pbr("mossy_rock", Color.WHITE, 1.3, 1.0)


static func linen(tint: Color) -> StandardMaterial3D:
	return pbr("linen", tint, 3.0, 1.0)


static func cotton(tint: Color) -> StandardMaterial3D:
	return pbr("cotton", tint, 3.0, 1.0)


static func denim(tint: Color) -> StandardMaterial3D:
	return pbr("denim", tint, 3.0, 1.0)


static func wool(tint: Color) -> StandardMaterial3D:
	return pbr("wool", tint, 3.0, 1.0)


static func leather(tint: Color) -> StandardMaterial3D:
	# leather_diff no se bajó (404 en esa ruta); se texturiza con normal+rough y color sólido
	return pbr("leather", tint, 2.0, 0.9)


## Material de hoja translúcida (backlight del sol a través del follaje).
static func leaf_material(tint: Color, rough: float = 0.75) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = rough
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Godot 4: SSS translúcido aproxima hojas con sol detrás
	mat.backlight_enabled = true
	mat.backlight = tint.darkened(0.35)
	return mat


static func clear_cache() -> void:
	_cache.clear()
