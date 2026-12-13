class_name ExoticFlora
extends Node3D

## Plantas exóticas isekai interactivas:
## - seta_gigante: hongo luminoso decorativo con luz propia (harvestable: da madera/piedra rara)
## - carnivora: planta enemiga que muerde (grupo enemies, tipo "carnivora")
## - slime: enemigo gelatinoso que salta hacia el jugador (grupo enemies, tipo "slime")
## - flor_cristal / fruto_mana: pickups especiales (grupo pickups vía Pickup)
## - cactus_desierto / roca_volcanica: props cosechables (madera/piedra)

var flora_kind: String = "seta_gigante"
var max_hp: float = 80.0
var hp: float = 80.0
var damage: float = 14.0
var is_enemy: bool = false
var is_harvestable: bool = false
var harvest_material: String = "madera"
var harvest_per_hit: int = 3
var harvest_total: int = 18

var _time: float = 0.0
var _dist_check_t: float = 0.0
var _awake: bool = true
var _cached_stalk: Node3D
var _cached_head: Node3D
var _cached_jaw: Node3D
var _cached_body: MeshInstance3D
var _hit_flash: Array = []
var _bite_timer: float = 0.0
var _jump_timer: float = 0.0
var _jump_vel: Vector3 = Vector3.ZERO
var _ground_y: float = 0.0
var _base_pos: Vector3 = Vector3.ZERO
var _dead: bool = false
var _cap_node: Node3D


func setup(p_kind: String) -> void:
	flora_kind = p_kind
	match flora_kind:
		"carnivora":
			max_hp = 90.0
			damage = 18.0
			is_enemy = true
		"slime":
			max_hp = 60.0
			damage = 12.0
			is_enemy = true
		"seta_gigante":
			max_hp = 120.0
			is_harvestable = true
			harvest_material = "madera"
		"cactus":
			max_hp = 70.0
			is_harvestable = true
			harvest_material = "madera"
		"roca_volcanica":
			max_hp = 200.0
			is_harvestable = true
			harvest_material = "piedra"
			harvest_per_hit = 5
			harvest_total = 40
	hp = max_hp


func _ready() -> void:
	_ground_y = global_position.y
	_base_pos = global_position
	col_layer_setup()
	_build()


func col_layer_setup() -> void:
	pass


func _build() -> void:
	match flora_kind:
		"seta_gigante":
			_build_giant_mushroom()
		"carnivora":
			add_to_group("enemies")
			_build_carnivorous()
		"slime":
			add_to_group("enemies")
			_build_slime()
		"cactus":
			_build_cactus()
		"roca_volcanica":
			_build_volcanic_rock()
		_:
			_build_giant_mushroom()


func _mat(color: Color, rough: float = 0.8, metal: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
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
	_hit_flash.append(mi)
	return mi


func _cyl(parent: Node, tr: float, br: float, h: float, pos: Vector3, mat: Material, segs: int = 12) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_cylinder(tr, br, h, pos, mat)
	var cm: CylinderMesh = mi.mesh as CylinderMesh
	if cm != null:
		cm.radial_segments = segs
	parent.add_child(mi)
	_hit_flash.append(mi)
	return mi


func _sph(parent: Node, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_sphere(r, pos, mat)
	parent.add_child(mi)
	_hit_flash.append(mi)
	return mi


func _add_collision(radius: float, height: float, center_y: float) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, center_y, 0)
	body.add_child(col)
	body.set_meta("flora_owner", self)
	body.add_to_group("harvestables")
	body.set_meta("harvest_material", harvest_material)
	body.set_meta("flora_root", self)
	add_child(body)
	# El cuerpo físico debe poder recibir clics (melee/hitscan cruza por grupo)
	body.collision_layer = 1


func get_harvest_material() -> String:
	return harvest_material


func _build_giant_mushroom() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(absf(_base_pos.x * 13.7 + _base_pos.z * 7.3)) + 7
	var stem_h: float = rng.randf_range(2.6, 4.2)
	var cap_r: float = rng.randf_range(1.4, 2.1)
	var stem_mat: Material = _mat(Color(0.92, 0.85, 0.72), 0.85)
	var cap_colors: Array[Color] = [
		Color(0.55, 0.30, 0.85, 0.95),
		Color(0.20, 0.75, 0.80, 0.95),
		Color(0.95, 0.45, 0.65, 0.95),
		Color(0.35, 0.85, 0.45, 0.95),
	]
	var cap_col: Color = cap_colors[rng.randi() % cap_colors.size()]
	var cap_mat: StandardMaterial3D = _mat(cap_col, 0.45, 0.0, 1.1)
	cap_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Tallo curvado (segmentos)
	var stem: Node3D = Node3D.new()
	stem.name = "stem"
	add_child(stem)
	var segs: int = 4
	for i: int in segs:
		var t: float = float(i) / float(segs)
		var seg_y: float = stem_h * (t + 0.5 / float(segs))
		var seg_r: float = lerpf(0.42, 0.26, t)
		var off_x: float = sin(t * 1.4) * 0.18
		_cyl(stem, seg_r * 0.92, seg_r, stem_h / float(segs) + 0.06, Vector3(off_x, seg_y, 0), stem_mat, 14)
	# Sombrero: media esfera achatada con borde ondulado (esferas pequeñas)
	_cap_node = Node3D.new()
	_cap_node.name = "cap"
	_cap_node.position = Vector3(sin(1.4) * 0.18, stem_h + 0.15, 0)
	add_child(_cap_node)
	var cap: MeshInstance3D = _cyl(_cap_node, cap_r * 0.25, cap_r, cap_r * 0.55, Vector3(0, cap_r * 0.12, 0), cap_mat, 20)
	# Manchas luminosas en el sombrero
	var spot_mat: Material = _mat(Color(1.0, 1.0, 0.85), 0.3, 0.0, 2.2)
	for si: int in 6:
		var sang: float = float(si) * TAU / 6.0 + rng.randf_range(-0.3, 0.3)
		var sr: float = cap_r * rng.randf_range(0.45, 0.8)
		_sph(_cap_node, 0.09, Vector3(cos(sang) * sr, cap_r * 0.30, sin(sang) * sr), spot_mat)
	# Agallas bajo el sombrero (disco claro)
	_cyl(_cap_node, cap_r * 0.92, cap_r * 0.92, 0.08, Vector3(0, -cap_r * 0.10, 0), _mat(Color(0.95, 0.90, 0.80), 0.9), 20)
	# Anillo luminoso + luz pulsante
	var ring_mat: Material = _mat(cap_col.lightened(0.3), 0.4, 0.0, 1.8)
	var ring: MeshInstance3D = _cyl(stem, 0.34, 0.40, 0.14, Vector3(0.10, stem_h * 0.55, 0), ring_mat, 16)
	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0, stem_h + 0.4, 0)
	light.light_color = cap_col.lightened(0.2)
	light.light_energy = 1.2
	light.omni_range = 9.0
	light.shadow_enabled = false
	add_child(light)
	_add_collision(0.55, stem_h, stem_h * 0.5)


func _build_carnivorous() -> void:
	# Boca con dientes, lengua y tallo que se balancea; muerde al acercarse.
	var stem_mat: Material = _mat(Color(0.22, 0.52, 0.20), 0.8)
	var leaf_mat: Material = _mat(Color(0.30, 0.65, 0.22), 0.7)
	var mouth_mat: Material = _mat(Color(0.78, 0.16, 0.22), 0.55, 0.0, 0.5)
	var tooth_mat: Material = _mat(Color(0.96, 0.94, 0.88), 0.35)
	# Base bulbosa
	_sph(self, 0.55, Vector3(0, 0.35, 0), stem_mat)
	# Tallo inclinado
	var stalk: Node3D = Node3D.new()
	stalk.name = "stalk"
	stalk.position = Vector3(0, 0.4, 0)
	add_child(stalk)
	_cyl(stalk, 0.10, 0.16, 1.1, Vector3(0, 0.55, 0), stem_mat, 10)
	# Cabeza-boca (pivote para morder)
	var head_p: Node3D = Node3D.new()
	head_p.name = "mouth_head"
	head_p.position = Vector3(0, 1.15, 0)
	stalk.add_child(head_p)
	# Mandíbula superior e inferior (mitades de esfera achatadas)
	var upper: MeshInstance3D = _sph(head_p, 0.42, Vector3(0, 0.10, 0.08), leaf_mat)
	upper.scale = Vector3(1.05, 0.45, 1.15)
	var lower: Node3D = Node3D.new()
	lower.name = "jaw_lower"
	lower.position = Vector3(0, -0.05, -0.15)
	head_p.add_child(lower)
	var lower_m: MeshInstance3D = _sph(lower, 0.38, Vector3(0, -0.06, 0.20), leaf_mat)
	lower_m.scale = Vector3(1.0, 0.40, 1.10)
	# Interior rojo
	var inner_u: MeshInstance3D = _sph(head_p, 0.34, Vector3(0, 0.02, 0.08), mouth_mat)
	inner_u.scale = Vector3(0.95, 0.30, 1.05)
	# Lengua
	var tongue: MeshInstance3D = _box(lower, Vector3(0.22, 0.05, 0.34), Vector3(0, 0.02, 0.22), _mat(Color(0.90, 0.30, 0.38), 0.45))
	# Dientes cónicos bordeando ambas mandíbulas
	for di: int in 10:
		var dang: float = lerpf(-1.15, 1.15, float(di) / 9.0)
		var dx: float = sin(dang) * 0.38
		var dz: float = cos(dang) * 0.42 + 0.08
		var tooth_u: MeshInstance3D = _cyl(head_p, 0.001, 0.028, 0.14, Vector3(dx, -0.04, dz), tooth_mat, 6)
		tooth_u.rotation_degrees = Vector3(180, 0, 0)
		var tooth_l: MeshInstance3D = _cyl(lower, 0.001, 0.024, 0.12, Vector3(dx * 0.95, 0.06, dz), tooth_mat, 6)
		tooth_l.rotation_degrees = Vector3(0, 0, 0)
	# Ojos brillantes en el tallo
	var eye_mat: Material = _mat(Color(1.0, 0.85, 0.20), 0.2, 0.0, 2.0)
	for sx: float in [-1.0, 1.0]:
		_sph(stalk, 0.055, Vector3(sx * 0.11, 0.95, 0.10), eye_mat)
	_add_collision(0.65, 1.6, 0.8)


func _build_slime() -> void:
	var gel_mat: StandardMaterial3D = _mat(Color(0.30, 0.95, 0.55, 0.72), 0.15, 0.0, 0.9)
	gel_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gel_mat.clearcoat_enabled = true
	gel_mat.clearcoat = 1.0
	gel_mat.clearcoat_roughness = 0.1
	var body: MeshInstance3D = _sph(self, 0.55, Vector3(0, 0.45, 0), gel_mat)
	body.name = "slime_body"
	body.scale = Vector3(1.0, 0.82, 1.0)
	# Núcleo brillante
	var core_mat: Material = _mat(Color(0.55, 1.0, 0.70), 0.3, 0.0, 2.4)
	_sph(self, 0.22, Vector3(0, 0.48, 0), core_mat)
	# Ojos y boca
	var dark: Material = _mat(Color(0.05, 0.12, 0.08), 0.3)
	for sx: float in [-1.0, 1.0]:
		var eye_s: MeshInstance3D = _sph(self, 0.075, Vector3(sx * 0.19, 0.62, 0.46), dark)
		eye_s.scale = Vector3(1.0, 1.25, 0.6)
		var brow_s: MeshInstance3D = _box(self, Vector3(0.13, 0.03, 0.03), Vector3(sx * 0.19, 0.76, 0.47), dark)
		brow_s.rotation_degrees = Vector3(0, 0, sx * -22.0)
	var mouth_s: MeshInstance3D = _box(self, Vector3(0.16, 0.05, 0.03), Vector3(0, 0.42, 0.52), dark)
	# Burbujas internas
	var bub_mat: Material = _mat(Color(0.85, 1.0, 0.90, 0.8), 0.2, 0.0, 1.2)
	bub_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for bi: int in 4:
		_sph(self, 0.06, Vector3(sin(float(bi) * 2.1) * 0.30, 0.35 + float(bi % 2) * 0.22, cos(float(bi) * 1.7) * 0.28), bub_mat)
	_add_collision(0.55, 0.95, 0.48)


func _build_cactus() -> void:
	var skin_mat: Material = _mat(Color(0.24, 0.55, 0.28), 0.7)
	var spine_mat: Material = _mat(Color(0.95, 0.92, 0.80), 0.6)
	_sph(self, 0.42, Vector3(0, 0.35, 0), skin_mat)
	var trunk: MeshInstance3D = _cyl(self, 0.30, 0.38, 1.7, Vector3(0, 1.15, 0), skin_mat, 14)
	_sph(self, 0.30, Vector3(0, 1.98, 0), skin_mat)
	# Brazos en Y
	for sx: float in [-1.0, 1.0]:
		_cyl(self, 0.11, 0.14, 0.55, Vector3(sx * 0.48, 1.05, 0), skin_mat, 10)
		_cyl(self, 0.10, 0.12, 0.65, Vector3(sx * 0.55, 1.45, 0), skin_mat, 10)
		_sph(self, 0.10, Vector3(sx * 0.55, 1.76, 0), skin_mat)
	# Espinas (puntos)
	for si2: int in 10:
		var sang2: float = float(si2) * TAU / 5.0
		var sy: float = 0.7 + float(si2 % 5) * 0.32
		_cyl(self, 0.001, 0.012, 0.07, Vector3(cos(sang2) * 0.36, sy, sin(sang2) * 0.36), spine_mat, 4)
	# Flor en la punta
	_sph(self, 0.10, Vector3(0, 2.28, 0), _mat(Color(0.95, 0.45, 0.70), 0.5, 0.0, 0.8))
	_add_collision(0.45, 2.0, 1.0)


func _build_volcanic_rock() -> void:
	var rock_mat: Material = MaterialsRealistic.pbr("volc_rock", Color(0.55, 0.50, 0.48), 1.4, 1.0)
	var main: MeshInstance3D = _sph(self, 1.0, Vector3(0, 0.55, 0), rock_mat)
	main.scale = Vector3(1.25, 0.9, 1.05)
	var sec: MeshInstance3D = _sph(self, 0.62, Vector3(0.75, 0.32, 0.35), rock_mat)
	sec.scale = Vector3(1.1, 0.8, 1.0)
	# Grieta de lava
	var lava_mat: Material = _mat(Color(1.0, 0.38, 0.06), 0.4, 0.0, 2.6)
	var crack: MeshInstance3D = _box(self, Vector3(0.09, 0.5, 1.1), Vector3(0.1, 0.75, 0.45), lava_mat)
	crack.rotation_degrees = Vector3(12, 18, 8)
	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0, 1.0, 0.4)
	light.light_color = Color(1.0, 0.45, 0.12)
	light.light_energy = 0.9
	light.omni_range = 6.0
	light.shadow_enabled = false
	add_child(light)
	_add_collision(1.0, 1.5, 0.75)


func is_dead() -> bool:
	return _dead


func get_hp_fraction() -> float:
	return clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)


## Recibe daño (melee, Corte de Qi, blaster...). Los harvestables dan materiales.
func take_damage(amount: float, from_position: Vector3 = Vector3.ZERO) -> void:
	if _dead:
		return
	hp -= amount
	_flash()
	if is_enemy:
		# Las plantas carnívoras y slimes reaccionan: se giran hacia el atacante
		var head_p2: Node3D = get_node_or_null("stalk/mouth_head") as Node3D
		if head_p2 != null:
			var tw: Tween = create_tween()
			tw.tween_property(head_p2, "rotation:x", deg_to_rad(14.0), 0.1)
			tw.tween_property(head_p2, "rotation:x", 0.0, 0.3)
	if is_harvestable:
		_give_harvest(harvest_per_hit)
		_shake()
	if hp <= 0.0:
		_die(from_position)


func _give_harvest(amount: int) -> void:
	var gs: Node = get_tree().root.get_node_or_null("GameSystem")
	if gs != null:
		gs.call("add_material", harvest_material, amount)


func _flash() -> void:
	var tween: Tween = create_tween()
	for v: Variant in _hit_flash:
		var mi: MeshInstance3D = v as MeshInstance3D
		if mi != null and mi.material_override is StandardMaterial3D:
			var m: StandardMaterial3D = mi.material_override as StandardMaterial3D
			tween.tween_property(m, "emission_enabled", true, 0.0)
			tween.tween_property(m, "emission", Color(1, 0.92, 0.55), 0.0)
			tween.tween_property(m, "emission_energy_multiplier", 1.4, 0.03)
			tween.tween_property(m, "emission_energy_multiplier", 0.0, 0.16)
			tween.tween_property(m, "emission_enabled", false, 0.0)


func _shake() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(self, "rotation:z", deg_to_rad(2.5), 0.05)
	tween.tween_property(self, "rotation:z", deg_to_rad(-2.0), 0.08)
	tween.tween_property(self, "rotation:z", 0.0, 0.1)


func _die(from_position: Vector3) -> void:
	_dead = true
	if is_enemy:
		remove_from_group("enemies")
		var gs: Node = get_tree().root.get_node_or_null("GameSystem")
		if gs != null:
			var xp_amt: int = 55 if flora_kind == "carnivora" else 40
			gs.call("gain_xp", xp_amt)
			gs.call("add_gold", 18 if flora_kind == "carnivora" else 12)
		var qm: Node = get_tree().root.get_node_or_null("QuestManager")
		if qm != null:
			qm.call("report_progress", "kill", flora_kind, 1)
	else:
		# Harvestable agotado: bonus final y cae
		_give_harvest(harvest_total / 3)
	# Caída / disolución
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


func _process(delta: float) -> void:
	if _dead:
		return
	# Dormir lejos del jugador (chequeo cada 0.5 s, costo despreciable)
	_dist_check_t -= delta
	if _dist_check_t <= 0.0:
		_dist_check_t = 0.5
		var pl: Node3D = _find_player()
		_awake = pl == null or global_position.distance_to(pl.global_position) < 45.0
	if not _awake:
		return
	_time += delta
	match flora_kind:
		"seta_gigante":
			# Balanceo suave del sombrero + luz pulsante
			if _cap_node != null:
				_cap_node.rotation.z = sin(_time * 0.7 + _ground_y) * 0.03
				_cap_node.rotation.x = cos(_time * 0.55) * 0.02
		"carnivora":
			_process_carnivorous(delta)
		"slime":
			_process_slime(delta)


static var _player_cache: Node3D


static func _cached_player(tree: SceneTree) -> Node3D:
	if is_instance_valid(_player_cache):
		return _player_cache
	var players: Array[Node] = tree.get_nodes_in_group("player")
	if players.size() > 0:
		_player_cache = players[0] as Node3D
		return _player_cache
	return null


func _find_player() -> Node3D:
	return _cached_player(get_tree())


func _process_carnivorous(delta: float) -> void:
	var stalk: Node3D = get_node_or_null("stalk") as Node3D
	var head_p: Node3D = get_node_or_null("stalk/mouth_head") as Node3D
	var jaw: Node3D = get_node_or_null("stalk/mouth_head/jaw_lower") as Node3D
	if stalk == null or head_p == null:
		return
	# Balanceo buscando presa
	stalk.rotation.z = sin(_time * 1.1) * 0.10
	stalk.rotation.x = cos(_time * 0.9) * 0.06
	var player: Node3D = _find_player()
	var dist: float = INF
	var to_player: Vector3 = Vector3.ZERO
	if player != null:
		to_player = player.global_position - global_position
		to_player.y = 0.0
		dist = to_player.length()
	# Orientar la cabeza hacia el jugador si está cerca
	if dist < 14.0 and to_player.length() > 0.1:
		var target_yaw: float = atan2(to_player.x, to_player.z)
		head_p.rotation.y = lerp_angle(head_p.rotation.y, target_yaw - rotation.y, clampf(3.0 * delta, 0.0, 1.0))
	# Mordida: abre y cierra mandíbula; daña si está en rango
	_bite_timer -= delta
	var jaw_open: float = 0.25 + sin(_time * 2.2) * 0.12
	if dist < 3.2 and _bite_timer <= 0.0:
		_bite_timer = 1.4
		jaw_open = 0.65
		if player != null and player.has_method("take_damage"):
			player.call("take_damage", damage)
	elif dist < 6.0:
		jaw_open = 0.45
	if jaw != null:
		jaw.rotation.x = lerpf(jaw.rotation.x, jaw_open, delta * 10.0)


func _process_slime(delta: float) -> void:
	var body: MeshInstance3D = get_node_or_null("slime_body") as MeshInstance3D
	# Squash & stretch al saltar
	var squash: float = 1.0
	if _jump_vel.y > 0.5:
		squash = 1.18
	elif global_position.y > _ground_y + 0.05:
		squash = 1.08
	else:
		squash = 0.92 + sin(_time * 6.0) * 0.04
	if body != null:
		body.scale.y = lerpf(body.scale.y, 0.82 * squash, delta * 12.0)
		body.scale.x = lerpf(body.scale.x, 2.0 - 0.82 * squash, delta * 12.0)
		body.scale.z = body.scale.x
	_jump_timer -= delta
	var player: Node3D = _find_player()
	if player == null:
		return
	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	var dist: float = to_player.length()
	# Orientarse
	if dist > 0.1:
		var target_yaw: float = atan2(to_player.x, to_player.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(5.0 * delta, 0.0, 1.0))
	if _jump_timer <= 0.0 and dist < 22.0:
		_jump_timer = randf_range(0.9, 1.5)
		var hop_dir: Vector3 = to_player.normalized() if dist > 2.2 else Vector3.ZERO
		_jump_vel = Vector3(hop_dir.x * 5.5, 6.5, hop_dir.z * 5.5)
	# Física simple del salto con aterrizaje en el terreno
	if _jump_vel.y != 0.0 or global_position.y > _ground_y + 0.01:
		_jump_vel.y -= 18.0 * delta
		global_position += _jump_vel * delta
		if global_position.y <= _ground_y:
			global_position.y = _ground_y
			_jump_vel = Vector3.ZERO
			# Slam al aterrizar cerca del jugador
			if dist < 2.4 and player.has_method("take_damage"):
				player.call("take_damage", damage)
