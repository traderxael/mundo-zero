class_name WorldBuilder
extends Node3D

## Construye el continente de Tianheng por código:
## terreno continuo con 4 biomas, props, pueblo, mina, ruinas y lago.
## Todo se genera en _ready() con semilla fija para gameplay consistente.

const WORLD_SIZE: float = 240.0
const HALF: float = 120.0
const RES: int = 120

const VILLAGE_POS: Vector3 = Vector3(-55, 0, 55)
const FOREST_CENTER: Vector3 = Vector3(35, 0, 45)
const MINE_POS: Vector3 = Vector3(-70, 0, -55)
const RUINS_POS: Vector3 = Vector3(25, 0, -45)
const LAKE_CENTER: Vector3 = Vector3(70, 0, -75)
# Biomas nuevos estilo isekai/fantasía
const MUSHROOM_POS: Vector3 = Vector3(72, 0, 72)
const DESERT_POS: Vector3 = Vector3(-72, 0, 78)
const VOLCANO_POS: Vector3 = Vector3(78, 0, -78)

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var heightmap: PackedFloat32Array = PackedFloat32Array()
var _village_spots: Array[Vector3] = []
var mats: Dictionary = {}


func _ready() -> void:
	_rng.seed = 20240
	add_to_group("world")
	_create_materials()
	_generate_heightmap()
	_build_terrain()
	_build_grass()
	_build_water()
	_build_village()
	_build_forest()
	_build_mine()
	_build_ruins_and_lake()
	_build_new_biomes()
	_scatter_nature()
	_build_sky_and_lights()
	_spawn_entities()


func get_height(x: float, z: float) -> float:
	var gx: float = clampf((x + HALF) / WORLD_SIZE * float(RES - 1), 0.0, float(RES - 1))
	var gz: float = clampf((z + HALF) / WORLD_SIZE * float(RES - 1), 0.0, float(RES - 1))
	var ix: int = int(gx)
	var iz: int = int(gz)
	var fx: float = gx - float(ix)
	var fz: float = gz - float(iz)
	var ix1: int = mini(ix + 1, RES - 1)
	var iz1: int = mini(iz + 1, RES - 1)
	var h00: float = heightmap[iz * RES + ix]
	var h10: float = heightmap[iz * RES + ix1]
	var h01: float = heightmap[iz1 * RES + ix]
	var h11: float = heightmap[iz1 * RES + ix1]
	return lerpf(lerpf(h00, h10, fx), lerpf(h01, h11, fx), fz)


func ground_pos(x: float, z: float) -> Vector3:
	return Vector3(x, get_height(x, z), z)


func _dist2d(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return sqrt(dx * dx + dz * dz)


func _raw_height(x: float, z: float) -> float:
	var h: float = 0.0
	var p: Vector2 = Vector2(x, z)
	var scale_big: Vector2 = p * 0.012
	var scale_med: Vector2 = p * 0.045
	var scale_small: Vector2 = p * 0.13
	h += 2.0 * sin(scale_big.x * 1.7 + scale_big.y * 0.9)
	h += 1.2 * sin(scale_big.y * 2.3 - scale_big.x * 0.6)
	h += 0.7 * sin(scale_med.x * 1.3 + 2.0) * cos(scale_med.y * 1.1)
	h += 0.35 * sin(scale_small.x + scale_small.y * 1.7)
	# Montañas de Hierro: elevación extra al oeste
	var mountain_factor: float = smoothstep(20.0, -60.0, x) * smoothstep(30.0, -90.0, z)
	h += mountain_factor * (10.0 + 4.0 * sin(x * 0.08) * cos(z * 0.06))
	var peak_factor: float = smoothstep(55.0, 10.0, _dist2d(p3(x, z), MINE_POS))
	h += peak_factor * 5.0
	# Picos nevados extremos al suroeste
	var far_peak: float = smoothstep(60.0, 15.0, _dist2d(p3(x, z), Vector3(-105, 0, -95)))
	h += far_peak * 9.0
	# Lago: depresión suave
	var lake_d: float = _dist2d(p3(x, z), LAKE_CENTER)
	h += smoothstep(38.0, 10.0, lake_d) * -2.6
	# Aplanar el pueblo
	var village_d: float = _dist2d(p3(x, z), VILLAGE_POS)
	var flat_v: float = smoothstep(28.0, 12.0, village_d)
	h = lerpf(h, 0.6, flat_v)
	# Aplanar claro élfico
	var elf_d: float = _dist2d(p3(x, z), Vector3(30, 0, 55))
	h = lerpf(h, 0.8, smoothstep(26.0, 10.0, elf_d) * 0.9)
	# Aplanar entrada mina
	h = lerpf(h, 1.2, smoothstep(24.0, 10.0, _dist2d(p3(x, z), MINE_POS)) * 0.85)
	# Aplanar ruinas
	h = lerpf(h, 0.9, smoothstep(26.0, 11.0, _dist2d(p3(x, z), RUINS_POS)) * 0.85)
	# --- Valle de Setas Luminosas: colina suave hundida y húmeda ---
	var mush_d: float = _dist2d(p3(x, z), MUSHROOM_POS)
	h += smoothstep(40.0, 12.0, mush_d) * -1.1
	h = lerpf(h, 0.7, smoothstep(26.0, 10.0, mush_d) * 0.8)
	# --- Desierto de Cristal: dunas ondulantes bajas ---
	var des_d: float = _dist2d(p3(x, z), DESERT_POS)
	var dune_w: float = smoothstep(46.0, 18.0, des_d)
	h += dune_w * (1.6 * sin(x * 0.09 + 1.3) * cos(z * 0.07) + 0.8 * sin((x + z) * 0.05))
	h = lerpf(h, 1.0 + 1.2 * sin(x * 0.06) * cos(z * 0.05), dune_w * 0.55)
	# --- Caldera Volcánica: cono con cráter ---
	var volc_d: float = _dist2d(p3(x, z), VOLCANO_POS)
	var cone: float = smoothstep(52.0, 8.0, volc_d)
	h += cone * 11.0
	# Cráter central hundido (donde va la lava)
	h -= smoothstep(16.0, 4.0, volc_d) * 5.5
	# Borde del mundo: subir muros naturales
	var edge: float = maxf(absf(x), absf(z))
	h += smoothstep(98.0, 118.0, edge) * 14.0
	return h


func p3(x: float, z: float) -> Vector3:
	return Vector3(x, 0, z)


func _generate_heightmap() -> void:
	heightmap.resize(RES * RES)
	for iz: int in RES:
		for ix: int in RES:
			var x: float = -HALF + float(ix) / float(RES - 1) * WORLD_SIZE
			var z: float = -HALF + float(iz) / float(RES - 1) * WORLD_SIZE
			heightmap[iz * RES + ix] = _raw_height(x, z)


func _create_materials() -> void:
	mats["grass"] = _mat(Color(0.36, 0.62, 0.28), 0.95)
	mats["grass_dark"] = _mat(Color(0.24, 0.48, 0.22), 0.95)
	mats["forest_floor"] = _mat(Color(0.22, 0.42, 0.20), 0.95)
	mats["rock"] = _mat(Color(0.45, 0.44, 0.46), 0.95)
	mats["rock_dark"] = _mat(Color(0.32, 0.32, 0.35), 0.95)
	mats["snow"] = _mat(Color(0.94, 0.96, 1.0), 0.85)
	mats["sand"] = _mat(Color(0.82, 0.74, 0.52), 0.95)
	mats["dirt_path"] = _mat(Color(0.55, 0.42, 0.28), 0.95)
	mats["wood"] = _mat(Color(0.50, 0.36, 0.22), 0.85)
	mats["wood_dark"] = _mat(Color(0.36, 0.24, 0.15), 0.9)
	mats["bamboo"] = _mat(Color(0.55, 0.75, 0.35), 0.8)
	mats["bamboo_dark"] = _mat(Color(0.35, 0.58, 0.25), 0.85)
	mats["leaf_green"] = _mat(Color(0.28, 0.58, 0.24), 0.9)
	mats["leaf_dark"] = _mat(Color(0.18, 0.40, 0.18), 0.9)
	mats["maple"] = _mat(Color(0.78, 0.32, 0.16), 0.9)
	mats["pine"] = _mat(Color(0.16, 0.38, 0.24), 0.9)
	mats["stone_wall"] = _mat(Color(0.58, 0.56, 0.52), 0.9)
	mats["roof_tile"] = _mat(Color(0.22, 0.34, 0.42), 0.7)
	mats["roof_red"] = _mat(Color(0.62, 0.20, 0.14), 0.75)
	mats["crystal"] = _mat(Color(0.45, 0.90, 1.0), 0.15, 0.1, 1.6)
	mats["crystal_purple"] = _mat(Color(0.72, 0.52, 1.0), 0.15, 0.1, 1.8)
	mats["gold_trim"] = _mat(Color(0.88, 0.70, 0.28), 0.35, 0.6)
	mats["marble"] = _mat(Color(0.82, 0.82, 0.80), 0.6)


func _mat(color: Color, rough: float = 0.9, metal: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metal
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	return mat


func _make_terrain_shader_material() -> ShaderMaterial:
	var tex_dir: String = "res://assets/textures/"
	var sm: ShaderMaterial = ShaderMaterial.new()
	var shader: Shader = load("res://shaders/terrain.gdshader") as Shader
	sm.shader = shader
	var sets: Dictionary = {
		"grass_a": "grass_a",
		"grass_b": "grass_b",
		"forest_floor": "forest_floor",
		"forest_leaves": "forest_leaves",
		"rock": "rock",
		"rock_wall": "rock_wall",
		"snow": "snow",
		"sand": "sand",
		"dirt_path": "dirt_path",
		"mushroom_ground": "mushroom_ground",
		"desert_sand": "desert_sand",
		"volc_rock": "volc_rock",
	}
	for key: String in sets.keys():
		var base: String = sets[key]
		var diff: Texture2D = load(tex_dir + base + "_diff.jpg") as Texture2D
		var norm: Texture2D = load(tex_dir + base + "_nor.png") as Texture2D
		var rough: Texture2D = load(tex_dir + base + "_rough.jpg") as Texture2D
		if diff != null:
			sm.set_shader_parameter("tex_" + key, diff)
		if norm != null:
			sm.set_shader_parameter("tex_" + key + "_nor", norm)
		if rough != null:
			sm.set_shader_parameter("tex_" + key + "_rough", rough)
	sm.set_shader_parameter("village_pos", VILLAGE_POS)
	sm.set_shader_parameter("forest_pos", FOREST_CENTER)
	sm.set_shader_parameter("mine_pos", MINE_POS)
	sm.set_shader_parameter("lake_pos", LAKE_CENTER)
	sm.set_shader_parameter("ruins_pos", RUINS_POS)
	sm.set_shader_parameter("mushroom_pos", MUSHROOM_POS)
	sm.set_shader_parameter("desert_pos", DESERT_POS)
	sm.set_shader_parameter("volcano_pos", VOLCANO_POS)
	return sm


func _terrain_path_mask(p: Vector3) -> float:
	# Canal R del vertex color: 1 sobre el camino de tierra, 0 fuera.
	# Misma red de segmentos que _path_distance.
	var d: float = _path_distance(p)
	if d < 2.2:
		return 1.0
	if d > 5.0:
		return 0.0
	return smoothstep(5.0, 2.2, d)


func _build_terrain() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz: int in RES - 1:
		for ix: int in RES - 1:
			var x0: float = -HALF + float(ix) / float(RES - 1) * WORLD_SIZE
			var x1: float = -HALF + float(ix + 1) / float(RES - 1) * WORLD_SIZE
			var z0: float = -HALF + float(iz) / float(RES - 1) * WORLD_SIZE
			var z1: float = -HALF + float(iz + 1) / float(RES - 1) * WORLD_SIZE
			var p00: Vector3 = Vector3(x0, heightmap[iz * RES + ix], z0)
			var p10: Vector3 = Vector3(x1, heightmap[iz * RES + ix + 1], z0)
			var p01: Vector3 = Vector3(x0, heightmap[(iz + 1) * RES + ix], z1)
			var p11: Vector3 = Vector3(x1, heightmap[(iz + 1) * RES + ix + 1], z1)
			# Vertex color R = máscara de camino (el shader la lee como COLOR.r)
			var c00: Color = Color(_terrain_path_mask(p00), 0, 0)
			var c10: Color = Color(_terrain_path_mask(p10), 0, 0)
			var c01: Color = Color(_terrain_path_mask(p01), 0, 0)
			var c11: Color = Color(_terrain_path_mask(p11), 0, 0)
			_add_tri(st, p00, p11, p10, c00, c11, c10)
			_add_tri(st, p00, p01, p11, c00, c01, c11)
	st.generate_normals()
	var mesh: ArrayMesh = st.commit()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = mesh
	mi.material_override = _make_terrain_shader_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	# Colisión
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape: HeightMapShape3D = HeightMapShape3D.new()
	var data: PackedFloat32Array = PackedFloat32Array()
	data.resize(RES * RES)
	for i: int in RES * RES:
		data[i] = heightmap[i]
	shape.map_width = RES
	shape.map_depth = RES
	shape.map_data = data
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	var cell: float = WORLD_SIZE / float(RES - 1)
	# La forma se centra en el origen (mundo -120..120). X/Z comparten escala;
	# Y se pre-escala inverso para que las alturas queden literales (docs HeightMapShape3D).
	col.scale = Vector3(cell, 1.0, cell)
	body.add_child(col)
	add_child(body)
	# Guardar referencia para corrección de escala si hace falta
	_terrain_shape = shape
	_terrain_col = col
	_terrain_body = body


var _terrain_shape: HeightMapShape3D
var _terrain_col: CollisionShape3D
var _terrain_body: StaticBody3D


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


func _terrain_color(p: Vector3) -> Color:
	var h: float = p.y
	var lake_d: float = _dist2d(p, LAKE_CENTER)
	var village_d: float = _dist2d(p, VILLAGE_POS)
	var forest_d: float = _dist2d(p, FOREST_CENTER)
	var mountain_d: float = _dist2d(p, MINE_POS)
	var base: Color
	if h > 11.0:
		base = Color(0.93, 0.95, 1.0)
	elif h > 7.0:
		base = lerpf_color(Color(0.48, 0.47, 0.50), Color(0.93, 0.95, 1.0), clampf((h - 7.0) / 4.0, 0.0, 1.0))
	elif mountain_d < 55.0 or h > 4.5:
		base = Color(0.46, 0.45, 0.47)
	else:
		base = Color(0.38, 0.63, 0.29)
	# Bosque más oscuro
	if forest_d < 45.0 and h <= 7.0:
		base = base.lerp(Color(0.22, 0.44, 0.20), 0.55)
	# Arena cerca del agua / lago
	if lake_d < 30.0:
		base = base.lerp(Color(0.80, 0.72, 0.50), smoothstep(30.0, 16.0, lake_d) * 0.85)
	if h < 0.4 and lake_d < 40.0:
		base = base.lerp(Color(0.76, 0.68, 0.48), 0.7)
	# Camino de tierra del pueblo (franja suave)
	var path_d: float = _path_distance(p)
	if path_d < 4.5:
		base = base.lerp(Color(0.58, 0.45, 0.30), smoothstep(4.5, 1.5, path_d) * 0.9)
	# Variación por ruido para romper bandas
	var n: float = sin(p.x * 0.9) * sin(p.z * 0.8) * 0.5 + sin(p.x * 0.23 + p.z * 0.31) * 0.5
	base = base.lerp(base.darkened(0.12), clampf(0.5 + n * 0.5, 0.0, 1.0) * 0.35)
	return base


func lerpf_color(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, clampf(t, 0.0, 1.0))


func _path_distance(p: Vector3) -> float:
	# Distancia a la red de caminos entre puntos clave (aprox. segmentos)
	var pts: Array[Vector3] = [
		VILLAGE_POS,
		Vector3(-10, 0, 30),
		Vector3(30, 0, 55),
		Vector3(35, 0, 45),
		Vector3(-30, 0, -20),
		MINE_POS,
		Vector3(0, 0, -25),
		RUINS_POS,
		LAKE_CENTER,
	]
	# Ramas a los biomas nuevos (cada par es un segmento independiente)
	var branches: Array = [
		[Vector3(35, 0, 45), MUSHROOM_POS],
		[VILLAGE_POS, DESERT_POS],
		[LAKE_CENTER, VOLCANO_POS],
		[RUINS_POS, VOLCANO_POS],
		[Vector3(30, 0, 55), DESERT_POS],
	]
	var best: float = 9999.0
	var pp: Vector2 = Vector2(p.x, p.z)
	for i: int in pts.size() - 1:
		best = minf(best, _seg_dist(pp, Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z)))
	for br: Array in branches:
		var ba: Vector3 = br[0] as Vector3
		var bb: Vector3 = br[1] as Vector3
		best = minf(best, _seg_dist(pp, Vector2(ba.x, ba.z), Vector2(bb.x, bb.z)))
	return best


func _seg_dist(pp: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var t: float = clampf((pp - a).dot(ab) / maxf(0.001, ab.length_squared()), 0.0, 1.0)
	var closest: Vector2 = a + ab * t
	return pp.distance_to(closest)


func _build_water() -> void:
	# Agua física: superficie casi espejo con refl. del cielo (Fresnel por defecto en Godot),
	# profundidad pintada y specular del sol. Se anima por shader simple en _process del nodo.
	var water_mat: StandardMaterial3D = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.22, 0.48, 0.62, 0.88)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.06
	water_mat.metallic = 0.0
	water_mat.clearcoat_enabled = true
	water_mat.clearcoat = 1.0
	water_mat.clearcoat_roughness = 0.08
	water_mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	# Refracción aproximada con profundidad (depth prepass) si está disponible
	water_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	var lake_pos: Vector3 = ground_pos(LAKE_CENTER.x, LAKE_CENTER.z)
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 24.0
	mesh.bottom_radius = 24.0
	mesh.height = 0.4
	mesh.radial_segments = 36
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Lago"
	mi.mesh = mesh
	mi.material_override = water_mat
	mi.position = Vector3(LAKE_CENTER.x, lake_pos.y + 1.55, LAKE_CENTER.z)
	add_child(mi)
	# Zona de detección "llegar al lago" (misión secundaria)
	var area: Area3D = Area3D.new()
	area.name = "LakeZone"
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = Vector3(LAKE_CENTER.x, lake_pos.y + 1.5, LAKE_CENTER.z)
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = 20.0
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	area.add_child(col)
	add_child(area)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			var qm: Node = get_tree().root.get_node_or_null("QuestManager")
			if qm != null:
				qm.call("report_progress", "reach", "lago_zona", 1)
	)


func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_box(size, pos, mat)
	parent.add_child(mi)
	return mi


func _cyl(parent: Node, tr: float, br: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_cylinder(tr, br, h, pos, mat)
	parent.add_child(mi)
	return mi


func _sph(parent: Node, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_sphere(r, pos, mat)
	parent.add_child(mi)
	return mi


func _static_with_box(parent: Node, size: Vector3, pos: Vector3, mat: Material, with_collision: bool = true) -> MeshInstance3D:
	var holder: Node3D = Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	var mi: MeshInstance3D = _box(holder, size, Vector3.ZERO, mat)
	if with_collision:
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		var col: CollisionShape3D = CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		holder.add_child(body)
	return mi


func _make_collision_cylinder(parent: Node, radius: float, height: float, pos: Vector3) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	col.position = pos
	body.add_child(col)
	parent.add_child(body)


func _make_pine(pos: Vector3, s: float) -> Node3D:
	var tree: Node3D = Node3D.new()
	tree.position = pos
	tree.scale = Vector3.ONE * s
	tree.rotation.y = _rng.randf() * TAU
	tree.rotation.z = _rng.randf_range(-0.03, 0.03)
	add_child(tree)
	var bark: Material = MaterialsRealistic.bark_brown()
	var needle_mat: Material = MaterialsRealistic.leaf_material(Color(0.13, 0.32, 0.16), 0.85)
	# Tronco realista con ligera curva y raíces
	var trunk: MeshInstance3D = _cyl(tree, 0.11, 0.24, 2.4, Vector3(0, 1.2, 0), bark)
	_make_collision_cylinder(tree, 0.30, 2.2, Vector3(0, 1.1, 0))
	for ri: int in 4:
		var rang: float = float(ri) * TAU / 4.0 + _rng.randf_range(-0.2, 0.2)
		var root_m: MeshInstance3D = _box(tree, Vector3(0.16, 0.35, 0.55), Vector3(cos(rang) * 0.28, 0.14, sin(rang) * 0.28), bark)
		root_m.rotation.y = -rang
	# Copa cónica por niveles con ramas laterales cortas
	var levels: int = 5
	for i: int in levels:
		var t: float = float(i) / float(levels - 1)
		var r: float = lerpf(1.85, 0.35, t)
		var y: float = 2.1 + float(i) * 0.85
		var cone: MeshInstance3D = _cyl(tree, 0.02, r, 1.35, Vector3(0, y, 0), needle_mat)
		cone.rotation.y = _rng.randf() * TAU
		# Ramas: palitos que sobresalen en la base de cada nivel
		for b: int in 4:
			var bang: float = float(b) * TAU / 4.0 + _rng.randf_range(-0.3, 0.3) + float(i)
			var br: MeshInstance3D = _cyl(tree, 0.015, 0.035, r * 0.85, Vector3(cos(bang) * r * 0.45, y - 0.25, sin(bang) * r * 0.45), bark)
			br.rotation_degrees = Vector3(sin(bang) * 55.0, 0, cos(bang) * -55.0)
	trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return tree


func _make_bamboo_cluster(pos: Vector3, s: float) -> Node3D:
	var cluster: Node3D = Node3D.new()
	cluster.position = pos
	cluster.scale = Vector3.ONE * s
	cluster.rotation.y = _rng.randf() * TAU
	add_child(cluster)
	var bamboo_mat: Material = MaterialsRealistic.bamboo()
	var node_mat: Material = _mat(Color(0.62, 0.72, 0.38), 0.75)
	var leaf_mat: Material = MaterialsRealistic.leaf_material(Color(0.28, 0.58, 0.22), 0.7)
	for i: int in 7:
		var off: Vector3 = Vector3(_rng.randf_range(-0.55, 0.55), 0, _rng.randf_range(-0.55, 0.55))
		var hgt: float = _rng.randf_range(3.4, 5.2)
		var lean_x: float = _rng.randf_range(-3.0, 3.0)
		var lean_z: float = _rng.randf_range(-3.0, 3.0)
		var stalk: Node3D = Node3D.new()
		stalk.position = off
		stalk.rotation_degrees = Vector3(lean_x, 0, lean_z)
		cluster.add_child(stalk)
		# Caña segmentada con nudos (anillos cada ~0.7 m)
		var segs: int = int(hgt / 0.7)
		for sg: int in segs:
			var seg_h: float = 0.7
			var seg_y: float = float(sg) * seg_h + seg_h * 0.5
			_cyl(stalk, 0.045, 0.055, seg_h, Vector3(0, seg_y, 0), bamboo_mat)
			_cyl(stalk, 0.065, 0.065, 0.06, Vector3(0, float(sg) * seg_h, 0), node_mat)
		# Hojas lanceoladas en el tercio superior
		for j: int in 5:
			var ly: float = hgt * lerpf(0.62, 1.0, float(j) / 4.0)
			var lang: float = _rng.randf() * TAU
			var leaf: MeshInstance3D = _box(stalk, Vector3(0.09, 0.55, 0.02), Vector3(cos(lang) * 0.22, ly, sin(lang) * 0.22), leaf_mat)
			leaf.rotation_degrees = Vector3(_rng.randf_range(35, 60), rad_to_deg(lang), _rng.randf_range(-25, 25))
	_make_collision_cylinder(cluster, 0.5, 2.4, Vector3(0, 1.2, 0))
	return cluster


func _make_maple(pos: Vector3, s: float) -> Node3D:
	var tree: Node3D = Node3D.new()
	tree.position = pos
	tree.scale = Vector3.ONE * s
	tree.rotation.y = _rng.randf() * TAU
	add_child(tree)
	var bark: Material = MaterialsRealistic.bark_platanus()
	var red_mat: Material = MaterialsRealistic.leaf_material(Color(0.72, 0.26, 0.12), 0.8)
	var green_mat: Material = MaterialsRealistic.leaf_material(Color(0.30, 0.52, 0.20), 0.8)
	# Tronco con rama principal inclinada
	var trunk: MeshInstance3D = _cyl(tree, 0.14, 0.28, 2.1, Vector3(0, 1.05, 0), bark)
	trunk.rotation_degrees = Vector3(0, 0, _rng.randf_range(-6, 6))
	_make_collision_cylinder(tree, 0.34, 2.3, Vector3(0, 1.15, 0))
	# Ramas gruesas desde la copa
	for bi: int in 4:
		var bang2: float = float(bi) * TAU / 4.0 + 0.4
		var br2: MeshInstance3D = _cyl(tree, 0.04, 0.09, 1.3, Vector3(cos(bang2) * 0.55, 2.35, sin(bang2) * 0.55), bark)
		br2.rotation_degrees = Vector3(sin(bang2) * 42.0, 0, cos(bang2) * -42.0)
	# Copa: masas de follaje irregulares con translucidez (backlight)
	var blobs: Array = [
		[Vector3(0, 3.15, 0), 1.55, red_mat],
		[Vector3(0.95, 2.75, 0.35), 1.15, red_mat],
		[Vector3(-0.9, 2.85, -0.3), 1.1, green_mat],
		[Vector3(0.3, 2.6, -0.85), 0.95, red_mat],
		[Vector3(-0.35, 3.45, 0.55), 0.9, green_mat],
	]
	for bdata: Array in blobs:
		var blob: MeshInstance3D = _sph(tree, float(bdata[1]), bdata[0] as Vector3, bdata[2] as Material)
		blob.scale = Vector3(1.0, _rng.randf_range(0.75, 0.9), 1.0)
		blob.rotation.y = _rng.randf() * TAU
	return tree


func _make_rock(pos: Vector3, s: float, snow_topped: bool = false) -> Node3D:
	var rock: Node3D = Node3D.new()
	rock.position = pos
	rock.scale = Vector3.ONE * s
	rock.rotation.y = _rng.randf() * TAU
	rock.rotation.x = _rng.randf_range(-0.12, 0.12)
	add_child(rock)
	var rock_mat: Material = MaterialsRealistic.mossy_rock() if _rng.randf() < 0.5 else MaterialsRealistic.rock_solid()
	var main: MeshInstance3D = _sph(rock, 1.0, Vector3(0, 0.5, 0), rock_mat)
	main.scale = Vector3(_rng.randf_range(1.05, 1.35), _rng.randf_range(0.75, 0.95), _rng.randf_range(0.9, 1.15))
	var sec: MeshInstance3D = _sph(rock, 0.62, Vector3(_rng.randf_range(0.5, 0.8), 0.3, _rng.randf_range(0.2, 0.5)), rock_mat)
	sec.scale = Vector3(1.1, 0.8, 1.0)
	if snow_topped:
		var cap: MeshInstance3D = _sph(rock, 0.72, Vector3(0, 0.95, 0), MaterialsRealistic.pbr("snow", Color.WHITE, 1.0, 0.9))
		cap.scale = Vector3(1.15, 0.45, 1.05)
	_make_collision_cylinder(rock, 0.95 * s, 1.5 * s, Vector3(0, 0.75 * s, 0))
	return rock


func _make_house(pos: Vector3, rot_y: float, s: float, roof_mat: Material) -> Node3D:
	var house: Node3D = Node3D.new()
	house.position = pos
	house.rotation.y = rot_y
	house.scale = Vector3.ONE * s
	add_child(house)
	var w: float = 5.2
	var d: float = 4.2
	var hwall: float = 2.7
	_box(house, Vector3(w, hwall, d), Vector3(0, hwall * 0.5, 0), MaterialsRealistic.plaster_worn())
	# Zócalo de piedra real
	_box(house, Vector3(w + 0.15, 0.55, d + 0.15), Vector3(0, 0.28, 0), MaterialsRealistic.stone_wall())
	# Techo a dos aguas con aleros curvos (simple: prisma + bordes)
	var roof: Node3D = Node3D.new()
	roof.position = Vector3(0, hwall, 0)
	house.add_child(roof)
	var slope_l: MeshInstance3D = _box(roof, Vector3(w + 1.2, 0.14, 2.9), Vector3(0, 0.75, -1.28), roof_mat)
	slope_l.rotation_degrees = Vector3(-32, 0, 0)
	var slope_r: MeshInstance3D = _box(roof, Vector3(w + 1.2, 0.14, 2.9), Vector3(0, 0.75, 1.28), roof_mat)
	slope_r.rotation_degrees = Vector3(32, 0, 0)
	_box(roof, Vector3(w + 0.9, 0.20, 0.35), Vector3(0, 1.55, 0), mats["wood_dark"])
	# Puerta y ventanas
	_box(house, Vector3(1.0, 1.9, 0.10), Vector3(0, 0.95, d * 0.5 + 0.03), mats["wood_dark"])
	for sx: float in [-1.5, 1.5]:
		_box(house, Vector3(0.85, 0.85, 0.08), Vector3(sx, 1.6, d * 0.5 + 0.03), mats["wood_dark"])
	# Pilares rojos estilo templo
	for sx2: float in [-2.3, 2.3]:
		_cyl(house, 0.13, 0.15, hwall, Vector3(sx2, hwall * 0.5, d * 0.5 + 0.10), mats["roof_red"])
	# Colisión
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(w, hwall + 1.2, d)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, (hwall + 1.2) * 0.5, 0)
	body.add_child(col)
	house.add_child(body)
	return house


func _make_lantern(pos: Vector3) -> Node3D:
	var lamp: Node3D = Node3D.new()
	lamp.position = pos
	add_child(lamp)
	_cyl(lamp, 0.07, 0.10, 1.7, Vector3(0, 0.85, 0), mats["wood_dark"])
	var glow_mat: Material = _mat(Color(1.0, 0.80, 0.42), 0.4, 0.0, 1.8)
	_box(lamp, Vector3(0.34, 0.42, 0.34), Vector3(0, 1.85, 0), glow_mat)
	_box(lamp, Vector3(0.46, 0.08, 0.46), Vector3(0, 2.10, 0), mats["roof_red"])
	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0, 1.85, 0)
	light.light_color = Color(1.0, 0.78, 0.42)
	light.light_energy = 1.1
	light.omni_range = 7.0
	light.shadow_enabled = false
	lamp.add_child(light)
	_make_collision_cylinder(lamp, 0.18, 1.8, Vector3(0, 0.9, 0))
	return lamp


func _make_crystal_cluster(pos: Vector3, scale_f: float, purple: bool) -> Node3D:
	var cluster: Node3D = Node3D.new()
	cluster.position = pos
	cluster.scale = Vector3.ONE * scale_f
	add_child(cluster)
	var mat: Material = mats["crystal_purple"] if purple else mats["crystal"]
	for i: int in 3:
		var crys: MeshInstance3D = _cyl(cluster, 0.001, 0.22 - float(i) * 0.04, 1.1 - float(i) * 0.18, Vector3(float(i - 1) * 0.32, 0.45, float(i % 2) * 0.2 - 0.1), mat)
		crys.rotation_degrees = Vector3(float(i - 1) * 8.0, 0, float(i - 1) * -14.0)
	_make_collision_cylinder(cluster, 0.55 * scale_f, 1.0 * scale_f, Vector3(0, 0.5 * scale_f, 0))
	return cluster


## Pasto instanciado por GPU: Miles de briznas con viento (vertex shader),
## distribuidas donde hay pasto real (no en caminos, agua ni roca).
func _build_grass() -> void:
	var grass_mesh: ArrayMesh = _make_grass_blades_mesh()
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = "GrassField"
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = grass_mesh

	var positions: Array[Vector3] = []
	var attempts: int = 0
	while positions.size() < 9000 and attempts < 60000:
		attempts += 1
		var x: float = _rng.randf_range(-112, 112)
		var z: float = _rng.randf_range(-112, 112)
		var h: float = get_height(x, z)
		if h > 6.5 or h < -0.5:
			continue
		var p: Vector3 = Vector3(x, 0, z)
		if _dist2d(p, LAKE_CENTER) < 25.0:
			continue
		if _path_distance(p) < 3.4:
			continue
		if _dist2d(p, VILLAGE_POS) < 13.0:
			continue
		if _dist2d(p, RUINS_POS) < 13.0:
			continue
		if _dist2d(p, MINE_POS) < 12.0:
			continue
		positions.append(Vector3(x, h - 0.03, z))

	mm.instance_count = positions.size()
	for i: int in positions.size():
		var base: Vector3 = positions[i]
		var s: float = _rng.randf_range(0.75, 1.45)
		var rot_y: float = _rng.randf() * TAU
		var basis_rot: Basis = Basis(Vector3.UP, rot_y).scaled(Vector3(s, s * _rng.randf_range(0.85, 1.25), s))
		mm.set_instance_transform(i, Transform3D(basis_rot, base))
		# Color por instancia: verde variado por bioma (bosque más oscuro)
		var gcol: Color = Color(0.30, 0.52, 0.20)
		if _dist2d(base, FOREST_CENTER) < 48.0:
			gcol = Color(0.20, 0.42, 0.16)
		elif base.y > 3.5:
			gcol = Color(0.38, 0.48, 0.22)
		gcol = gcol.lerp(Color(0.55, 0.62, 0.28), _rng.randf() * 0.45)
		mm.set_instance_color(i, gcol)

	mi.multimesh = mm
	# Material de pasto con viento por shader (hojas dobladas en vertex)
	var gmat: ShaderMaterial = ShaderMaterial.new()
	gmat.shader = load("res://shaders/grass.gdshader") as Shader
	mi.material_override = gmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _make_grass_blades_mesh() -> ArrayMesh:
	# Cada briznas: 2 triángulos curvados (quad inclinado) + cruz para volumen.
	# UV.y = 0 en base, 1 en punta (para viento y gradiente de color).
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades: int = 3
	for b: int in blades:
		var ang: float = float(b) * TAU / float(blades)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var wdt: float = 0.045
		var hgt: float = 0.55
		var lean: float = 0.22
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var v0: Vector3 = Vector3(perp.x * -wdt, 0, perp.y * -wdt)
		var v1: Vector3 = Vector3(perp.x * wdt, 0, perp.y * wdt)
		var vm0: Vector3 = Vector3(perp.x * -wdt * 0.7 + dir.x * lean * 0.4, hgt * 0.55, perp.y * -wdt * 0.7 + dir.y * lean * 0.4)
		var vm1: Vector3 = Vector3(perp.x * wdt * 0.7 + dir.x * lean * 0.4, hgt * 0.55, perp.y * wdt * 0.7 + dir.y * lean * 0.4)
		var vt: Vector3 = Vector3(dir.x * lean, hgt, dir.y * lean)
		# base quad -> mid -> tip (dos triángulos por tramo)
		_add_grass_vert(st, v0, Vector2(0, 0))
		_add_grass_vert(st, v1, Vector2(1, 0))
		_add_grass_vert(st, vm0, Vector2(0, 0.55))
		_add_grass_vert(st, v1, Vector2(1, 0))
		_add_grass_vert(st, vm1, Vector2(1, 0.55))
		_add_grass_vert(st, vm0, Vector2(0, 0.55))
		_add_grass_vert(st, vm0, Vector2(0, 0.55))
		_add_grass_vert(st, vm1, Vector2(1, 0.55))
		_add_grass_vert(st, vt, Vector2(0.5, 1.0))
	return st.commit()


func _add_grass_vert(st: SurfaceTool, v: Vector3, uv: Vector2) -> void:
	st.set_uv(uv)
	st.set_normal(Vector3.UP)
	st.add_vertex(v)


func _build_village() -> void:
	var center: Vector3 = ground_pos(VILLAGE_POS.x, VILLAGE_POS.z)
	# Plaza
	var plaza_mesh: CylinderMesh = CylinderMesh.new()
	plaza_mesh.top_radius = 11.0
	plaza_mesh.bottom_radius = 11.5
	plaza_mesh.height = 0.18
	plaza_mesh.radial_segments = 28
	var plaza: MeshInstance3D = MeshInstance3D.new()
	plaza.mesh = plaza_mesh
	plaza.material_override = mats["stone_wall"]
	plaza.position = center + Vector3(0, 0.12, 0)
	add_child(plaza)
	# Casas alrededor
	var house_data: Array = [
		[Vector3(-11, 0, -8), 0.5, 1.0],
		[Vector3(10, 0, -9), -0.4, 1.05],
		[Vector3(-12, 0, 7), 1.2, 0.95],
		[Vector3(11, 0, 8), -1.1, 1.0],
		[Vector3(0, 0, -13), 0.1, 1.1],
		[Vector3(-2, 0, 13), 3.0, 1.0],
	]
	for i: int in house_data.size():
		var off: Vector3 = house_data[i][0]
		var p: Vector3 = ground_pos(VILLAGE_POS.x + off.x, VILLAGE_POS.z + off.z)
		_make_house(p, float(house_data[i][1]), float(house_data[i][2]), mats["roof_tile"] if i % 2 == 0 else mats["roof_red"])
		_village_spots.append(p)
	# Faroles en la plaza
	for ang: float in [0.3, 1.8, 3.4, 5.0]:
		var lp: Vector3 = ground_pos(VILLAGE_POS.x + cos(ang) * 9.0, VILLAGE_POS.z + sin(ang) * 9.0)
		_make_lantern(lp)
	# Bambú decorativo del pueblo
	for i: int in 6:
		var bp: Vector3 = ground_pos(VILLAGE_POS.x + _rng.randf_range(-18, 18), VILLAGE_POS.z + _rng.randf_range(-18, 18))
		if _dist2d(bp, center) > 13.0:
			_make_bamboo_cluster(bp, _rng.randf_range(0.8, 1.1))


func _build_forest() -> void:
	# Árboles densos alrededor del centro, dejando claros y caminos
	var attempts: int = 0
	var placed: int = 0
	while placed < 55 and attempts < 400:
		attempts += 1
		var ang: float = _rng.randf() * TAU
		var dist: float = sqrt(_rng.randf()) * 48.0
		var x: float = FOREST_CENTER.x + cos(ang) * dist
		var z: float = FOREST_CENTER.z + sin(ang) * dist
		var p: Vector3 = Vector3(x, 0, z)
		if _dist2d(p, Vector3(30, 0, 55)) < 16.0:
			continue
		if _path_distance(p) < 5.0:
			continue
		if _dist2d(p, VILLAGE_POS) < 22.0:
			continue
		var gp: Vector3 = ground_pos(x, z)
		var roll: float = _rng.randf()
		if roll < 0.45:
			_make_bamboo_cluster(gp, _rng.randf_range(0.9, 1.4))
		elif roll < 0.72:
			_make_pine(gp, _rng.randf_range(0.9, 1.5))
		elif roll < 0.88:
			_make_maple(gp, _rng.randf_range(0.9, 1.3))
		else:
			_make_rock(gp, _rng.randf_range(0.7, 1.4))
		placed += 1
	# Claro élfico: círculo de piedras y faroles
	var elf_center: Vector3 = Vector3(30, 0, 55)
	for i: int in 8:
		var ang2: float = float(i) * TAU / 8.0
		var rp: Vector3 = ground_pos(elf_center.x + cos(ang2) * 9.0, elf_center.z + sin(ang2) * 9.0)
		_make_rock(rp, 0.9)
		if i % 2 == 0:
			_make_lantern(rp + Vector3(cos(ang2) * -1.5, 0, sin(ang2) * -1.5))
	# Árbol sagrado élfico
	var sacred_pos: Vector3 = ground_pos(elf_center.x + 2, elf_center.z - 7)
	var sacred: Node3D = Node3D.new()
	sacred.position = sacred_pos
	add_child(sacred)
	_cyl(sacred, 0.45, 0.70, 3.4, Vector3(0, 1.7, 0), mats["wood_dark"])
	_sph(sacred, 2.6, Vector3(0, 4.6, 0), mats["leaf_green"])
	_sph(sacred, 1.9, Vector3(1.4, 4.0, 0.5), mats["leaf_dark"])
	_sph(sacred, 1.7, Vector3(-1.3, 4.2, -0.4), mats["maple"])
	_make_collision_cylinder(sacred, 0.8, 3.4, Vector3(0, 1.7, 0))


func _build_mine() -> void:
	var mine_ground: Vector3 = ground_pos(MINE_POS.x, MINE_POS.z)
	var mine: Node3D = Node3D.new()
	mine.position = mine_ground
	mine.rotation.y = deg_to_rad(35)
	add_child(mine)
	# Entrada de mina excavada en la roca: marco de madera + interior oscuro
	_box(mine, Vector3(7.5, 5.5, 1.2), Vector3(0, 2.75, -1.5), mats["rock_dark"])
	_box(mine, Vector3(4.6, 3.6, 0.4), Vector3(0, 1.8, -0.85), _mat(Color(0.06, 0.05, 0.06)))
	for sx: float in [-2.45, 2.45]:
		_cyl(mine, 0.18, 0.22, 4.4, Vector3(sx, 2.2, -0.55), mats["wood_dark"])
	_cyl(mine, 0.18, 0.18, 5.3, Vector3(0, 4.15, -0.55), mats["wood_dark"])
	var cross: MeshInstance3D = mine.get_child(mine.get_child_count() - 1) as MeshInstance3D
	cross.rotation_degrees = Vector3(0, 0, 90)
	# Cartel
	_box(mine, Vector3(1.8, 0.7, 0.12), Vector3(3.4, 1.9, 0.6), mats["wood"])
	_cyl(mine, 0.07, 0.09, 1.9, Vector3(3.4, 0.95, 0.6), mats["wood_dark"])
	# Vagoneta con cristales
	var cart: Node3D = Node3D.new()
	cart.position = Vector3(-3.6, 0, 1.8)
	cart.rotation.y = 0.5
	mine.add_child(cart)
	_box(cart, Vector3(1.5, 0.7, 1.0), Vector3(0, 0.65, 0), mats["wood_dark"])
	for wx: float in [-0.5, 0.5]:
		for wz: float in [-0.35, 0.35]:
			var wheel: MeshInstance3D = _cyl(cart, 0.16, 0.16, 0.08, Vector3(wx, 0.16, wz), mats["rock_dark"])
			wheel.rotation_degrees = Vector3(90, 0, 0)
	for i: int in 3:
		var cc: MeshInstance3D = _cyl(cart, 0.001, 0.12, 0.55, Vector3(-0.3 + float(i) * 0.3, 1.15, 0.1 * float(i - 1)), mats["crystal"])
		cc.rotation_degrees = Vector3(0, 0, float(i - 1) * 18.0)
	_make_collision_cylinder(mine, 3.4, 4.0, Vector3(0, 2.0, -1.2))
	# Andamios y barriles
	for i: int in 3:
		var bp: Vector3 = ground_pos(MINE_POS.x + _rng.randf_range(-8, 10), MINE_POS.z + _rng.randf_range(4, 10))
		var barrel: Node3D = Node3D.new()
		barrel.position = bp
		add_child(barrel)
		_cyl(barrel, 0.38, 0.42, 0.95, Vector3(0, 0.48, 0), mats["wood"])
		_cyl(barrel, 0.43, 0.43, 0.08, Vector3(0, 0.72, 0), mats["wood_dark"])
		_make_collision_cylinder(barrel, 0.45, 1.0, Vector3(0, 0.5, 0))
	# Picos con nieve alrededor
	for i: int in 9:
		var ang: float = _rng.randf() * TAU
		var dist: float = _rng.randf_range(18, 42)
		var rp2: Vector3 = ground_pos(MINE_POS.x + cos(ang) * dist, MINE_POS.z + sin(ang) * dist)
		_make_pine(rp2, _rng.randf_range(0.7, 1.1))
		if i % 3 == 0:
			_make_rock(rp2 + Vector3(3, 0, 2), _rng.randf_range(1.0, 1.8), true)
	_make_crystal_cluster(ground_pos(MINE_POS.x + 5, MINE_POS.z + 5), 1.1, false)


func _build_ruins_and_lake() -> void:
	var center: Vector3 = ground_pos(RUINS_POS.x, RUINS_POS.z)
	var ruins: Node3D = Node3D.new()
	ruins.position = center
	ruins.rotation.y = deg_to_rad(-20)
	add_child(ruins)
	# Plataforma circular
	var plat: MeshInstance3D = _cyl(ruins, 12.0, 12.8, 0.5, Vector3(0, 0.25, 0), mats["stone_wall"])
	# Columnas rotas alrededor
	for i: int in 8:
		var ang: float = float(i) * TAU / 8.0 + 0.2
		var cx: float = cos(ang) * 10.0
		var cz: float = sin(ang) * 10.0
		var col_h: float = 4.6 if i % 3 != 0 else 2.4
		_cyl(ruins, 0.42, 0.52, col_h, Vector3(cx, col_h * 0.5 + 0.4, cz), mats["marble"])
		_box(ruins, Vector3(1.15, 0.35, 1.15), Vector3(cx, col_h + 0.55, cz), mats["stone_wall"])
		_make_collision_cylinder(ruins, 0.6, col_h, Vector3(cx, col_h * 0.5, cz))
	# Arco central (torii espiritual)
	for sx: float in [-2.6, 2.6]:
		_cyl(ruins, 0.38, 0.46, 5.4, Vector3(sx, 3.1, -6.0), mats["wood_dark"])
	var top_bar: MeshInstance3D = _box(ruins, Vector3(8.4, 0.5, 0.6), Vector3(0, 5.9, -6.0), mats["roof_red"])
	top_bar.rotation_degrees = Vector3(0, 0, 4)
	_box(ruins, Vector3(6.8, 0.35, 0.45), Vector3(0, 4.9, -6.0), mats["wood_dark"])
	_make_collision_cylinder(ruins, 0.55, 5.4, Vector3(-2.6, 2.7, -6.0))
	_make_collision_cylinder(ruins, 0.55, 5.4, Vector3(2.6, 2.7, -6.0))
	# Altar con cristales
	_box(ruins, Vector3(2.6, 1.1, 1.4), Vector3(0, 0.95, -6.0), mats["marble"])
	_make_crystal_cluster(ruins.position + Vector3(-3.5, 0.5, -6.0), 1.3, true)
	_make_crystal_cluster(ruins.position + Vector3(3.8, 0.5, -5.0), 1.0, true)
	# Lago: faroles espirituales y rocas
	for i: int in 5:
		var ang2: float = _rng.randf() * TAU
		var lp: Vector3 = ground_pos(LAKE_CENTER.x + cos(ang2) * 26.0, LAKE_CENTER.z + sin(ang2) * 26.0)
		_make_lantern(lp)
		_make_rock(lp + Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4)), _rng.randf_range(0.8, 1.5))
	# By del lago
	var by_pos: Vector3 = ground_pos(LAKE_CENTER.x - 14, LAKE_CENTER.z + 18)
	_make_bamboo_cluster(by_pos, 1.3)
	_make_maple(by_pos + Vector3(6, 0, 3), 1.2)


func _scatter_nature() -> void:
	var placed: int = 0
	var attempts: int = 0
	while placed < 70 and attempts < 500:
		attempts += 1
		var x: float = _rng.randf_range(-105, 105)
		var z: float = _rng.randf_range(-105, 105)
		var p: Vector3 = Vector3(x, 0, z)
		var h: float = get_height(x, z)
		if h > 9.0:
			continue
		if _dist2d(p, VILLAGE_POS) < 24.0 or _dist2d(p, LAKE_CENTER) < 26.0:
			continue
		if _dist2d(p, MINE_POS) < 16.0 or _dist2d(p, RUINS_POS) < 16.0:
			continue
		if _dist2d(p, Vector3(30, 0, 55)) < 14.0:
			continue
		var gp: Vector3 = Vector3(x, h, z)
		var roll: float = _rng.randf()
		if roll < 0.4:
			_make_pine(gp, _rng.randf_range(0.8, 1.4))
		elif roll < 0.65:
			_make_bamboo_cluster(gp, _rng.randf_range(0.9, 1.3))
		elif roll < 0.8:
			_make_maple(gp, _rng.randf_range(0.8, 1.2))
		else:
			_make_rock(gp, _rng.randf_range(0.7, 1.5), h > 6.5)
		placed += 1


## ============================================================
## Biomas nuevos estilo isekai/fantasía:
## - Valle de Setas Luminosas (SE): hongos gigantes con luz,
##   slimes, carnívoras, flores de cristal y frutos de maná.
## - Desierto de Cristal (SW): cactus, cristales gigantes,
##   oasis y escorpiones de cristal (slimes re-tintados).
## - Caldera Volcánica (NE): cono con lago de lava (daño),
##   géiseres de fuego, rocas volcánicas cosechables y carnívoras de fuego.
## ============================================================
func _build_new_biomes() -> void:
	_build_mushroom_valley()
	_build_crystal_desert()
	_build_volcano()


func _spawn_flora(kind: String, pos2d: Vector3, y_off: float = 0.0) -> ExoticFlora:
	var flora: ExoticFlora = ExoticFlora.new()
	flora.setup(kind)
	var gp: Vector3 = ground_pos(pos2d.x, pos2d.z) + Vector3(0, y_off, 0)
	flora.position = gp
	flora.rotation.y = _rng.randf() * TAU
	add_child(flora)
	return flora


func _build_mushroom_valley() -> void:
	# Setas gigantes luminosas de colores
	var mushroom_spots: Array[Vector3] = [
		MUSHROOM_POS + Vector3(-6, 0, -3),
		MUSHROOM_POS + Vector3(5, 0, 4),
		MUSHROOM_POS + Vector3(-2, 0, 9),
		MUSHROOM_POS + Vector3(9, 0, -7),
		MUSHROOM_POS + Vector3(-11, 0, 6),
		MUSHROOM_POS + Vector3(2, 0, -12),
		MUSHROOM_POS + Vector3(-8, 0, -10),
		MUSHROOM_POS + Vector3(13, 0, 8),
	]
	for spot: Vector3 in mushroom_spots:
		_spawn_flora("seta_gigante", spot)
	# Brotes pequeños luminosos
	for i: int in 14:
		var bp: Vector3 = ground_pos(MUSHROOM_POS.x + _rng.randf_range(-24, 24), MUSHROOM_POS.z + _rng.randf_range(-24, 24))
		var sprout: Node3D = Node3D.new()
		sprout.position = bp
		add_child(sprout)
		_cyl(sprout, 0.05, 0.09, _rng.randf_range(0.4, 0.8), Vector3(0, 0.3, 0), _mat(Color(0.92, 0.88, 0.78), 0.85))
		_sph(sprout, _rng.randf_range(0.14, 0.24), Vector3(0, 0.62, 0), _mat(Color(0.45, 0.90, 0.75), 0.4, 0.0, 1.6))
	# Flores de cristal recolectables (pickups)
	for fi: int in 5:
		var fp: Vector3 = ground_pos(MUSHROOM_POS.x + _rng.randf_range(-18, 18), MUSHROOM_POS.z + _rng.randf_range(-18, 18))
		_spawn_pickup("flor_cristal", "Flor de Cristal", "collect", "flor_cristal", fp)
	# Frutos de maná (restauran Qi al recogerlos vía HUD/food)
	for mi2: int in 4:
		var mp: Vector3 = ground_pos(MUSHROOM_POS.x + _rng.randf_range(-20, 20), MUSHROOM_POS.z + _rng.randf_range(-20, 20))
		_spawn_pickup("fruto_mana", "Fruto de Maná", "collect", "fruto_mana", mp)
	# Enemigos del valle: slimes y carnívoras
	_spawn_flora("slime", MUSHROOM_POS + Vector3(-4, 0, 2))
	_spawn_flora("slime", MUSHROOM_POS + Vector3(7, 0, -4))
	_spawn_flora("slime", MUSHROOM_POS + Vector3(0, 0, 12))
	_spawn_flora("carnivora", MUSHROOM_POS + Vector3(-12, 0, -6))
	_spawn_flora("carnivora", MUSHROOM_POS + Vector3(10, 0, 10))
	# Luces tenues del valle (ambiente onírico)
	for li: int in 4:
		var lp: Vector3 = ground_pos(MUSHROOM_POS.x + _rng.randf_range(-16, 16), MUSHROOM_POS.z + _rng.randf_range(-16, 16))
		var omni: OmniLight3D = OmniLight3D.new()
		omni.position = lp + Vector3(0, 1.2, 0)
		omni.light_color = Color(0.55, 0.85, 0.95)
		omni.light_energy = 0.5
		omni.omni_range = 11.0
		omni.shadow_enabled = false
		add_child(omni)


func _build_crystal_desert() -> void:
	# Cactus cosechables
	var cactus_spots: Array[Vector3] = [
		DESERT_POS + Vector3(-8, 0, -4),
		DESERT_POS + Vector3(6, 0, 7),
		DESERT_POS + Vector3(-3, 0, 12),
		DESERT_POS + Vector3(13, 0, -9),
		DESERT_POS + Vector3(-14, 0, 5),
		DESERT_POS + Vector3(4, 0, -13),
	]
	for cspot: Vector3 in cactus_spots:
		_spawn_flora("cactus", cspot)
	# Cristales gigantes del desierto (rosados/cian)
	for ci: int in 7:
		var cp: Vector3 = ground_pos(DESERT_POS.x + _rng.randf_range(-30, 30), DESERT_POS.z + _rng.randf_range(-30, 30))
		var big: bool = ci < 3
		_make_crystal_cluster(cp, 3.2 if big else _rng.randf_range(1.2, 2.0), ci % 2 == 0)
	# Oasis con palmera simple (tronco inclinado + frondes)
	var oasis_pos: Vector3 = ground_pos(DESERT_POS.x + 9, DESERT_POS.z + 5)
	_make_cyl(oasis_pos, 0.18, 0.26, 3.4, mats["wood_dark"])
	var palm_top: Vector3 = oasis_pos + Vector3(0.7, 3.5, 0.2)
	for fi2: int in 7:
		var fang2: float = float(fi2) * TAU / 7.0
		var frond: MeshInstance3D = _box_at(palm_top + Vector3(cos(fang2) * 1.1, 0.15, sin(fang2) * 1.1), Vector3(2.2, 0.06, 0.35), mats["leaf_green"])
		frond.rotation_degrees = Vector3(sin(fang2) * 38.0, rad_to_deg(fang2), cos(fang2) * -30.0)
	# Charco del oasis
	var oasis_mesh: CylinderMesh = CylinderMesh.new()
	oasis_mesh.top_radius = 3.4
	oasis_mesh.bottom_radius = 3.4
	oasis_mesh.height = 0.12
	oasis_mesh.radial_segments = 24
	var oasis_mi: MeshInstance3D = MeshInstance3D.new()
	oasis_mi.mesh = oasis_mesh
	var om: StandardMaterial3D = StandardMaterial3D.new()
	om.albedo_color = Color(0.30, 0.62, 0.72, 0.9)
	om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	om.roughness = 0.08
	oasis_mi.material_override = om
	oasis_mi.position = oasis_pos + Vector3(1.8, 0.12, 0.6)
	add_child(oasis_mi)
	# Enemigos: carnívoras espinosas del desierto + slime arenoso (spawns con el mismo tipo)
	_spawn_flora("carnivora", DESERT_POS + Vector3(-6, 0, 8))
	_spawn_flora("carnivora", DESERT_POS + Vector3(11, 0, -3))
	_spawn_flora("slime", DESERT_POS + Vector3(2, 0, -8))
	# Frutos de maná del desierto (dulces)
	for mi3: int in 3:
		var mp2: Vector3 = ground_pos(DESERT_POS.x + _rng.randf_range(-20, 20), DESERT_POS.z + _rng.randf_range(-20, 20))
		_spawn_pickup("fruto_mana", "Fruto de Maná", "collect", "fruto_mana", mp2)


func _box_at(pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_box(size, pos, mat)
	add_child(mi)
	return mi


func _make_cyl(pos: Vector3, tr: float, br: float, h: float, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_cylinder(tr, br, h, Vector3.ZERO, mat)
	mi.position = pos + Vector3(0, h * 0.5, 0)
	add_child(mi)
	return mi


func _build_volcano() -> void:
	# Lago de lava en el cráter (daño al pisar: zona detectada por HUD/jugador)
	var crater_ground: Vector3 = ground_pos(VOLCANO_POS.x, VOLCANO_POS.z)
	var lava_mat: StandardMaterial3D = StandardMaterial3D.new()
	lava_mat.albedo_color = Color(0.95, 0.30, 0.04)
	lava_mat.emission_enabled = true
	lava_mat.emission = Color(1.0, 0.32, 0.05)
	lava_mat.emission_energy_multiplier = 2.4
	lava_mat.roughness = 0.35
	var lava_mesh: CylinderMesh = CylinderMesh.new()
	lava_mesh.top_radius = 10.5
	lava_mesh.bottom_radius = 11.5
	lava_mesh.height = 0.3
	lava_mesh.radial_segments = 32
	var lava_mi: MeshInstance3D = MeshInstance3D.new()
	lava_mi.name = "LavaLake"
	lava_mi.mesh = lava_mesh
	lava_mi.material_override = lava_mat
	lava_mi.position = crater_ground + Vector3(0, 1.15, 0)
	add_child(lava_mi)
	var lava_light: OmniLight3D = OmniLight3D.new()
	lava_light.position = crater_ground + Vector3(0, 3.0, 0)
	lava_light.light_color = Color(1.0, 0.42, 0.10)
	lava_light.light_energy = 1.6
	lava_light.omni_range = 26.0
	lava_light.shadow_enabled = false
	add_child(lava_light)
	# Zona de daño por lava (el jugador la consulta por distancia al cráter)
	var lava_zone: Area3D = Area3D.new()
	lava_zone.name = "LavaZone"
	lava_zone.collision_layer = 0
	lava_zone.collision_mask = 2
	lava_zone.position = crater_ground + Vector3(0, 1.0, 0)
	var lshape: SphereShape3D = SphereShape3D.new()
	lshape.radius = 11.0
	var lcol: CollisionShape3D = CollisionShape3D.new()
	lcol.shape = lshape
	lava_zone.add_child(lcol)
	lava_zone.add_to_group("lava_zones")
	add_child(lava_zone)
	# Géiseres de fuego en la falda (conos emisivos + luz)
	for gi3: int in 5:
		var gang3: float = float(gi3) * TAU / 5.0 + 0.5
		var gp3: Vector3 = VOLCANO_POS + Vector3(cos(gang3) * 20.0, 0, sin(gang3) * 20.0)
		var gpos: Vector3 = ground_pos(gp3.x, gp3.z)
		var geyser_mat: StandardMaterial3D = _mat(Color(1.0, 0.55, 0.12), 0.4, 0.0, 2.0)
		_make_cyl(gpos, 0.55, 1.1, 0.7, geyser_mat)
		_make_cyl(gpos + Vector3(0, 2.2, 0), 0.001, 0.5, 4.2, geyser_mat)
		var glight: OmniLight3D = OmniLight3D.new()
		glight.position = gpos + Vector3(0, 2.0, 0)
		glight.light_color = Color(1.0, 0.50, 0.15)
		glight.light_energy = 1.0
		glight.omni_range = 12.0
		glight.shadow_enabled = false
		add_child(glight)
	# Rocas volcánicas cosechables (piedra)
	for ri3: int in 4:
		var rp3: Vector3 = VOLCANO_POS + Vector3(_rng.randf_range(-24, 24), 0, _rng.randf_range(-24, 24))
		if _dist2d(rp3, VOLCANO_POS) < 13.0:
			rp3 += Vector3(16, 0, 0)
		_spawn_flora("roca_volcanica", rp3)
	# Enemigos del volcán: carnívoras ígneas + slime de magma (mismos tipos, tintados por zona)
	_spawn_flora("carnivora", VOLCANO_POS + Vector3(-14, 0, 10))
	_spawn_flora("carnivora", VOLCANO_POS + Vector3(12, 0, -12))
	_spawn_flora("slime", VOLCANO_POS + Vector3(-6, 0, -14))
	_spawn_flora("slime", VOLCANO_POS + Vector3(16, 0, 8))
	# Flores de cristal volcánicas (raras, valen oro)
	for fi3: int in 3:
		var fp3: Vector3 = ground_pos(VOLCANO_POS.x + _rng.randf_range(-26, 26), VOLCANO_POS.z + _rng.randf_range(-26, 26))
		if _dist2d(fp3, VOLCANO_POS) > 14.0:
			_spawn_pickup("flor_cristal", "Flor de Cristal", "collect", "flor_cristal", fp3)


func _build_sky_and_lights() -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.add_to_group("world_environment")
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	# --- Cielo físico Preetham (fotorrealista, usa el sol real de la escena) ---
	var sky: Sky = Sky.new()
	var phys: PhysicalSkyMaterial = PhysicalSkyMaterial.new()
	phys.rayleigh_coefficient = 2.2
	phys.mie_coefficient = 0.004
	phys.turbidity = 6.0
	phys.sun_disk_scale = 1.0
	phys.energy_multiplier = 1.0
	phys.ground_color = Color(0.32, 0.30, 0.24)
	sky.sky_material = phys
	sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	env.sky = sky
	env.sky_custom_fov = 0.0
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.03
	# --- Niebla de profundidad + altura (perspectiva aérea) ---
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.84, 0.94)
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.35
	env.fog_density = 0.0045
	env.fog_height = 4.0
	env.fog_height_density = 0.012
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.85
	# --- Niebla volumétrica real (rayos de sol a través de árboles) ---
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.035
	env.volumetric_fog_albedo = Color(0.92, 0.95, 1.0)
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_ambient_inject = 0.35
	env.volumetric_fog_sky_affect = 0.65
	env.volumetric_fog_anisotropy = 0.35
	# --- Iluminación global dinámica ---
	env.sdfgi_enabled = true
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.1
	env.ssil_enabled = false
	# --- Post-procesado fílmico ---
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.9
	env.glow_bloom = 0.08
	env.set("glow_levels/4", 0.6)
	env.set("glow_levels/5", 0.4)
	# DOF fotográfico vía CameraAttributesPractical (Godot 4.7: ya no está en Environment)
	var cam_attr: CameraAttributesPractical = CameraAttributesPractical.new()
	cam_attr.dof_blur_far_enabled = true
	cam_attr.dof_blur_far_distance = 30.0
	cam_attr.dof_blur_far_transition = 24.0
	cam_attr.dof_blur_amount = 0.055
	cam_attr.dof_blur_near_enabled = true
	cam_attr.dof_blur_near_distance = 1.2
	cam_attr.dof_blur_near_transition = 0.8
	world_env.camera_attributes = cam_attr
	world_env.environment = env
	add_child(world_env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.add_to_group("directional_light")
	# Sol bajo y cálido para sombras largas y god-ray-ish volumétrico
	sun.rotation_degrees = Vector3(-48, -42, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 2.6
	sun.light_specular = 0.65
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.45
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.4
	add_child(sun)


func _spawn_entities() -> void:
	# --- NPCs ---
	_spawn_npc("meiling", "Anciana Mei", "Humana · Aldea de Bambú", VILLAGE_POS + Vector3(3, 0, -3), [
		"Lin Xiao... has despertado. La ventana del Sistema brilló sobre ti como a ningún otro en Tianheng.",
		"Este mundo es peligroso: lobos en el bosque, espíritus en el lago y un dragón dormido bajo las ruinas.",
		"Primero, trae hierbas Jiuling del Bosque Esmeralda — las necesito para preparar tus pociones. Sube de nivel y vuelve conmigo.",
	])
	_spawn_npc("bao", "Bao, el Tendero", "Humano · Comerciante", VILLAGE_POS + Vector3(-5, 0, 4), [
		"¡Saludos, viajero del otro mundo! Tengo pociones, miel de bambú y buenos consejos.",
		"La miel dorada del sur es excelente para el qi. Si me traes tres racimos, te pago bien.",
		"Pulsa Q para beber una poción de vida y R para una de qi. ¡No te quedes sin ellas ante Long!",
	])
	_spawn_npc("sarael", "Sárael", "Elfa Silvana · Guardiana", Vector3(30, 0, 57), [
		"El bosque te observa, Despertado. Los elfos recordamos la última vez que un humano portó el Sistema.",
		"Los lobos acechadores se han vuelto agresivos: el Guardián Long sueña inquieto bajo el lago.",
		"Derrota a los lobos y purifica a los espíritus errantes. Tianheng necesitará tu espada.",
	])
	_spawn_npc("durin", "Durin Barba de Hierro", "Enano Herrero · Montañas de Hierro", MINE_POS + Vector3(4, 0, 6), [
		"Ja. Otro humano en mi mina. Si quieres pasar a las ruinas, primero ayúdame con los cristales.",
		"Extrae cristal espiritual bruto de los filones brillantes. Los gólems de piedra custodian el camino, ¡no te confíes!",
		"Cuando Long despierte, ni mi mejor acero bastará. Necesitarás las habilidades del Sistema: Corte de Qi, Palma de Jade...",
	])
	_spawn_npc("yuki", "Yuki", "Kitsune · Clan del Lago", LAKE_CENTER + Vector3(-16, 0, 20), [
		"Oh~ un humano con olor a otro mundo. Nuestro clan guarda el Lago Espiritual desde hace mil años.",
		"Long no es malvado, solo está herido y furioso. Pero si ataca, debes detenerlo.",
		"Recupera los cristales espirituales de las ruinas y habla conmigo antes de enfrentarlo. Buena suerte, Despertado.",
	])

	# --- Enemigos ---
	_spawn_enemy("lobo", Vector3(42, 0, 38))
	_spawn_enemy("lobo", Vector3(28, 0, 30))
	_spawn_enemy("lobo", Vector3(48, 0, 55))
	_spawn_enemy("lobo", Vector3(18, 0, 42))
	_spawn_enemy("lobo", Vector3(-5, 0, 20))
	_spawn_enemy("espiritu", LAKE_CENTER + Vector3(-10, 1.2, 12))
	_spawn_enemy("espiritu", LAKE_CENTER + Vector3(12, 1.2, -10))
	_spawn_enemy("espiritu", LAKE_CENTER + Vector3(2, 1.2, 22))
	_spawn_enemy("golem", RUINS_POS + Vector3(-8, 0, 10))
	_spawn_enemy("golem", RUINS_POS + Vector3(9, 0, 8))
	_spawn_enemy("golem", RUINS_POS + Vector3(0, 0, 14))
	_spawn_enemy("long", LAKE_CENTER + Vector3(0, 0.8, -2))

	# --- Pickups ---
	for i: int in 7:
		var hp1: Vector3 = ground_pos(FOREST_CENTER.x + _rng.randf_range(-16, 16), FOREST_CENTER.z + _rng.randf_range(-14, 14))
		_spawn_pickup("hierba_jiu", "Hierba Jiuling", "collect", "hierba_jiu", hp1)
	for i2: int in 4:
		var hp2: Vector3 = ground_pos(-45 + _rng.randf_range(-8, 8), 75 + _rng.randf_range(-6, 10))
		_spawn_pickup("miel_bambu", "Miel de Bambú", "collect", "miel_bambu", hp2)
	for i3: int in 4:
		var hp3: Vector3 = ground_pos(MINE_POS.x + _rng.randf_range(-6, 8), MINE_POS.z + _rng.randf_range(-2, 9))
		_spawn_pickup("cristal_mina", "Cristal de Mina", "collect", "cristal_mina", hp3)
	for i4: int in 3:
		var hp4: Vector3 = ground_pos(RUINS_POS.x + _rng.randf_range(-9, 9), RUINS_POS.z + _rng.randf_range(-8, 10))
		_spawn_pickup("cristal_ruinas", "Cristal Espiritual", "collect", "cristal_ruinas", hp4)


func _spawn_npc(p_id: String, p_name: String, p_race: String, pos2d: Vector3, lines: Array) -> void:
	var npc: NPC = NPC.new()
	var gp: Vector3 = ground_pos(pos2d.x, pos2d.z)
	npc.position = gp
	npc.setup(p_id, p_name, p_race, lines, gp)
	add_child(npc)
	npc.rotation.y = atan2(-(VILLAGE_POS.x - pos2d.x), -(VILLAGE_POS.z - pos2d.z)) if p_id == "meiling" else _rng.randf() * TAU


func _spawn_enemy(kind: String, pos2d: Vector3) -> void:
	var enemy: Enemy = Enemy.new()
	var gp: Vector3 = ground_pos(pos2d.x, pos2d.z)
	enemy.position = gp + Vector3(0, 0.2, 0)
	enemy.setup(kind, gp, 6.0 if kind == "lobo" else 4.0)
	add_child(enemy)


func _spawn_pickup(item_id: String, label: String, kind: String, target: String, pos: Vector3) -> void:
	var pickup: Pickup = Pickup.new()
	pickup.position = pos
	pickup.setup(item_id, label, kind, target)
	add_child(pickup)
