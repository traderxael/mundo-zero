class_name NPC
extends StaticBody3D

## NPC interactivo con diálogo y raza visual.
## Emite una señal al HUD para mostrar la caja de diálogo;
## el HUD decide respuestas y reporta progreso de misiones.

signal dialogue_requested(npc_id: String, npc_name: String, lines: Array)
signal dialogue_finished(npc_id: String)

var npc_id: String = ""
var npc_name: String = ""
var race_name: String = ""
var dialogue_lines: Array = []
var home_position: Vector3 = Vector3.ZERO
var interactable: bool = true

var model_root: Node3D
var _time: float = 0.0
var _base_y: float = 0.0
# Optimización: referencias cacheadas + animación solo cerca del jugador
var _cached_humanoid: Node3D
var _cached_marker: Node3D
var _far_check_t: float = 0.0
var _anim_active: bool = true


func setup(p_id: String, p_name: String, p_race: String, p_lines: Array, p_pos: Vector3) -> void:
	npc_id = p_id
	npc_name = p_name
	race_name = p_race
	dialogue_lines = p_lines
	home_position = p_pos


func _ready() -> void:
	add_to_group("npcs")
	add_to_group("interactables")
	collision_layer = 1
	collision_mask = 0
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 0.45
	shape.height = 1.7
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, 0.9, 0)
	add_child(col)
	_build_visuals()


func _build_visuals() -> void:
	model_root = Node3D.new()
	model_root.name = "Model"
	add_child(model_root)
	var opts: Dictionary = {}
	match npc_id:
		"meiling":
			opts = {
				"skin": Color(0.90, 0.66, 0.52),
				"hair": Color(0.75, 0.72, 0.68),
				"robe": Color(0.55, 0.28, 0.42),
				"pants": Color(0.32, 0.20, 0.26),
				"belt": Color(0.85, 0.68, 0.25),
				"trim": Color(0.85, 0.68, 0.25),
				"buns": true, "male": false, "beard": false,
			}
		"sarael":
			opts = {
				"skin": Color(0.95, 0.82, 0.68),
				"hair": Color(0.85, 0.72, 0.38),
				"robe": Color(0.22, 0.48, 0.30),
				"pants": Color(0.30, 0.26, 0.20),
				"belt": Color(0.60, 0.45, 0.25),
				"trim": Color(0.75, 0.85, 0.55),
				"ears": "elf", "male": false,
			}
		"durin":
			opts = {
				"skin": Color(0.88, 0.62, 0.48),
				"hair": Color(0.45, 0.22, 0.10),
				"robe": Color(0.45, 0.28, 0.16),
				"pants": Color(0.30, 0.20, 0.14),
				"belt": Color(0.55, 0.40, 0.20),
				"trim": Color(0.70, 0.55, 0.30),
				"beard": true, "male": true, "scale": 0.78,
			}
		"yuki":
			opts = {
				"skin": Color(0.96, 0.84, 0.72),
				"hair": Color(0.92, 0.55, 0.28),
				"robe": Color(0.85, 0.45, 0.55),
				"pants": Color(0.55, 0.30, 0.38),
				"belt": Color(0.95, 0.85, 0.60),
				"trim": Color(0.95, 0.85, 0.60),
				"ears": "kitsune", "male": false,
			}
		"bao":
			opts = {
				"skin": Color(0.92, 0.70, 0.54),
				"hair": Color(0.10, 0.10, 0.10),
				"robe": Color(0.16, 0.38, 0.48),
				"pants": Color(0.20, 0.22, 0.24),
				"belt": Color(0.80, 0.62, 0.22),
				"trim": Color(0.80, 0.62, 0.22),
				"buns": true, "male": true,
			}
		_:
			opts = {"male": true}
	var humanoid: Node3D = HumanoidReal.build(opts)
	model_root.add_child(humanoid)
	_cached_humanoid = humanoid
	_base_y = 0.0
	# Nombre flotante
	_make_name_label()
	# Marcador "!" brillante sobre la cabeza (estilo RPG)
	var marker_mat: StandardMaterial3D = StandardMaterial3D.new()
	marker_mat.albedo_color = Color(1.0, 0.85, 0.25)
	marker_mat.emission_enabled = true
	marker_mat.emission = Color(1.0, 0.80, 0.20)
	marker_mat.emission_energy_multiplier = 1.8
	marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var marker: MeshInstance3D = HumanoidBuilder.make_box(Vector3(0.07, 0.30, 0.07), Vector3(0, 2.15, 0), marker_mat)
	marker.name = "QuestMarker"
	model_root.add_child(marker)
	var dot: MeshInstance3D = HumanoidBuilder.make_sphere(0.05, Vector3(0, 1.92, 0), marker_mat)
	dot.name = "QuestDot"
	model_root.add_child(dot)


func _make_name_label() -> void:
	var label: Label3D = Label3D.new()
	label.name = "NameLabel"
	label.text = npc_name
	label.font_size = 64
	label.pixel_size = 0.004
	label.modulate = Color(1.0, 0.95, 0.80)
	label.outline_size = 12
	label.outline_modulate = Color(0.05, 0.05, 0.08, 0.9)
	label.position = Vector3(0, 2.02, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	model_root.add_child(label)
	var sub: Label3D = Label3D.new()
	sub.name = "RaceLabel"
	sub.text = race_name
	sub.font_size = 40
	sub.pixel_size = 0.0032
	sub.modulate = Color(0.75, 0.85, 0.95)
	sub.outline_size = 8
	sub.outline_modulate = Color(0.05, 0.05, 0.08, 0.9)
	sub.position = Vector3(0, 1.86, 0)
	sub.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sub.no_depth_test = true
	model_root.add_child(sub)


func _process(delta: float) -> void:
	_time += delta
	# Chequeo de distancia barato (cada 0.5 s): lejos => no anima
	_far_check_t -= delta
	if _far_check_t <= 0.0:
		_far_check_t = 0.5
		var pp: Node3D = ExoticFlora._cached_player(get_tree())
		_anim_active = pp == null or global_position.distance_to(pp.global_position) < 38.0
	if not _anim_active:
		return
	if _cached_humanoid != null:
		HumanoidReal.animate_idle(_cached_humanoid, _time)
	if _cached_marker == null and model_root != null:
		_cached_marker = model_root.get_node_or_null("QuestMarker") as Node3D
	if _cached_marker != null:
		_cached_marker.position.y = 2.15 + sin(_time * 2.4) * 0.05
		_cached_marker.rotation.y += delta * 1.5


## Llamado por el sistema de interacción (tecla E) cuando el jugador está cerca.
func interact() -> void:
	if not interactable:
		return
	var lines: Array = dialogue_lines.duplicate()
	# Ajustar líneas según estado de misión (el HUD puede igual filtrar por npc_id)
	dialogue_requested.emit(npc_id, npc_name, lines)
	var qm: Node = get_tree().root.get_node_or_null("QuestManager")
	if qm != null:
		qm.call("report_progress", "talk", npc_id, 1)


func set_marker_visible(visible: bool) -> void:
	if model_root == null:
		return
	var marker: Node = model_root.get_node_or_null("QuestMarker")
	var dot: Node = model_root.get_node_or_null("QuestDot")
	if marker != null:
		(marker as Node3D).visible = visible
	if dot != null:
		(dot as Node3D).visible = visible


func get_interact_position() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)
