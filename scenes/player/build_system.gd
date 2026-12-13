class_name BuildSystem
extends Node3D

## Construcción estilo Fortnite: modo build (X) con preview fantasma
## verde/rojo, piezas pared/rampa/suelo (teclas 1/2/3), coste en
## madera/piedra del Sistema, confirmación con click y reembolso al pulsar
## click derecho sobre una pieza propia (desmontar).

signal build_mode_changed(active: bool)
signal piece_changed(piece: String)

const PIECE_WALL: String = "pared"
const PIECE_RAMP: String = "rampa"
const PIECE_FLOOR: String = "suelo"
const COST: int = 10
const GRID_STEP: float = 2.8
const REACH: float = 7.0

var active: bool = false
var current_piece: String = "pared"
var _preview: MeshInstance3D
var _preview_mat_valid: StandardMaterial3D
var _preview_mat_invalid: StandardMaterial3D
var _valid: bool = false
var _player: CharacterBody3D
var _built: Array[Node3D] = []


func _ready() -> void:
	_preview_mat_valid = _make_ghost_mat(Color(0.35, 1.0, 0.55, 0.45))
	_preview_mat_invalid = _make_ghost_mat(Color(1.0, 0.30, 0.25, 0.45))
	_preview = MeshInstance3D.new()
	_preview.name = "BuildPreview"
	_preview.visible = false
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(_preview) if get_tree().current_scene != null else add_child(_preview)


func _make_ghost_mat(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.no_depth_test = false
	return mat


func toggle() -> void:
	active = not active
	build_mode_changed.emit(active)
	if active:
		_preview.visible = true
		_update_preview_mesh()
	else:
		_preview.visible = false


func set_piece(piece: String) -> void:
	current_piece = piece
	piece_changed.emit(piece)
	if active:
		_update_preview_mesh()


func _update_preview_mesh() -> void:
	if _preview == null:
		return
	match current_piece:
		PIECE_WALL:
			var bm: BoxMesh = BoxMesh.new()
			bm.size = Vector3(GRID_STEP, 2.8, 0.18)
			_preview.mesh = bm
		PIECE_RAMP:
			var bm2: BoxMesh = BoxMesh.new()
			bm2.size = Vector3(GRID_STEP, 0.18, 3.4)
			_preview.mesh = bm2
		PIECE_FLOOR:
			var bm3: BoxMesh = BoxMesh.new()
			bm3.size = Vector3(GRID_STEP, 0.18, GRID_STEP)
			_preview.mesh = bm3


func get_material_for_piece() -> String:
	return "madera" if current_piece == PIECE_WALL else "piedra"


func _process(_delta: float) -> void:
	if not active:
		return
	_player = get_parent() as CharacterBody3D
	if _player == null:
		return
	var cam: Camera3D = _player.get_node_or_null("CamYaw/CamPitch/CamSpring/Camera3D") as Camera3D
	if cam == null:
		return
	var origin: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_transform.basis.z
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + dir * REACH)
	query.collision_mask = 1
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	var target_pos: Vector3 = _player.global_position + Vector3(0, 1.2, 0) + dir * 3.2
	var hit_normal: Vector3 = Vector3.UP
	if not hit.is_empty():
		target_pos = hit.get("position", target_pos) as Vector3
		hit_normal = hit.get("normal", Vector3.UP) as Vector3
	var snapped: Vector3 = _snap_position(target_pos, hit_normal)
	# Rotación según yaw del jugador (grilla alineada al mundo, redondeada a 90°)
	var yaw_snap: float = snapped_yaw(_player.global_transform.basis)
	_place_preview(snapped, yaw_snap, hit_normal)
	_valid = _can_afford() and not _overlaps_existing(snapped, yaw_snap)
	_preview.material_override = _preview_mat_valid if _valid else _preview_mat_invalid


func snapped_yaw(basis_in: Basis) -> float:
	var yaw: float = atan2(basis_in.z.x, basis_in.z.z)
	var step: float = PI * 0.5
	return roundf(yaw / step) * step


func _snap_position(p: Vector3, _n: Vector3) -> Vector3:
	return Vector3(
		roundf(p.x / GRID_STEP) * GRID_STEP,
		roundf(p.y / 1.4) * 1.4,
		roundf(p.z / GRID_STEP) * GRID_STEP
	)


func _place_preview(pos: Vector3, yaw: float, _n: Vector3) -> void:
	if _preview == null:
		return
	var lift: float = 0.0
	match current_piece:
		PIECE_WALL:
			lift = 1.4
		PIECE_RAMP:
			lift = 1.2
		PIECE_FLOOR:
			lift = 0.1
	_preview.global_position = pos + Vector3(0, lift, 0)
	_preview.rotation = Vector3.ZERO
	if current_piece == PIECE_WALL:
		_preview.rotation.y = yaw
	elif current_piece == PIECE_RAMP:
		_preview.rotation.y = yaw
		_preview.rotation.x = deg_to_rad(-38.0)
	else:
		_preview.rotation.y = yaw


func _can_afford() -> bool:
	var gs: Node = get_tree().root.get_node_or_null("GameSystem")
	if gs == null:
		return false
	return gs.call("get_material_count", get_material_for_piece()) >= COST


func _overlaps_existing(pos: Vector3, yaw: float) -> bool:
	for b: Node3D in _built:
		if not is_instance_valid(b):
			continue
		if b.global_position.distance_to(pos) < 1.6:
			return true
	return false


## Intenta colocar la pieza actual si el preview es válido.
func try_place() -> bool:
	if not active or not _valid:
		return false
	var gs: Node = get_tree().root.get_node_or_null("GameSystem")
	if gs == null or not bool(gs.call("spend_material", get_material_for_piece(), COST)):
		return false
	var piece: Node3D = _build_piece_instance()
	if piece == null:
		gs.call("add_material", get_material_for_piece(), COST)
		return false
	get_tree().current_scene.add_child(piece)
	_built.append(piece)
	return true


func _build_piece_instance() -> Node3D:
	if _preview == null:
		return null
	var holder: Node3D = Node3D.new()
	holder.name = "Built_" + current_piece
	holder.global_position = _preview.global_position
	holder.global_rotation = _preview.global_rotation
	var mat: Material = MaterialsRealistic.wood_planks() if get_material_for_piece() == "madera" else MaterialsRealistic.stone_wall()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = _preview.mesh
	mi.material_override = mat
	holder.add_child(mi)
	# Colisión según pieza
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group("builds")
	body.set_meta("build_root", holder)
	body.set_meta("build_material", get_material_for_piece())
	var shape: BoxShape3D = BoxShape3D.new()
	match current_piece:
		PIECE_WALL:
			shape.size = Vector3(GRID_STEP, 2.8, 0.25)
		PIECE_RAMP:
			shape.size = Vector3(GRID_STEP, 0.25, 3.4)
		_:
			shape.size = Vector3(GRID_STEP, 0.25, GRID_STEP)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	holder.add_child(body)
	return holder


## Desmonta la pieza más cercana apuntada (click derecho en modo build).
func try_remove() -> bool:
	if _player == null:
		return false
	var best: Node3D = null
	var best_d: float = 8.0
	for b: Node3D in _built:
		if not is_instance_valid(b):
			continue
		var d: float = b.global_position.distance_to(_player.global_position)
		if d < best_d:
			best_d = d
			best = b
	if best == null:
		return false
	var gs: Node = get_tree().root.get_node_or_null("GameSystem")
	if gs != null:
		var body: Node = best.get_node_or_null("StaticBody3D")
		var mat_id: String = "madera"
		if body != null and body.has_meta("build_material"):
			mat_id = String(body.get_meta("build_material"))
		gs.call("add_material", mat_id, COST)
	_built.erase(best)
	best.queue_free()
	return true


func get_built_count() -> int:
	return _built.size()
