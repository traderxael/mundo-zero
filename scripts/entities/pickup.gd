class_name Pickup
extends Area3D

## Objeto recolectable: hierba, miel, cristales. Brilla y flota;
## al tocarlo el jugador lo recoge y suma al inventario.

signal collected(item_id: String)

var item_id: String = "hierba_jiu"
var item_label: String = "Hierba Jiuling"
var collect_kind: String = "collect"
var collect_target: String = ""
var _time: float = 0.0
var _collected: bool = false
var visual: Node3D


func setup(p_item_id: String, p_label: String, p_kind: String, p_target: String) -> void:
	item_id = p_item_id
	item_label = p_label
	collect_kind = p_kind
	collect_target = p_target


func _ready() -> void:
	add_to_group("pickups")
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = 1.1
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, 0.7, 0)
	add_child(col)
	body_entered.connect(_on_body_entered)
	_build_visual()


func _build_visual() -> void:
	visual = Node3D.new()
	visual.name = "Visual"
	visual.position = Vector3(0, 0.65, 0)
	add_child(visual)
	match item_id:
		"hierba_jiu":
			var leaf_mat: StandardMaterial3D = _mat(Color(0.30, 0.75, 0.35), 0.6, 0.0, 0.7)
			var stem_mat: StandardMaterial3D = _mat(Color(0.18, 0.45, 0.20))
			for i: int in 5:
				var ang: float = float(i) * TAU / 5.0
				var leaf: MeshInstance3D = HumanoidBuilder.make_box(
					Vector3(0.10, 0.34, 0.03),
					Vector3(cos(ang) * 0.10, 0.18, sin(ang) * 0.10),
					leaf_mat
				)
				leaf.rotation_degrees = Vector3(sin(ang) * 32.0, rad_to_deg(ang), cos(ang) * -32.0)
				visual.add_child(leaf)
			visual.add_child(HumanoidBuilder.make_cylinder(0.02, 0.03, 0.22, Vector3(0, -0.05, 0), stem_mat))
		"miel_bambu":
			var honey_mat: StandardMaterial3D = _mat(Color(1.0, 0.72, 0.18), 0.3, 0.0, 0.9)
			var bamboo_mat: StandardMaterial3D = _mat(Color(0.45, 0.70, 0.30))
			visual.add_child(HumanoidBuilder.make_cylinder(0.16, 0.18, 0.34, Vector3(0, 0.05, 0), bamboo_mat))
			visual.add_child(HumanoidBuilder.make_sphere(0.14, Vector3(0, 0.26, 0), honey_mat))
			visual.add_child(HumanoidBuilder.make_sphere(0.09, Vector3(0.14, 0.16, 0.06), honey_mat))
		"cristal_mina":
			var crys_mat: StandardMaterial3D = _mat(Color(0.45, 0.85, 1.0), 0.15, 0.1, 2.2)
			var rock_mat: StandardMaterial3D = _mat(Color(0.38, 0.38, 0.40), 0.95)
			visual.add_child(HumanoidBuilder.make_box(Vector3(0.55, 0.30, 0.45), Vector3(0, -0.18, 0), rock_mat))
			var crys: MeshInstance3D = HumanoidBuilder.make_cylinder(0.001, 0.13, 0.55, Vector3(0.05, 0.18, 0), crys_mat)
			crys.rotation_degrees = Vector3(0, 0, -14)
			visual.add_child(crys)
			var crys2: MeshInstance3D = HumanoidBuilder.make_cylinder(0.001, 0.09, 0.38, Vector3(-0.16, 0.10, 0.08), crys_mat)
			crys2.rotation_degrees = Vector3(12, 0, 22)
			visual.add_child(crys2)
		"cristal_ruinas":
			var crys_mat2: StandardMaterial3D = _mat(Color(0.75, 0.55, 1.0), 0.15, 0.1, 2.4)
			var crys_r: MeshInstance3D = HumanoidBuilder.make_cylinder(0.001, 0.14, 0.62, Vector3(0, 0.12, 0), crys_mat2)
			visual.add_child(crys_r)
			var crys_r2: MeshInstance3D = HumanoidBuilder.make_cylinder(0.001, 0.09, 0.40, Vector3(0.18, 0.02, 0.10), crys_mat2)
			crys_r2.rotation_degrees = Vector3(0, 0, -20)
			visual.add_child(crys_r2)
			var crys_r3: MeshInstance3D = HumanoidBuilder.make_cylinder(0.001, 0.08, 0.34, Vector3(-0.18, 0.0, -0.06), crys_mat2)
			crys_r3.rotation_degrees = Vector3(10, 0, 24)
			visual.add_child(crys_r3)
		"flor_cristal":
			var fm: StandardMaterial3D = _mat(Color(0.65, 0.95, 1.0), 0.12, 0.1, 2.2)
			var fm2: StandardMaterial3D = _mat(Color(0.85, 0.55, 1.0), 0.12, 0.1, 2.0)
			for pi: int in 6:
				var pang: float = float(pi) * TAU / 6.0
				var petal: MeshInstance3D = HumanoidBuilder.make_box(
					Vector3(0.09, 0.26, 0.03),
					Vector3(cos(pang) * 0.13, 0.10, sin(pang) * 0.13),
					fm if pi % 2 == 0 else fm2
				)
				petal.rotation_degrees = Vector3(sin(pang) * 38.0, rad_to_deg(pang), cos(pang) * -38.0)
				visual.add_child(petal)
			visual.add_child(HumanoidBuilder.make_sphere(0.07, Vector3(0, 0.10, 0), fm2))
			visual.add_child(HumanoidBuilder.make_cylinder(0.015, 0.025, 0.22, Vector3(0, -0.10, 0), _mat(Color(0.25, 0.55, 0.30))))
		"fruto_mana":
			var fruit_mat: StandardMaterial3D = _mat(Color(0.95, 0.55, 0.15), 0.35, 0.0, 1.4)
			visual.add_child(HumanoidBuilder.make_sphere(0.15, Vector3.ZERO, fruit_mat))
			visual.add_child(HumanoidBuilder.make_sphere(0.11, Vector3(0.12, 0.06, 0.05), fruit_mat))
			var leaf_f: MeshInstance3D = HumanoidBuilder.make_box(Vector3(0.16, 0.05, 0.02), Vector3(-0.08, 0.16, 0), _mat(Color(0.30, 0.65, 0.25), 0.7))
			leaf_f.rotation_degrees = Vector3(0, 0, 35)
			visual.add_child(leaf_f)
			visual.add_child(HumanoidBuilder.make_cylinder(0.012, 0.012, 0.12, Vector3(0.02, 0.16, 0), _mat(Color(0.40, 0.28, 0.16))))
		_:
			var gem_mat: StandardMaterial3D = _mat(Color(0.5, 0.9, 0.8), 0.2, 0.0, 1.5)
			visual.add_child(HumanoidBuilder.make_sphere(0.16, Vector3.ZERO, gem_mat))
	# Halo de luz suave en el suelo
	var halo_mat: StandardMaterial3D = StandardMaterial3D.new()
	halo_mat.albedo_color = Color(0.6, 1.0, 0.8, 0.35)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var halo_mesh: CylinderMesh = CylinderMesh.new()
	halo_mesh.top_radius = 0.55
	halo_mesh.bottom_radius = 0.55
	halo_mesh.height = 0.03
	halo_mesh.radial_segments = 20
	var halo: MeshInstance3D = MeshInstance3D.new()
	halo.mesh = halo_mesh
	halo.material_override = halo_mat
	halo.position = Vector3(0, 0.08, 0)
	add_child(halo)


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


func _process(delta: float) -> void:
	if _collected:
		return
	_time += delta
	if visual != null:
		visual.position.y = 0.65 + sin(_time * 2.2) * 0.08
		visual.rotation.y += delta * 1.2


func _on_body_entered(body: Node3D) -> void:
	if _collected:
		return
	if not body.is_in_group("player"):
		return
	_collected = true
	var gs: Node = get_tree().root.get_node_or_null("GameSystem")
	if gs != null:
		gs.call("add_item", item_id, 1)
		# Efectos especiales isekai
		if item_id == "fruto_mana":
			gs.call("restore_qi", 35.0)
		elif item_id == "flor_cristal":
			gs.call("add_gold", 40)
	var qm: Node = get_tree().root.get_node_or_null("QuestManager")
	if qm != null:
		qm.call("report_progress", collect_kind, collect_target, 1)
	collected.emit(item_id)
	var tween: Tween = create_tween()
	tween.tween_property(visual, "position:y", visual.position.y + 0.9, 0.4)
	tween.parallel().tween_property(visual, "scale", Vector3.ONE * 0.01, 0.4)
	tween.tween_callback(queue_free)
