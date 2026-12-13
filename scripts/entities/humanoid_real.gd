class_name HumanoidReal
extends RefCounted

## Personajes humanoides con proporciones reales (~8 cabezas de alto):
## cabeza/cuello/hombros/cintura definidos, extremidades cónicas con
## articulaciones (hombro/codo/cadera/rodilla), manos/pies con forma,
## vestimenta por capas con telas reales (lino/algodón/denim/lana),
## rostro con ojos/nariz/boca y pelo con volumen. Pivotes animables:
## brazo_izq/brazo_der (hombro), antebrazo_* (codo), pierna_* (cadera),
## pantorrilla_* (rodilla), cabeza, torso.
##
## Reusa la API de HumanoidBuilder (build/animate_walk/animate_idle/make_jian)
## para que jugador y NPCs no cambien de código de animación.

static func _cyl(parent: Node, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material, segs: int = 14) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = h
	mesh.radial_segments = segs
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _sph(parent: Node, r: float, pos: Vector3, mat: Material, seg: int = 18) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = r
	mesh.height = r * 2.0
	mesh.radial_segments = seg
	mesh.rings = maxi(6, seg / 2)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _box(parent: Node, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = HumanoidBuilder.make_box(size, pos, mat)
	parent.add_child(mi)
	return mi


static func _skin_mat(tone: Color) -> StandardMaterial3D:
	# Piel con SSS simulado (Godot 4: subsurface_scattering_enabled)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tone
	mat.roughness = 0.62
	mat.metallic = 0.0
	mat.subsurf_scatter_enabled = true
	mat.subsurf_scatter_strength = 0.35
	mat.subsurf_scatter_skin_mode = true
	return mat


static func _hair_mat(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.55
	mat.metallic = 0.05
	mat.rim_enabled = true
	mat.rim = 0.6
	return mat


static func build(opts: Dictionary) -> Node3D:
	var skin: Color = opts.get("skin", Color(0.93, 0.72, 0.56))
	var hair_c: Color = opts.get("hair", Color(0.08, 0.06, 0.06))
	var robe: Color = opts.get("robe", Color(0.92, 0.90, 0.84))
	var pants_c: Color = opts.get("pants", Color(0.20, 0.22, 0.30))
	var belt_c: Color = opts.get("belt", Color(0.85, 0.65, 0.20))
	var trim_c: Color = opts.get("trim", Color(0.72, 0.55, 0.18))
	var male: bool = bool(opts.get("male", true))
	var scale_factor: float = float(opts.get("scale", 1.0))
	var ears: String = String(opts.get("ears", ""))
	var beard: bool = bool(opts.get("beard", false))
	var buns: bool = bool(opts.get("buns", false))

	var root: Node3D = Node3D.new()
	root.name = "Humanoid"
	root.scale = Vector3.ONE * scale_factor

	# --- Materiales de tela real (CC0 Poly Haven) ---
	var skin_mat: Material = _skin_mat(skin)
	var hair_mat: Material = _hair_mat(hair_c)
	var robe_mat: Material = MaterialsRealistic.linen(robe) if male else MaterialsRealistic.cotton(robe)
	var robe2_mat: Material = MaterialsRealistic.wool(robe.darkened(0.18))
	var pants_mat: Material = MaterialsRealistic.denim(pants_c)
	var belt_mat: Material = MaterialsRealistic.leather(belt_c)
	var trim_mat: Material = HumanoidBuilder.make_material(trim_c, 0.35, 0.55)
	var shoe_mat: Material = MaterialsRealistic.leather(Color(0.18, 0.12, 0.08))
	var wrap_mat: Material = MaterialsRealistic.cotton(Color(0.94, 0.92, 0.86))

	# Proporciones: altura total ~1.78 m. Cabeza ~0.24 m (1/7.4).
	# Suelo 0 -> cadera 0.98 -> hombros 1.48 -> cuello 1.56 -> coronilla 1.80

	# ===== CABEZA =====
	var cabeza: Node3D = Node3D.new()
	cabeza.name = "cabeza"
	cabeza.position = Vector3(0, 1.60, 0)
	# Cuello
	_cyl(cabeza, 0.055, 0.07, 0.12, Vector3(0, -0.05, 0), skin_mat)
	root.add_child(cabeza)
	# Cráneo: esfera escalada (más alta que ancha) + mandíbula
	var skull: MeshInstance3D = _sph(cabeza, 0.115, Vector3(0, 0.09, 0), skin_mat, 22)
	skull.scale = Vector3(0.88, 1.12, 0.96)
	# Cara levemente hacia adelante y abajo
	var face: MeshInstance3D = _sph(cabeza, 0.105, Vector3(0, 0.06, 0.025), skin_mat, 20)
	face.scale = Vector3(0.84, 1.05, 0.92)
	# Mentón / mandíbula
	var jaw: MeshInstance3D = _sph(cabeza, 0.07, Vector3(0, -0.025, 0.045), skin_mat, 16)
	jaw.scale = Vector3(0.9, 0.75, 0.9)
	# Orejas
	for sx: float in [-1.0, 1.0]:
		var ear_m: MeshInstance3D = _sph(cabeza, 0.028, Vector3(sx * 0.102, 0.07, 0), skin_mat, 10)
		ear_m.scale = Vector3(0.5, 1.0, 0.7)
	# Nariz: puente + punta
	_box(cabeza, Vector3(0.022, 0.05, 0.03), Vector3(0, 0.045, 0.115), skin_mat)
	_sph(cabeza, 0.018, Vector3(0, 0.015, 0.125), skin_mat, 10)
	# Ojos: blanco + iris oscuro + brillo especular (materiales)
	var eye_white: Material = _mat_eye_white()
	var iris_mat: Material = _mat_eye_iris()
	for sx2: float in [-1.0, 1.0]:
		var ew: MeshInstance3D = _sph(cabeza, 0.016, Vector3(sx2 * 0.042, 0.075, 0.098), eye_white, 12)
		ew.scale = Vector3(1.15, 0.75, 0.55)
		var ir: MeshInstance3D = _sph(cabeza, 0.009, Vector3(sx2 * 0.042, 0.075, 0.110), iris_mat, 10)
		ir.scale = Vector3(1.0, 1.0, 0.5)
		# Cejas
		var brow: MeshInstance3D = _box(cabeza, Vector3(0.045, 0.008, 0.008), Vector3(sx2 * 0.043, 0.098, 0.102), hair_mat)
		brow.rotation_degrees = Vector3(0, 0, sx2 * -6.0)
	# Boca: labios sutiles
	var lip_mat: Material = HumanoidBuilder.make_material(skin.darkened(0.32).lerp(Color(0.72, 0.36, 0.34), 0.45), 0.45)
	var mouth: MeshInstance3D = _box(cabeza, Vector3(0.045, 0.010, 0.010), Vector3(0, -0.018, 0.105), lip_mat)
	mouth.rotation_degrees = Vector3(6, 0, 0)
	# Pelo: masa superior con escote frontal + caída trasera
	var hair_top: MeshInstance3D = _sph(cabeza, 0.122, Vector3(0, 0.135, -0.018), hair_mat, 22)
	hair_top.scale = Vector3(0.92, 1.02, 1.0)
	var hair_back: MeshInstance3D = _sph(cabeza, 0.118, Vector3(0, 0.06, -0.045), hair_mat, 20)
	hair_back.scale = Vector3(0.90, 1.08, 0.95)
	# Recorte frontal (repone frente con piel ligeramente adelante)
	var hairline: MeshInstance3D = _sph(cabeza, 0.108, Vector3(0, 0.075, 0.045), skin_mat, 18)
	hairline.scale = Vector3(0.86, 1.0, 0.9)
	# Patillas
	for sx3: float in [-1.0, 1.0]:
		_box(cabeza, Vector3(0.018, 0.07, 0.03), Vector3(sx3 * 0.095, 0.05, 0.01), hair_mat)
	if buns:
		# Moño superior con peine/horquilla dorada
		var bun: MeshInstance3D = _sph(cabeza, 0.045, Vector3(0, 0.255, -0.015), hair_mat, 14)
		bun.scale = Vector3(1.0, 0.85, 1.0)
		var pin: MeshInstance3D = _cyl(cabeza, 0.005, 0.005, 0.17, Vector3(0, 0.255, -0.015), trim_mat, 8)
		pin.rotation_degrees = Vector3(0, 0, 90)
		# Coleta corta trasera si es femenino
		if not male:
			_cyl(cabeza, 0.03, 0.045, 0.30, Vector3(0, 0.02, -0.13), hair_mat).rotation_degrees = Vector3(14, 0, 0)
	if ears == "elf":
		for sx4: float in [-1.0, 1.0]:
			var elf_ear: MeshInstance3D = _cyl(cabeza, 0.002, 0.022, 0.17, Vector3(sx4 * 0.135, 0.15, -0.01), skin_mat, 8)
			elf_ear.scale = Vector3(1.0, 1.0, 0.45)
			elf_ear.rotation_degrees = Vector3(0, 0, sx4 * -32.0)
	elif ears == "kitsune":
		for sx5: float in [-1.0, 1.0]:
			var fox_ear: MeshInstance3D = _cyl(cabeza, 0.002, 0.042, 0.17, Vector3(sx5 * 0.085, 0.24, -0.02), hair_mat, 8)
			fox_ear.scale = Vector3(1.0, 1.0, 0.55)
			fox_ear.rotation_degrees = Vector3(0, 0, sx5 * -12.0)
			# Interior rosado
			var inner: MeshInstance3D = _cyl(cabeza, 0.001, 0.022, 0.10, Vector3(sx5 * 0.085, 0.22, 0.005), _mat_ear_inner(), 8)
			inner.scale = Vector3(1.0, 1.0, 0.4)
			inner.rotation_degrees = Vector3(0, 0, sx5 * -12.0)
	if beard:
		var beard_main: MeshInstance3D = _box(cabeza, Vector3(0.13, 0.13, 0.05), Vector3(0, -0.045, 0.085), hair_mat)
		beard_main.rotation_degrees = Vector3(10, 0, 0)
		var beard_tail: MeshInstance3D = _box(cabeza, Vector3(0.07, 0.24, 0.035), Vector3(0, -0.19, 0.095), hair_mat)
		beard_tail.rotation_degrees = Vector3(8, 0, 0)
		# Bigote
		_box(cabeza, Vector3(0.11, 0.022, 0.02), Vector3(0, -0.008, 0.112), hair_mat)

	# ===== TORSO =====
	var torso: Node3D = Node3D.new()
	torso.name = "torso"
	torso.position = Vector3(0, 0.98, 0)
	root.add_child(torso)
	# Pecho: caja orgánica escalada (ancho hombros 0.44, cintura 0.30)
	var chest: MeshInstance3D = _box(torso, Vector3(0.44, 0.50, 0.24), Vector3(0, 0.28, 0), robe_mat)
	chest.scale = Vector3(1.0, 1.0, 1.0)
	# Hombros redondeados
	for sx6: float in [-1.0, 1.0]:
		var shoulder_cap: MeshInstance3D = _sph(torso, 0.095, Vector3(sx6 * 0.20, 0.48, 0), robe_mat, 14)
		shoulder_cap.scale = Vector3(1.0, 0.8, 1.0)
	# Cintura estrecha + faja (obi/cinturón)
	var waist: MeshInstance3D = _cyl(torso, 0.155, 0.175, 0.22, Vector3(0, 0.02, 0), robe2_mat, 16)
	waist.scale = Vector3(1.25, 1.0, 0.85)
	_cyl(torso, 0.175, 0.19, 0.09, Vector3(0, 0.06, 0), belt_mat, 16)
	# Ribetes cruzados del hanfu (cuello en V chino)
	var collar_l: MeshInstance3D = _box(torso, Vector3(0.05, 0.34, 0.02), Vector3(-0.09, 0.36, 0.125), trim_mat)
	collar_l.rotation_degrees = Vector3(0, 0, 28)
	var collar_r: MeshInstance3D = _box(torso, Vector3(0.05, 0.34, 0.02), Vector3(0.09, 0.36, 0.125), trim_mat)
	collar_r.rotation_degrees = Vector3(0, 0, -28)
	_box(torso, Vector3(0.05, 0.20, 0.02), Vector3(0, 0.20, 0.125), trim_mat)
	# Botón de nudo central
	_sph(torso, 0.022, Vector3(0, 0.30, 0.135), trim_mat, 10)
	# Faldón del hanfu hasta medio muslo (cono abierto)
	var skirt: MeshInstance3D = _cyl(torso, 0.20, 0.27, 0.34, Vector3(0, -0.18, 0), robe_mat, 18)
	skirt.scale = Vector3(1.15, 1.0, 0.9)
	# Mangas anchas (conos suaves) — el brazo va dentro
	for sx7: float in [-1.0, 1.0]:
		var sleeve: MeshInstance3D = _cyl(torso, 0.085, 0.13, 0.42, Vector3(sx7 * 0.27, 0.30, 0), robe_mat, 12)
		sleeve.rotation_degrees = Vector3(0, 0, sx7 * -8.0)

	# ===== BRAZOS (hombro -> codo -> muñeca -> mano) =====
	for side_name: String in ["izq", "der"]:
		var sx8: float = -1.0 if side_name == "izq" else 1.0
		var shoulder: Node3D = Node3D.new()
		shoulder.name = "brazo_" + side_name
		shoulder.position = Vector3(sx8 * 0.23, 1.46, 0)
		root.add_child(shoulder)
		# Brazo superior (manga + skin en antebrazo expuesto según manga)
		_cyl(shoulder, 0.052, 0.045, 0.30, Vector3(0, -0.15, 0), robe_mat, 12)
		var elbow: Node3D = Node3D.new()
		elbow.name = "antebrazo_" + side_name
		elbow.position = Vector3(0, -0.30, 0)
		shoulder.add_child(elbow)
		# Antebrazo: manga enrollada + piel
		_cyl(elbow, 0.045, 0.038, 0.16, Vector3(0, -0.08, 0), wrap_mat, 12)
		_cyl(elbow, 0.038, 0.032, 0.14, Vector3(0, -0.22, 0), skin_mat, 12)
		# Mano: palma + dedos simplificados (caja afilada + pulgar)
		var hand: Node3D = Node3D.new()
		hand.name = "mano"
		hand.position = Vector3(0, -0.31, 0)
		elbow.add_child(hand)
		var palm: MeshInstance3D = _box(hand, Vector3(0.075, 0.10, 0.035), Vector3(0, -0.05, 0.005), skin_mat)
		palm.rotation_degrees = Vector3(4, 0, 0)
		# Dedos (4 cápsulas cortas agrupadas)
		for fi: int in 4:
			var fx: float = -0.027 + float(fi) * 0.018
			var finger: MeshInstance3D = _cyl(hand, 0.008, 0.007, 0.055, Vector3(fx, -0.125, 0.008), skin_mat, 6)
			finger.rotation_degrees = Vector3(8, 0, 0)
		# Pulgar
		var thumb: MeshInstance3D = _cyl(hand, 0.009, 0.008, 0.05, Vector3(sx8 * -0.045, -0.07, 0.015), skin_mat, 6)
		thumb.rotation_degrees = Vector3(0, 0, sx8 * 38.0)

	# ===== PIERNAS (cadera -> rodilla -> tobillo -> pie) =====
	for side_name2: String in ["izq", "der"]:
		var sx9: float = -1.0 if side_name2 == "izq" else 1.0
		var hip: Node3D = Node3D.new()
		hip.name = "pierna_" + side_name2
		hip.position = Vector3(sx9 * 0.105, 0.98, 0)
		root.add_child(hip)
		# Muslo (pantalón ancho)
		_cyl(hip, 0.085, 0.065, 0.44, Vector3(0, -0.22, 0), pants_mat, 12)
		var knee: Node3D = Node3D.new()
		knee.name = "pantorrilla_" + side_name2
		knee.position = Vector3(0, -0.44, 0)
		hip.add_child(knee)
		# Pantorrilla + polaina/tobillera
		_cyl(knee, 0.062, 0.048, 0.40, Vector3(0, -0.20, 0), pants_mat, 12)
		_cyl(knee, 0.052, 0.055, 0.10, Vector3(0, -0.38, 0), wrap_mat, 10)
		# Pie con forma (talón + empeine + punta)
		var foot: Node3D = Node3D.new()
		foot.name = "pie"
		foot.position = Vector3(0, -0.44, 0)
		knee.add_child(foot)
		_box(foot, Vector3(0.095, 0.06, 0.24), Vector3(0, -0.045, 0.055), shoe_mat)
		var toe: MeshInstance3D = _sph(foot, 0.048, Vector3(0, -0.05, 0.16), shoe_mat, 10)
		toe.scale = Vector3(0.95, 0.6, 1.0)

	# Capa trasera opcional para femeninos (manto)
	if not male:
		var cape: MeshInstance3D = _box(torso, Vector3(0.34, 0.62, 0.02), Vector3(0, 0.12, -0.145), robe2_mat)
		cape.rotation_degrees = Vector3(-6, 0, 0)

	return root


static func _mat_eye_white() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.97, 0.96, 0.94)
	mat.roughness = 0.18
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return mat


static func _mat_eye_iris() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.16, 0.10, 0.06)
	mat.roughness = 0.12
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.clearcoat_roughness = 0.08
	return mat


static func _mat_ear_inner() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.62, 0.58)
	mat.roughness = 0.6
	return mat


## Espada jian mejorada: hoja con fuller, guarda ornamentada, pomo de jade.
static func make_jian() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Jian"
	var steel: Material = HumanoidBuilder.make_material(Color(0.82, 0.86, 0.90), 0.18, 0.92)
	var steel_dark: Material = HumanoidBuilder.make_material(Color(0.45, 0.50, 0.56), 0.35, 0.8)
	var gold: Material = HumanoidBuilder.make_material(Color(0.88, 0.70, 0.26), 0.28, 0.85)
	var grip: Material = MaterialsRealistic.leather(Color(0.30, 0.16, 0.10))
	var jade: Material = HumanoidBuilder.make_material(Color(0.28, 0.72, 0.55), 0.22, 0.1)
	# Hoja: sección romboidal aproximada con dos mitades
	var blade: MeshInstance3D = _box(root, Vector3(0.014, 0.80, 0.052), Vector3(0, 0.52, 0), steel)
	var fuller: MeshInstance3D = _box(root, Vector3(0.017, 0.62, 0.016), Vector3(0, 0.46, 0), steel_dark)
	var tip: MeshInstance3D = _cyl(root, 0.001, 0.026, 0.15, Vector3(0, 0.995, 0), steel, 4)
	tip.scale = Vector3(1.0, 1.0, 0.35)
	# Guarda con lengüetas curvas hacia arriba
	_box(root, Vector3(0.21, 0.030, 0.075), Vector3(0, 0.115, 0), gold)
	for sx: float in [-1.0, 1.0]:
		var tongue: MeshInstance3D = _box(root, Vector3(0.05, 0.09, 0.06), Vector3(sx * 0.10, 0.15, 0), gold)
		tongue.rotation_degrees = Vector3(0, 0, sx * -18.0)
	# Empuñadura con envoltura
	_cyl(root, 0.021, 0.021, 0.22, Vector3(0, -0.01, 0), grip, 10)
	for wi: int in 5:
		var wrap_ring: MeshInstance3D = _cyl(root, 0.024, 0.024, 0.018, Vector3(0, -0.09 + float(wi) * 0.04, 0), gold, 10)
	# Pomo de jade tallado
	_sph(root, 0.032, Vector3(0, -0.16, 0), jade, 12)
	# Borla roja corta
	_cyl(root, 0.004, 0.004, 0.10, Vector3(0, -0.26, 0), HumanoidBuilder.make_material(Color(0.75, 0.12, 0.10)), 6)
	return root


static func animate_walk(root: Node3D, phase: float, amount: float) -> void:
	var swing: float = sin(phase) * amount
	var counter: float = sin(phase + PI) * amount
	var brazo_izq: Node3D = root.get_node_or_null("brazo_izq") as Node3D
	var brazo_der: Node3D = root.get_node_or_null("brazo_der") as Node3D
	var pierna_izq: Node3D = root.get_node_or_null("pierna_izq") as Node3D
	var pierna_der: Node3D = root.get_node_or_null("pierna_der") as Node3D
	var ante_izq: Node3D = root.get_node_or_null("antebrazo_izq") as Node3D
	var ante_der: Node3D = root.get_node_or_null("antebrazo_der") as Node3D
	var pant_izq: Node3D = root.get_node_or_null("pantorrilla_izq") as Node3D
	var pant_der: Node3D = root.get_node_or_null("pantorrilla_der") as Node3D
	if brazo_izq != null:
		brazo_izq.rotation.x = swing * 0.85
	if brazo_der != null:
		brazo_der.rotation.x = counter * 0.85
	if pierna_izq != null:
		pierna_izq.rotation.x = counter * 0.85
	if pierna_der != null:
		pierna_der.rotation.x = swing * 0.85
	# Codos y rodillas con flexión natural desfasada
	var elbow_bend: float = 0.35 + abs(sin(phase)) * 0.25
	if ante_izq != null:
		ante_izq.rotation.x = -elbow_bend - swing * 0.2
	if ante_der != null:
		ante_der.rotation.x = -elbow_bend - counter * 0.2
	var knee_bend: float = maxf(0.0, sin(phase + PI * 0.5)) * 0.5
	if pant_izq != null:
		pant_izq.rotation.x = knee_bend
	if pant_der != null:
		pant_der.rotation.x = maxf(0.0, sin(phase + PI + PI * 0.5)) * 0.5
	# Balanceo de torso y cabeza contrarios (más natural)
	var torso: Node3D = root.get_node_or_null("torso") as Node3D
	if torso != null:
		torso.rotation.y = sin(phase) * 0.06
		torso.position.y = 0.98 + abs(sin(phase)) * 0.015
	var cabeza: Node3D = root.get_node_or_null("cabeza") as Node3D
	if cabeza != null:
		cabeza.rotation.z = sin(phase) * 0.03


static func animate_idle(root: Node3D, time: float) -> void:
	var breathe: float = sin(time * 1.4) * 0.025
	var brazo_izq: Node3D = root.get_node_or_null("brazo_izq") as Node3D
	var brazo_der: Node3D = root.get_node_or_null("brazo_der") as Node3D
	var ante_izq: Node3D = root.get_node_or_null("antebrazo_izq") as Node3D
	var ante_der: Node3D = root.get_node_or_null("antebrazo_der") as Node3D
	if brazo_izq != null:
		brazo_izq.rotation.x = breathe
	if brazo_der != null:
		brazo_der.rotation.x = -breathe
	if ante_izq != null:
		ante_izq.rotation.x = -0.22 + breathe * 0.6
	if ante_der != null:
		ante_der.rotation.x = -0.22 - breathe * 0.6
	var torso: Node3D = root.get_node_or_null("torso") as Node3D
	if torso != null:
		torso.position.y = 0.98 + sin(time * 1.4) * 0.006
		torso.rotation.y = sin(time * 0.35) * 0.02
	var cabeza: Node3D = root.get_node_or_null("cabeza") as Node3D
	if cabeza != null:
		cabeza.rotation.y = sin(time * 0.4) * 0.06
		cabeza.rotation.x = sin(time * 0.55 + 1.0) * 0.02


static func reset_pose(root: Node3D) -> void:
	for part_name: String in ["brazo_izq", "brazo_der", "pierna_izq", "pierna_der", "antebrazo_izq", "antebrazo_der", "pantorrilla_izq", "pantorrilla_der"]:
		var part: Node3D = root.get_node_or_null(part_name) as Node3D
		if part != null:
			part.rotation = Vector3.ZERO
	var torso: Node3D = root.get_node_or_null("torso") as Node3D
	if torso != null:
		torso.position.y = 0.98
		torso.rotation = Vector3.ZERO
	var cabeza: Node3D = root.get_node_or_null("cabeza") as Node3D
	if cabeza != null:
		cabeza.rotation = Vector3.ZERO
