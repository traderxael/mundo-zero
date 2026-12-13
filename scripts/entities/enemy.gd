class_name Enemy
extends CharacterBody3D

## Enemigo genérico con IA simple: patrulla, persigue y ataca.
## Tipos: lobo, golem, espiritu (definidos por kind).

signal died(kind: String)

const KIND_STATS: Dictionary = {
	"lobo": {
		"max_hp": 55.0,
		"damage": 10.0,
		"speed": 5.2,
		"aggro_range": 13.0,
		"attack_range": 1.9,
		"attack_cooldown": 1.1,
		"xp": 35,
		"gold": 10,
	},
	"espiritu": {
		"max_hp": 70.0,
		"damage": 13.0,
		"speed": 3.8,
		"aggro_range": 14.0,
		"attack_range": 2.2,
		"attack_cooldown": 1.5,
		"xp": 70,
		"gold": 25,
	},
	"golem": {
		"max_hp": 170.0,
		"damage": 22.0,
		"speed": 2.8,
		"aggro_range": 11.0,
		"attack_range": 2.6,
		"attack_cooldown": 1.9,
		"xp": 150,
		"gold": 60,
	},
	"long": {
		"max_hp": 900.0,
		"damage": 30.0,
		"speed": 4.4,
		"aggro_range": 26.0,
		"attack_range": 4.2,
		"attack_cooldown": 2.2,
		"xp": 500,
		"gold": 400,
	},
}

var kind: String = "lobo"
var max_hp: float = 55.0
var damage: float = 10.0
var move_speed: float = 5.0
var aggro_range: float = 12.0
var attack_range: float = 1.9
var attack_cooldown: float = 1.2
var xp_reward: int = 35
var gold_reward: int = 10
var home_position: Vector3 = Vector3.ZERO
var patrol_radius: float = 5.0

var hp: float = 55.0
var dead: bool = false
var _attack_timer: float = 0.0
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_wait: float = 0.0
var _time: float = 0.0
var _anim_phase: float = 0.0

var model_root: Node3D
var hit_flash_meshes: Array = []
var player_ref: Node3D

# Optimización: nodos cacheados en _ready + sueño por distancia
var _sleeping: bool = false
var _sleep_check_t: float = 0.0
var _cached_legs: Array = []
var _cached_head: Node3D
var _cached_tail: Node3D
var _cached_ear_l: Node3D
var _cached_ear_r: Node3D
var _cached_jaw: Node3D
var _cached_neck: Node3D
var _cached_brazos: Array = []
var _cached_piernas: Array = []

const SLEEP_DIST: float = 55.0
const SLEEP_CHECK_INTERVAL: float = 0.4


func setup(p_kind: String, p_home: Vector3, p_patrol: float = 5.0) -> void:
	kind = p_kind
	home_position = p_home
	patrol_radius = p_patrol
	var stats: Dictionary = KIND_STATS.get(kind, KIND_STATS["lobo"])
	max_hp = float(stats.get("max_hp", 55.0))
	damage = float(stats.get("damage", 10.0))
	move_speed = float(stats.get("speed", 5.0))
	aggro_range = float(stats.get("aggro_range", 12.0))
	attack_range = float(stats.get("attack_range", 1.9))
	attack_cooldown = float(stats.get("attack_cooldown", 1.2))
	xp_reward = int(stats.get("xp", 35))
	gold_reward = int(stats.get("gold", 10))
	hp = max_hp


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1
	_build_visuals()
	_build_collision()
	_patrol_target = home_position
	_cache_animation_nodes()


## Cachea referencias a patas/cabeza/etc. una sola vez (antes se buscaban
## con get_node_or_null en cada frame de _animate: costo dominante del profiler).
func _cache_animation_nodes() -> void:
	_cached_legs.clear()
	for i: int in 4:
		var leg: Node3D = model_root.get_node_or_null("leg_%d" % i) as Node3D
		if leg != null:
			_cached_legs.append(leg)
	_cached_head = model_root.get_node_or_null("head") as Node3D
	_cached_tail = model_root.get_node_or_null("tail") as Node3D
	_cached_neck = model_root.get_node_or_null("neck") as Node3D
	if _cached_head != null:
		_cached_ear_l = _cached_head.get_node_or_null("ear_l") as Node3D
		_cached_ear_r = _cached_head.get_node_or_null("ear_r") as Node3D
		_cached_jaw = _cached_head.get_node_or_null("jaw") as Node3D
	_cached_brazos.clear()
	_cached_piernas.clear()
	for pname: String in ["brazo_izq", "brazo_der"]:
		var b: Node3D = model_root.get_node_or_null(pname) as Node3D
		if b != null:
			_cached_brazos.append(b)
	for pname2: String in ["pierna_izq", "pierna_der"]:
		var p2: Node3D = model_root.get_node_or_null(pname2) as Node3D
		if p2 != null:
			_cached_piernas.append(p2)
	# Jugador cacheado (evita get_nodes_in_group por frame)
	_find_player()


func _build_collision() -> void:
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	var h: float = 1.4
	var r: float = 0.45
	if kind == "golem":
		h = 2.6
		r = 0.85
	elif kind == "long":
		h = 3.4
		r = 1.4
	elif kind == "espiritu":
		h = 1.5
		r = 0.4
	shape.radius = r
	shape.height = h
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, h * 0.5, 0)
	add_child(col)


func _build_visuals() -> void:
	model_root = Node3D.new()
	model_root.name = "Model"
	add_child(model_root)
	match kind:
		"lobo":
			_build_wolf()
		"golem":
			_build_golem()
		"espiritu":
			_build_spirit()
		"long":
			_build_dragon()
		_:
			_build_wolf()


func _mat(color: Color, rough: float = 0.85, metal: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metal
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	return mat


func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_box(size, pos, mat)
	parent.add_child(mi)
	hit_flash_meshes.append(mi)
	return mi


func _cyl(parent: Node, tr: float, br: float, h: float, pos: Vector3, mat: Material, segs: int = 10) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_cylinder(tr, br, h, pos, mat)
	var cyl_mesh: CylinderMesh = mi.mesh as CylinderMesh
	if cyl_mesh != null:
		cyl_mesh.radial_segments = segs
	parent.add_child(mi)
	hit_flash_meshes.append(mi)
	return mi


func _sph(parent: Node, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_sphere(r, pos, mat)
	parent.add_child(mi)
	hit_flash_meshes.append(mi)
	return mi


func _fur_mat(tint: Color) -> StandardMaterial3D:
	# Pelaje PBR: lana con normal real, sheen de pelo
	var mat: StandardMaterial3D = MaterialsRealistic.pbr("wool", tint, 4.0, 1.0)
	mat.rim_enabled = true
	mat.rim = 0.7
	return mat


func _build_wolf() -> void:
	var fur: Material = _fur_mat(Color(0.42, 0.40, 0.44))
	var fur_dark: Material = _fur_mat(Color(0.24, 0.23, 0.27))
	var fur_light: Material = _fur_mat(Color(0.62, 0.60, 0.62))
	var nose_mat: Material = _mat(Color(0.07, 0.06, 0.07), 0.35)
	var eye: Material = _mat(Color(1.0, 0.55, 0.08), 0.15, 0.0, 1.6)
	# Cuerpo: cápsula orgánica horizontal (esfera escalada) + lomo
	var body_m: MeshInstance3D = _sph(model_root, 0.42, Vector3(0, 0.74, -0.05), fur)
	body_m.scale = Vector3(0.95, 0.92, 1.55)
	var chest_m: MeshInstance3D = _sph(model_root, 0.38, Vector3(0, 0.72, 0.42), fur_light)
	chest_m.scale = Vector3(1.0, 0.95, 1.05)
	# Cabeza con cráneo alargado y hocico cónico real
	var head: Node3D = Node3D.new()
	head.name = "head"
	head.position = Vector3(0, 0.92, 0.78)
	model_root.add_child(head)
	var skull: MeshInstance3D = _sph(head, 0.21, Vector3.ZERO, fur)
	skull.scale = Vector3(0.92, 0.88, 1.15)
	# Hocico: cono alargado hacia adelante/abajo
	var snout: MeshInstance3D = _cyl(head, 0.055, 0.115, 0.34, Vector3(0, -0.06, 0.30), fur_light)
	snout.rotation_degrees = Vector3(90, 0, 0)
	# Mandíbula inferior
	var jaw_m: MeshInstance3D = _box(head, Vector3(0.13, 0.06, 0.28), Vector3(0, -0.13, 0.26), fur_dark)
	jaw_m.rotation_degrees = Vector3(4, 0, 0)
	# Nariz húmeda
	var nose: MeshInstance3D = _sph(head, 0.045, Vector3(0, -0.03, 0.47), nose_mat)
	nose.scale = Vector3(1.1, 0.75, 0.7)
	# Arruga del hocico / bigotes
	for sxw: float in [-1.0, 1.0]:
		for wi: int in 3:
			var whisker: MeshInstance3D = _cyl(head, 0.0015, 0.0015, 0.16, Vector3(sxw * 0.10, -0.06 - float(wi) * 0.015, 0.38), _mat(Color(0.85, 0.85, 0.85), 0.6))
			whisker.rotation_degrees = Vector3(75.0 + float(wi) * 8.0, 0, sxw * 55.0)
	# Ojos ámbar con brillo (esfera + iris)
	for sx: float in [-1.0, 1.0]:
		var ew: MeshInstance3D = _sph(head, 0.035, Vector3(sx * 0.115, 0.045, 0.165), eye)
		ew.scale = Vector3(1.1, 0.9, 0.6)
		# Orejas con pivote (se animan al escuchar/amenazar)
		var ear_pivot: Node3D = Node3D.new()
		ear_pivot.name = "ear_l" if sx < 0.0 else "ear_r"
		ear_pivot.position = Vector3(sx * 0.13, 0.16, -0.04)
		head.add_child(ear_pivot)
		var ear: MeshInstance3D = _cyl(ear_pivot, 0.004, 0.075, 0.20, Vector3(0, 0.09, 0), fur_dark, 8)
		ear.scale = Vector3(1.0, 1.0, 0.55)
		ear_pivot.rotation_degrees = Vector3(-8, 0, sx * -10.0)
	# Melena del cuello (aro de pelo más claro)
	var mane: MeshInstance3D = _cyl(head, 0.20, 0.30, 0.30, Vector3(0, -0.10, -0.16), fur_light)
	mane.rotation_degrees = Vector3(78, 0, 0)
	# Cola espesa curva (dos segmentos)
	var tail: Node3D = Node3D.new()
	tail.name = "tail"
	tail.position = Vector3(0, 0.82, -0.62)
	model_root.add_child(tail)
	var tail1: MeshInstance3D = _cyl(tail, 0.07, 0.11, 0.45, Vector3(0, 0.05, -0.20), fur_dark)
	tail1.rotation_degrees = Vector3(72, 0, 0)
	var tail2: MeshInstance3D = _cyl(tail, 0.045, 0.075, 0.40, Vector3(0, -0.10, -0.52), fur)
	tail2.rotation_degrees = Vector3(98, 0, 0)
	# Patas: muslo + antepierna + pata con garras (pivote en hombro/cadera)
	for i: int in 4:
		var px: float = -0.20 if i % 2 == 0 else 0.20
		var pz: float = 0.40 if i < 2 else -0.40
		var leg: Node3D = Node3D.new()
		leg.name = "leg_%d" % i
		leg.position = Vector3(px, 0.58, pz)
		model_root.add_child(leg)
		var upper: MeshInstance3D = _cyl(leg, 0.055, 0.075, 0.34, Vector3(0, -0.17, 0), fur)
		# Articulación
		_sph(leg, 0.055, Vector3(0, -0.34, 0), fur_dark)
		var lower: MeshInstance3D = _cyl(leg, 0.035, 0.045, 0.26, Vector3(0, -0.46, 0.01), fur_dark)
		lower.rotation_degrees = Vector3(4, 0, 0)
		# Pata con dedos
		var paw: MeshInstance3D = _sph(leg, 0.065, Vector3(0, -0.57, 0.05), fur_dark)
		paw.scale = Vector3(1.05, 0.55, 1.35)
		for gi: int in 3:
			var gx: float = -0.03 + float(gi) * 0.03
			var claw: MeshInstance3D = _cyl(leg, 0.001, 0.010, 0.05, Vector3(gx, -0.585, 0.14), nose_mat, 6)
			claw.rotation_degrees = Vector3(78, 0, 0)


func _build_golem() -> void:
	var stone: Material = _mat(Color(0.42, 0.42, 0.44), 0.95)
	var stone_dark: Material = _mat(Color(0.28, 0.28, 0.30), 0.95)
	var crystal: Material = _mat(Color(0.35, 0.95, 0.55), 0.2, 0.0, 2.4)
	# Tronco macizo
	var torso: Node3D = Node3D.new()
	torso.name = "torso"
	torso.position = Vector3(0, 1.35, 0)
	model_root.add_child(torso)
	_box(torso, Vector3(1.15, 1.05, 0.75), Vector3(0, 0.25, 0), stone)
	_box(torso, Vector3(0.95, 0.30, 0.65), Vector3(0, -0.35, 0), stone_dark)
	# Cristal en el pecho
	var core: MeshInstance3D = _cyl(torso, 0.001, 0.20, 0.45, Vector3(0, 0.30, 0.42), crystal)
	core.rotation_degrees = Vector3(90, 0, 0)
	# Cabeza pequeña entre hombros
	var cabeza: Node3D = Node3D.new()
	cabeza.name = "cabeza"
	cabeza.position = Vector3(0, 2.05, 0)
	model_root.add_child(cabeza)
	_box(cabeza, Vector3(0.42, 0.38, 0.42), Vector3.ZERO, stone_dark)
	var eye_mat: Material = _mat(Color(0.35, 0.95, 0.55), 0.3, 0.0, 2.6)
	_box(cabeza, Vector3(0.08, 0.05, 0.02), Vector3(-0.09, 0.05, 0.22), eye_mat)
	_box(cabeza, Vector3(0.08, 0.05, 0.02), Vector3(0.09, 0.05, 0.22), eye_mat)
	# Brazos enormes
	for side: float in [-1.0, 1.0]:
		var arm: Node3D = Node3D.new()
		arm.name = "brazo_izq" if side < 0.0 else "brazo_der"
		arm.position = Vector3(side * 0.72, 1.85, 0)
		model_root.add_child(arm)
		_box(arm, Vector3(0.38, 0.95, 0.38), Vector3(0, -0.48, 0), stone_dark)
		_box(arm, Vector3(0.48, 0.45, 0.48), Vector3(0, -1.05, 0), stone)
	# Piernas cortas y gruesas
	for i: int in 2:
		var px: float = -0.32 if i == 0 else 0.32
		var leg: Node3D = Node3D.new()
		leg.name = "pierna_izq" if i == 0 else "pierna_der"
		leg.position = Vector3(px, 0.80, 0)
		model_root.add_child(leg)
		_box(leg, Vector3(0.42, 0.80, 0.42), Vector3(0, -0.40, 0), stone)
	# Espalda rocosa
	_box(model_root, Vector3(0.9, 0.8, 0.3), Vector3(0, 1.7, -0.5), stone_dark)


func _build_spirit() -> void:
	var ghost_mat: Material = _mat(Color(0.55, 0.85, 0.95, 0.78), 0.4, 0.0, 1.2)
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var dark: Material = _mat(Color(0.05, 0.10, 0.16), 0.3, 0.0, 1.4)
	var wisp: Material = _mat(Color(0.60, 0.95, 1.0), 0.3, 0.0, 2.2)
	# Cuerpo etéreo cónico
	_cyl(model_root, 0.16, 0.42, 1.05, Vector3(0, 0.75, 0), ghost_mat)
	_sph(model_root, 0.30, Vector3(0, 1.32, 0), ghost_mat)
	# Cara hueca
	_sph(model_root, 0.075, Vector3(-0.11, 1.36, 0.24), dark)
	_sph(model_root, 0.075, Vector3(0.11, 1.36, 0.24), dark)
	_box(model_root, Vector3(0.10, 0.14, 0.03), Vector3(0, 1.18, 0.27), dark)
	# Brazos espectrales
	for side: float in [-1.0, 1.0]:
		var arm: Node3D = Node3D.new()
		arm.name = "brazo_izq" if side < 0.0 else "brazo_der"
		arm.position = Vector3(side * 0.28, 1.15, 0)
		model_root.add_child(arm)
		_cyl(arm, 0.05, 0.09, 0.62, Vector3(side * 0.06, -0.30, 0), ghost_mat)
	# Halo de fuego fatuo
	for i: int in 3:
		var ang: float = float(i) * TAU / 3.0
		var orb_pos: Vector3 = Vector3(cos(ang) * 0.45, 1.05 + float(i) * 0.12, sin(ang) * 0.45)
		_sph(model_root, 0.055, orb_pos, wisp)


func _build_dragon() -> void:
	# Escamas PBR reales (rock normal tintado jade) + vientre de placas, cuernos de hueso
	var scale_mat: StandardMaterial3D = MaterialsRealistic.pbr("rock", Color(0.16, 0.52, 0.42), 3.5, 0.75, 0.05)
	var belly_mat: StandardMaterial3D = MaterialsRealistic.pbr("sand", Color(0.88, 0.78, 0.52), 2.5, 0.85, 0.0)
	var gold_mat: Material = _mat(Color(0.90, 0.72, 0.28), 0.28, 0.75, 0.5)
	var horn_mat: Material = _mat(Color(0.82, 0.74, 0.56), 0.45, 0.05)
	var eye_mat: Material = _mat(Color(1.0, 0.75, 0.20), 0.12, 0.0, 2.6)
	var mane_mat: StandardMaterial3D = MaterialsRealistic.pbr("wool", Color(0.92, 0.68, 0.22), 5.0, 1.0)
	mane_mat.rim_enabled = true
	mane_mat.rim = 0.8
	# Cuerpo serpenteante: esferas encadenadas con escamas (sin cajas)
	var body_pts: Array = [
		[Vector3(0, 1.62, 0.95), 0.62],
		[Vector3(0, 1.58, 0.25), 0.74],
		[Vector3(0, 1.52, -0.55), 0.72],
		[Vector3(0, 1.48, -1.35), 0.64],
		[Vector3(0, 1.44, -2.05), 0.52],
	]
	for bp: Array in body_pts:
		var seg: MeshInstance3D = _sph(model_root, float(bp[1]), bp[0] as Vector3, scale_mat)
		seg.scale = Vector3(1.0, 0.92, 1.05)
	# Vientre de placas (esferas aplanadas crema bajo el cuerpo)
	for bp2: Array in body_pts:
		var belly_seg: MeshInstance3D = _sph(model_root, float(bp2[1]) * 0.82, (bp2[0] as Vector3) + Vector3(0, -0.30, 0.08), belly_mat)
		belly_seg.scale = Vector3(0.82, 0.55, 1.0)
	# Cuello ascendente segmentado hacia la cabeza
	var neck: Node3D = Node3D.new()
	neck.name = "neck"
	neck.position = Vector3(0, 1.75, 1.15)
	model_root.add_child(neck)
	for ni: int in 3:
		var nseg: MeshInstance3D = _sph(neck, 0.48 - float(ni) * 0.07, Vector3(0, 0.35 + float(ni) * 0.42, 0.12 + float(ni) * 0.16), scale_mat)
		nseg.scale = Vector3(1.0, 1.15, 1.0)
	# Cabeza de dragón oriental: cráneo + hocico largo + mandíbulas
	var head: Node3D = Node3D.new()
	head.name = "head"
	head.position = Vector3(0, 3.05, 1.95)
	model_root.add_child(head)
	var skull_d: MeshInstance3D = _sph(head, 0.46, Vector3.ZERO, scale_mat)
	skull_d.scale = Vector3(0.92, 0.85, 1.25)
	# Hocico superior alargado
	var snout_d: MeshInstance3D = _box(head, Vector3(0.58, 0.34, 0.85), Vector3(0, -0.06, 0.72), scale_mat)
	snout_d.rotation_degrees = Vector3(4, 0, 0)
	# Mandíbula inferior articulada (pivote para rugir)
	var jaw_pivot: Node3D = Node3D.new()
	jaw_pivot.name = "jaw"
	jaw_pivot.position = Vector3(0, -0.28, -0.10)
	head.add_child(jaw_pivot)
	_box(jaw_pivot, Vector3(0.52, 0.16, 0.95), Vector3(0, -0.06, 0.55), belly_mat)
	# Dientes/colmillos superiores e inferiores
	for txi: int in 6:
		var tx: float = -0.20 + float(txi) * 0.08
		if txi == 0 or txi == 5:
			var big_fang: MeshInstance3D = _cyl(head, 0.001, 0.035, 0.34, Vector3(tx * 1.25, -0.38, 1.02), horn_mat, 6)
			big_fang.rotation_degrees = Vector3(180, 0, 0)
		else:
			var small_tooth: MeshInstance3D = _cyl(head, 0.001, 0.022, 0.16, Vector3(tx, -0.30, 0.95), horn_mat, 6)
			small_tooth.rotation_degrees = Vector3(180, 0, 0)
	# Fosas nasales con esfera dorada (perlas del dragón)
	for sx: float in [-1.0, 1.0]:
		_sph(head, 0.075, Vector3(sx * 0.16, 0.10, 1.08), gold_mat)
		# Cuernos de hueso ramificados hacia atrás
		var horn_main: MeshInstance3D = _cyl(head, 0.001, 0.085, 0.95, Vector3(sx * 0.30, 0.45, -0.38), horn_mat, 8)
		horn_main.rotation_degrees = Vector3(-42, 0, sx * -14.0)
		var horn_branch: MeshInstance3D = _cyl(head, 0.001, 0.045, 0.45, Vector3(sx * 0.38, 0.55, -0.55), horn_mat, 6)
		horn_branch.rotation_degrees = Vector3(-15, 0, sx * -38.0)
	# Ojos dorados abultados con ceja de escama
	for sx2: float in [-1.0, 1.0]:
		var eye_d: MeshInstance3D = _sph(head, 0.11, Vector3(sx2 * 0.32, 0.18, 0.42), eye_mat)
		eye_d.scale = Vector3(1.0, 0.85, 0.7)
		var brow_d: MeshInstance3D = _box(head, Vector3(0.30, 0.09, 0.16), Vector3(sx2 * 0.30, 0.34, 0.40), scale_mat)
		brow_d.rotation_degrees = Vector3(0, sx2 * -18.0, sx2 * -10.0)
	# Melena densa: mechones cónicos dorados
	for mi2: int in 7:
		var mang: float = lerpf(-0.9, 0.9, float(mi2) / 6.0)
		var mech: MeshInstance3D = _cyl(head, 0.001, 0.09, 0.65, Vector3(sin(mang) * 0.55, 0.18 - absf(mang) * 0.25, -0.48), mane_mat, 7)
		mech.rotation_degrees = Vector3(-28, 0, rad_to_deg(mang) * 0.7)
	# Barba de dragón bajo el hocico
	for bi2: int in 3:
		var bx: float = -0.12 + float(bi2) * 0.12
		var beard_strand: MeshInstance3D = _cyl(head, 0.001, 0.035, 0.45, Vector3(bx, -0.48, 0.72), mane_mat, 6)
		beard_strand.rotation_degrees = Vector3(168, 0, bx * 60.0)
	# Bigotes largos y curvados (cadena de segmentos)
	for sx3: float in [-1.0, 1.0]:
		var wseg: int = 4
		var wbase: Vector3 = Vector3(sx3 * 0.28, -0.05, 1.05)
		for wi2: int in wseg:
			var wt: float = float(wi2) / float(wseg)
			var wpos: Vector3 = wbase + Vector3(sx3 * wt * 0.85, sin(wt * PI) * 0.18 - wt * 0.25, wt * 0.30)
			var wpart: MeshInstance3D = _cyl(head, 0.012 - wt * 0.006, 0.016 - wt * 0.007, 0.30, wpos, horn_mat, 6)
			wpart.rotation_degrees = Vector3(55.0 + wt * 30.0, 0, sx3 * (55.0 - wt * 35.0))
	# Patas poderosas con articulación y garras de 4 dedos
	for i: int in 4:
		var px: float = -0.58 if i % 2 == 0 else 0.58
		var pz: float = 0.80 if i < 2 else -1.30
		var leg: Node3D = Node3D.new()
		leg.name = "leg_%d" % i
		leg.position = Vector3(px, 1.25, pz)
		model_root.add_child(leg)
		_cyl(leg, 0.17, 0.24, 0.85, Vector3(0, -0.42, 0), scale_mat, 12)
		_sph(leg, 0.20, Vector3(0, -0.85, 0.03), belly_mat)
		# Mano con 4 dedos y garras doradas
		for gi2: int in 4:
			var gang: float = lerpf(-0.55, 0.55, float(gi2) / 3.0)
			var finger_d: MeshInstance3D = _cyl(leg, 0.045, 0.06, 0.38, Vector3(sin(gang) * 0.20, -1.12, 0.14 + cos(gang) * 0.08), scale_mat, 8)
			finger_d.rotation_degrees = Vector3(18, rad_to_deg(gang), 0)
			var claw_d: MeshInstance3D = _cyl(leg, 0.001, 0.030, 0.22, Vector3(sin(gang) * 0.28, -1.24, 0.30 + cos(gang) * 0.08), gold_mat, 6)
			claw_d.rotation_degrees = Vector3(58, rad_to_deg(gang), 0)
	# Cola larga serpenteante con penacho de melena
	var tail: Node3D = Node3D.new()
	tail.name = "tail"
	tail.position = Vector3(0, 1.45, -2.35)
	model_root.add_child(tail)
	for ti: int in 4:
		var tr2: float = lerpf(0.46, 0.16, float(ti) / 3.0)
		var tseg: MeshInstance3D = _sph(tail, tr2, Vector3(0, 0.10 + float(ti) * 0.28, -0.55 - float(ti) * 0.75), scale_mat)
		tseg.scale = Vector3(1.0, 0.9, 1.25)
	# Penacho final (mechones)
	for pi3: int in 5:
		var pang: float = float(pi3) * TAU / 5.0
		var plume: MeshInstance3D = _cyl(tail, 0.001, 0.07, 0.70, Vector3(cos(pang) * 0.18, 1.25, -3.55), mane_mat, 6)
		plume.rotation_degrees = Vector3(-35.0 + sin(pang) * 18.0, 0, cos(pang) * 22.0)
	# Cresta dorsal de placas doradas a lo largo del cuerpo
	var crest_pts: Array[Vector3] = [
		Vector3(0, 2.30, 0.95), Vector3(0, 2.38, 0.25), Vector3(0, 2.32, -0.55),
		Vector3(0, 2.22, -1.35), Vector3(0, 2.05, -2.05),
	]
	for cp: Vector3 in crest_pts:
		var spike_d: MeshInstance3D = _cyl(model_root, 0.001, 0.15, 0.60, cp, gold_mat, 6)
		spike_d.scale = Vector3(0.45, 1.0, 1.0)
		spike_d.rotation_degrees = Vector3(-16, 0, 0)


func is_dead() -> bool:
	return dead


func get_hp_fraction() -> float:
	return clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)


func take_damage(amount: float, from_position: Vector3 = Vector3.ZERO) -> void:
	if dead:
		return
	hp -= amount
	_flash_hit()
	if hp <= 0.0:
		_die(from_position)
		return
	# Retroceso leve
	var away: Vector3 = global_position - from_position
	away.y = 0.0
	if away.length() > 0.01:
		global_position += away.normalized() * 0.25


func _flash_hit() -> void:
	var tween: Tween = create_tween()
	for mi_v: Variant in hit_flash_meshes:
		var mi: MeshInstance3D = mi_v as MeshInstance3D
		if mi != null and mi.material_override is StandardMaterial3D:
			var mat: StandardMaterial3D = mi.material_override as StandardMaterial3D
			tween.tween_property(mat, "emission_enabled", true, 0.0)
			tween.tween_property(mat, "emission", Color(1, 0.3, 0.25), 0.0)
			tween.tween_property(mat, "emission_energy_multiplier", 1.6, 0.04)
			tween.tween_property(mat, "emission_energy_multiplier", 0.0, 0.18)
			tween.tween_property(mat, "emission_enabled", false, 0.0)


func _die(from_position: Vector3) -> void:
	dead = true
	remove_from_group("enemies")
	var gs: Node = get_tree().root.get_node_or_null("GameSystem")
	if gs != null:
		gs.call("gain_xp", xp_reward)
		gs.call("add_gold", gold_reward)
	var qm: Node = get_tree().root.get_node_or_null("QuestManager")
	if qm != null:
		var qkind: String = "boss" if kind == "long" else "kill"
		var qtarget: String = "long" if kind == "long" else kind
		qm.call("report_progress", qkind, qtarget, 1)
	died.emit(kind)
	# Caída dramática
	var tween: Tween = create_tween()
	tween.tween_property(model_root, "rotation:x", deg_to_rad(-88.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(model_root, "position:y", -0.25, 0.3)
	await get_tree().create_timer(2.2).timeout
	if is_instance_valid(self):
		queue_free()


func _physics_process(delta: float) -> void:
	if dead:
		return
	# --- Sueño por distancia: lejos del jugador, casi cero costo ---
	_sleep_check_t -= delta
	var player_cached: Node3D = player_ref if is_instance_valid(player_ref) else _find_player()
	if player_cached != null and _sleep_check_t <= 0.0:
		_sleep_check_t = SLEEP_CHECK_INTERVAL
		var d_sleep: float = global_position.distance_to(player_cached.global_position)
		_sleeping = d_sleep > SLEEP_DIST
	if _sleeping:
		velocity = Vector3.ZERO
		return
	_time += delta
	if _attack_timer > 0.0:
		_attack_timer -= delta
	var player: Node3D = player_cached
	var to_player: Vector3 = Vector3.ZERO
	var dist_to_player: float = INF
	if player != null:
		to_player = player.global_position - global_position
		to_player.y = 0.0
		dist_to_player = to_player.length()

	var move_dir: Vector3 = Vector3.ZERO
	if player != null and dist_to_player <= aggro_range:
		# Perseguir / atacar
		if dist_to_player > attack_range:
			move_dir = to_player.normalized()
			_face_towards(to_player, delta)
		else:
			_face_towards(to_player, delta)
			_try_attack_player(player)
	else:
		# Patrullar alrededor del hogar
		if _patrol_wait > 0.0:
			_patrol_wait -= delta
		else:
			var to_target: Vector3 = _patrol_target - global_position
			to_target.y = 0.0
			if to_target.length() < 0.6:
				_patrol_wait = randf_range(1.2, 3.0)
				_new_patrol_target()
			else:
				move_dir = to_target.normalized()
				_face_towards(to_target, delta)

	velocity.x = move_dir.x * move_speed
	velocity.z = move_dir.z * move_speed
	if kind == "espiritu":
		velocity.y = sin(_time * 2.0) * 0.35
	elif not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = -0.5
	move_and_slide()
	_animate(delta, move_dir.length() > 0.1)


func _find_player() -> Node3D:
	if is_instance_valid(player_ref):
		return player_ref
	var nodes: Array[Node] = get_tree().get_nodes_in_group("player")
	if nodes.size() > 0:
		player_ref = nodes[0] as Node3D
		return player_ref
	return null


func _new_patrol_target() -> void:
	var ang: float = randf() * TAU
	var dist: float = randf_range(1.0, patrol_radius)
	_patrol_target = home_position + Vector3(cos(ang) * dist, 0, sin(ang) * dist)


func _face_towards(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.01:
		return
	var target_yaw: float = atan2(dir.x, dir.z)
	model_root.rotation.y = lerp_angle(model_root.rotation.y, target_yaw, clampf(6.0 * delta, 0.0, 1.0))


func _try_attack_player(player: Node3D) -> void:
	if _attack_timer > 0.0:
		return
	_attack_timer = attack_cooldown
	# Animación de ataque por tipo
	_animate_attack_lunge()
	if player.has_method("take_damage"):
		player.call("take_damage", damage)


func _animate_attack_lunge() -> void:
	var tween: Tween = create_tween()
	var start_pos: Vector3 = model_root.position
	tween.tween_property(model_root, "position:z", 0.35, 0.12)
	tween.tween_property(model_root, "position", start_pos, 0.25)
	if kind == "golem":
		var arm: Node3D = model_root.get_node_or_null("brazo_der") as Node3D
		if arm != null:
			var tw2: Tween = create_tween()
			tw2.tween_property(arm, "rotation:x", deg_to_rad(-110.0), 0.18)
			tw2.tween_property(arm, "rotation:x", deg_to_rad(20.0), 0.16)
			tw2.tween_property(arm, "rotation:x", 0.0, 0.3)
	elif kind == "lobo":
		var head: Node3D = model_root.get_node_or_null("head") as Node3D
		if head != null:
			var tw3: Tween = create_tween()
			tw3.tween_property(head, "rotation:x", deg_to_rad(18.0), 0.15)
			tw3.tween_property(head, "rotation:x", 0.0, 0.3)


func _animate(delta: float, moving: bool) -> void:
	# Versión optimizada: todo desde caché, cero búsquedas por frame.
	if kind == "lobo":
		if moving:
			_anim_phase += delta * 9.0
			for i: int in _cached_legs.size():
				var leg: Node3D = _cached_legs[i] as Node3D
				var ph: float = _anim_phase + (PI if i == 1 or i == 2 else 0.0)
				leg.rotation.x = sin(ph) * 0.55
		else:
			for lv: Variant in _cached_legs:
				var leg2: Node3D = lv as Node3D
				leg2.rotation.x = lerpf(leg2.rotation.x, 0.0, delta * 8.0)
		if _cached_head != null:
			if not moving:
				_cached_head.position.y = 0.92 + sin(_time * 1.7) * 0.02
				_cached_head.rotation.y = sin(_time * 0.6) * 0.12
			var ear_flat: float = 1.0 if _attack_timer > attack_cooldown * 0.55 else 0.0
			var ear_target_x: float = lerpf(-8.0, -52.0, ear_flat) + sin(_time * 3.1) * 3.0 * (1.0 - ear_flat)
			if _cached_ear_l != null:
				_cached_ear_l.rotation_degrees.x = ear_target_x
			if _cached_ear_r != null:
				_cached_ear_r.rotation_degrees.x = ear_target_x
		if _cached_tail != null:
			_cached_tail.rotation.y = sin(_time * 1.3) * (0.25 if moving else 0.12)
			_cached_tail.rotation.x = lerpf(_cached_tail.rotation.x, 0.18 if _attack_timer > 0.0 else 0.0, delta * 4.0)
	elif kind == "golem":
		if moving:
			_anim_phase += delta * 3.2
			var swing: float = sin(_anim_phase) * 0.35
			if _cached_brazos.size() >= 2:
				(_cached_brazos[0] as Node3D).rotation.x = -swing
				(_cached_brazos[1] as Node3D).rotation.x = swing
			if _cached_piernas.size() >= 2:
				(_cached_piernas[0] as Node3D).rotation.x = swing * 0.7
				(_cached_piernas[1] as Node3D).rotation.x = -swing * 0.7
		else:
			for bv: Variant in _cached_brazos:
				var bp: Node3D = bv as Node3D
				bp.rotation.x = lerpf(bp.rotation.x, 0.0, delta * 5.0)
			for pv: Variant in _cached_piernas:
				var pp: Node3D = pv as Node3D
				pp.rotation.x = lerpf(pp.rotation.x, 0.0, delta * 5.0)
	elif kind == "espiritu":
		model_root.position.y = sin(_time * 2.2) * 0.12
		if _cached_brazos.size() >= 2:
			(_cached_brazos[0] as Node3D).rotation.x = sin(_time * 1.8) * 0.3 - 0.3
			(_cached_brazos[1] as Node3D).rotation.x = sin(_time * 1.8 + PI) * 0.3 - 0.3
	elif kind == "long":
		var hp_frac: float = get_hp_fraction()
		var rage: float = 1.0 if hp_frac > 0.35 else 1.5
		if _cached_tail != null:
			_cached_tail.rotation.y = sin(_time * 1.4 * rage) * 0.18
		if _cached_neck != null:
			_cached_neck.rotation.x = sin(_time * 0.9 * rage) * 0.05
		if _cached_head != null:
			if _cached_jaw != null:
				var jaw_open: float = 0.04
				if _attack_timer > attack_cooldown * 0.7:
					jaw_open = 0.38
				elif hp_frac <= 0.35:
					jaw_open = 0.16 + sin(_time * 2.2) * 0.05
				_cached_jaw.rotation.x = lerpf(_cached_jaw.rotation.x, jaw_open, delta * 7.0)
			if _attack_timer > attack_cooldown * 0.7:
				_cached_head.rotation.x = lerpf(_cached_head.rotation.x, deg_to_rad(-10.0), delta * 5.0)
			else:
				_cached_head.rotation.x = lerpf(_cached_head.rotation.x, 0.0, delta * 4.0)
		if moving:
			_anim_phase += delta * 5.0 * rage
			for i: int in 4:
				var leg3: Node3D = model_root.get_node_or_null("leg_%d" % i) as Node3D
				if leg3 != null:
					var ph2: float = _anim_phase + (PI if i == 1 or i == 2 else 0.0)
					leg3.rotation.x = sin(ph2) * 0.4
