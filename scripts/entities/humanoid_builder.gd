class_name HumanoidBuilder
extends RefCounted

## Fábrica de personajes humanoides low-poly construidos por código.
## Devuelve un Node3D con pivotes animables: brazo_izq, brazo_der,
## pierna_izq, pierna_der, cabeza — para animar loading por código.

static func make_material(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


static func make_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	return mi


static func make_cylinder(top_r: float, bottom_r: float, height: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	mesh.radial_segments = 10
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	return mi


static func make_sphere(radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	return mi


## Crea un humanoide ~1.75 m. Los pivotes se nombran para animación.
## opts: {skin, hair, robe(top), pants, belt, trim, buns(bool), ears("elf"/"kitsune"/""), beard(bool), scale}
static func build(opts: Dictionary) -> Node3D:
	var skin: Color = opts.get("skin", Color(0.94, 0.76, 0.60))
	var hair: Color = opts.get("hair", Color(0.08, 0.06, 0.06))
	var robe: Color = opts.get("robe", Color(0.92, 0.90, 0.84))
	var pants: Color = opts.get("pants", Color(0.20, 0.22, 0.30))
	var belt: Color = opts.get("belt", Color(0.85, 0.65, 0.20))
	var trim: Color = opts.get("trim", Color(0.72, 0.55, 0.18))
	var male: bool = bool(opts.get("male", true))
	var scale_factor: float = float(opts.get("scale", 1.0))
	var ears: String = String(opts.get("ears", ""))
	var beard: bool = bool(opts.get("beard", false))
	var buns: bool = bool(opts.get("buns", false))

	var root: Node3D = Node3D.new()
	root.name = "Humanoid"
	root.scale = Vector3.ONE * scale_factor

	var skin_mat: Material = make_material(skin)
	var hair_mat: Material = make_material(hair, 0.7)
	var robe_mat: Material = make_material(robe, 0.8)
	var pants_mat: Material = make_material(pants, 0.9)
	var belt_mat: Material = make_material(belt, 0.5, 0.3)
	var trim_mat: Material = make_material(trim, 0.35, 0.6)

	# --- Cabeza ---
	var cabeza: Node3D = Node3D.new()
	cabeza.name = "cabeza"
	cabeza.position = Vector3(0, 1.52, 0)
	root.add_child(cabeza)
	cabeza.add_child(make_sphere(0.145, Vector3(0, 0.09, 0), skin_mat))
	# Pelo: tapa superior + parte trasera
	cabeza.add_child(make_sphere(0.155, Vector3(0, 0.14, -0.02), hair_mat))
	# Cara (repone el frente de la esfera de pelo con esfera de piel más adelante)
	cabeza.add_child(make_sphere(0.135, Vector3(0, 0.08, 0.035), skin_mat))
	# Ojos
	var eye_mat: Material = make_material(Color(0.05, 0.04, 0.05))
	cabeza.add_child(make_box(Vector3(0.035, 0.02, 0.01), Vector3(-0.055, 0.10, 0.155), eye_mat))
	cabeza.add_child(make_box(Vector3(0.035, 0.02, 0.01), Vector3(0.055, 0.10, 0.155), eye_mat))
	if buns:
		# Moño superior estilo oriental (topknot) con horquilla dorada
		cabeza.add_child(make_sphere(0.055, Vector3(0, 0.28, -0.01), hair_mat))
		cabeza.add_child(make_cylinder(0.006, 0.006, 0.16, Vector3(0, 0.28, -0.01), trim_mat))
		var pin: MeshInstance3D = cabeza.get_child(cabeza.get_child_count() - 1) as MeshInstance3D
		pin.rotation_degrees = Vector3(0, 0, 90)
	if ears == "elf":
		var leaf: MeshInstance3D = make_box(Vector3(0.03, 0.16, 0.015), Vector3(-0.17, 0.16, 0), hair_mat)
		leaf.rotation_degrees = Vector3(0, 0, 25)
		cabeza.add_child(leaf)
		var leaf2: MeshInstance3D = make_box(Vector3(0.03, 0.16, 0.015), Vector3(0.17, 0.16, 0), hair_mat)
		leaf2.rotation_degrees = Vector3(0, 0, -25)
		cabeza.add_child(leaf2)
	elif ears == "kitsune":
		for side: float in [-1.0, 1.0]:
			var cone: MeshInstance3D = make_cylinder(0.001, 0.045, 0.16, Vector3(side * 0.11, 0.26, -0.02), hair_mat)
			cone.rotation_degrees = Vector3(0, 0, side * -14.0)
			cabeza.add_child(cone)
	if beard:
		cabeza.add_child(make_box(Vector3(0.16, 0.14, 0.05), Vector3(0, -0.03, 0.10), hair_mat))
		var beard_tail: MeshInstance3D = make_box(Vector3(0.08, 0.22, 0.04), Vector3(0, -0.18, 0.11), hair_mat)
		beard_tail.rotation_degrees = Vector3(8, 0, 0)
		cabeza.add_child(beard_tail)

	# --- Torso (hanfu) ---
	var torso: Node3D = Node3D.new()
	torso.name = "torso"
	torso.position = Vector3(0, 1.05, 0)
	root.add_child(torso)
	torso.add_child(make_box(Vector3(0.42, 0.52, 0.26), Vector3(0, 0.16, 0), robe_mat))
	# Faldón inferior del hanfu (falda abierta)
	torso.add_child(make_cylinder(0.24, 0.30, 0.30, Vector3(0, -0.15, 0), robe_mat))
	# Ribetes cruzados del pecho y cintura
	torso.add_child(make_box(Vector3(0.46, 0.05, 0.30), Vector3(0, 0.33, 0), trim_mat))
	torso.add_child(make_box(Vector3(0.46, 0.07, 0.30), Vector3(0, -0.02, 0), belt_mat))
	# Mangas anchas
	if male:
		torso.add_child(make_box(Vector3(0.10, 0.34, 0.12), Vector3(-0.30, 0.14, 0), robe_mat))
		torso.add_child(make_box(Vector3(0.10, 0.34, 0.12), Vector3(0.30, 0.14, 0), robe_mat))

	# --- Brazos (pivote en el hombro) ---
	var brazo_izq: Node3D = Node3D.new()
	brazo_izq.name = "brazo_izq"
	brazo_izq.position = Vector3(-0.28, 1.42, 0)
	root.add_child(brazo_izq)
	brazo_izq.add_child(make_cylinder(0.055, 0.045, 0.55, Vector3(0, -0.28, 0), robe_mat))
	brazo_izq.add_child(make_sphere(0.05, Vector3(0, -0.58, 0), skin_mat))

	var brazo_der: Node3D = Node3D.new()
	brazo_der.name = "brazo_der"
	brazo_der.position = Vector3(0.28, 1.42, 0)
	root.add_child(brazo_der)
	brazo_der.add_child(make_cylinder(0.055, 0.045, 0.55, Vector3(0, -0.28, 0), robe_mat))
	brazo_der.add_child(make_sphere(0.05, Vector3(0, -0.58, 0), skin_mat))

	# --- Piernas (pivote en la cadera) ---
	var pierna_izq: Node3D = Node3D.new()
	pierna_izq.name = "pierna_izq"
	pierna_izq.position = Vector3(-0.12, 0.92, 0)
	root.add_child(pierna_izq)
	pierna_izq.add_child(make_cylinder(0.07, 0.055, 0.78, Vector3(0, -0.40, 0), pants_mat))
	pierna_izq.add_child(make_box(Vector3(0.10, 0.07, 0.24), Vector3(0, -0.82, 0.05), hair_mat))

	var pierna_der: Node3D = Node3D.new()
	pierna_der.name = "pierna_der"
	pierna_der.position = Vector3(0.12, 0.92, 0)
	root.add_child(pierna_der)
	pierna_der.add_child(make_cylinder(0.07, 0.055, 0.78, Vector3(0, -0.40, 0), pants_mat))
	pierna_der.add_child(make_box(Vector3(0.10, 0.07, 0.24), Vector3(0, -0.82, 0.05), hair_mat))

	return root


## Espada jian: hoja plateada, guarda dorada, empuñadura oscura.
static func make_jian() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Jian"
	var steel: Material = make_material(Color(0.85, 0.88, 0.92), 0.25, 0.85)
	var gold: Material = make_material(Color(0.85, 0.68, 0.25), 0.35, 0.7)
	var grip: Material = make_material(Color(0.25, 0.12, 0.10))
	var blade: MeshInstance3D = make_box(Vector3(0.012, 0.85, 0.055), Vector3(0, 0.55, 0), steel)
	root.add_child(blade)
	var tip: MeshInstance3D = make_cylinder(0.001, 0.028, 0.16, Vector3(0, 1.05, 0), steel)
	tip.scale = Vector3(1, 1, 0.4)
	root.add_child(tip)
	root.add_child(make_box(Vector3(0.20, 0.035, 0.09), Vector3(0, 0.12, 0), gold))
	root.add_child(make_cylinder(0.022, 0.022, 0.24, Vector3(0, -0.02, 0), grip))
	root.add_child(make_sphere(0.035, Vector3(0, -0.17, 0), gold))
	return root


## Animación procedural simple: balanceo de brazos/piernas al caminar.
static func animate_walk(root: Node3D, phase: float, amount: float) -> void:
	var swing: float = sin(phase) * amount
	var counter: float = sin(phase + PI) * amount
	var brazo_izq: Node3D = root.get_node_or_null("brazo_izq") as Node3D
	var brazo_der: Node3D = root.get_node_or_null("brazo_der") as Node3D
	var pierna_izq: Node3D = root.get_node_or_null("pierna_izq") as Node3D
	var pierna_der: Node3D = root.get_node_or_null("pierna_der") as Node3D
	if brazo_izq != null:
		brazo_izq.rotation.x = swing
	if brazo_der != null:
		brazo_der.rotation.x = counter
	if pierna_izq != null:
		pierna_izq.rotation.x = counter * 0.9
	if pierna_der != null:
		pierna_der.rotation.x = swing * 0.9


static func animate_idle(root: Node3D, time: float) -> void:
	var breathe: float = sin(time * 1.6) * 0.03
	var brazo_izq: Node3D = root.get_node_or_null("brazo_izq") as Node3D
	var brazo_der: Node3D = root.get_node_or_null("brazo_der") as Node3D
	if brazo_izq != null:
		brazo_izq.rotation.x = breathe
	if brazo_der != null:
		brazo_der.rotation.x = -breathe
	var torso: Node3D = root.get_node_or_null("torso") as Node3D
	if torso != null:
		torso.position.y = 1.05 + sin(time * 1.6) * 0.008


static func reset_pose(root: Node3D) -> void:
	for part_name: String in ["brazo_izq", "brazo_der", "pierna_izq", "pierna_der"]:
		var part: Node3D = root.get_node_or_null(part_name) as Node3D
		if part != null:
			part.rotation = Vector3.ZERO
	var torso: Node3D = root.get_node_or_null("torso") as Node3D
	if torso != null:
		torso.position.y = 1.05
