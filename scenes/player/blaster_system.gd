class_name BlasterSystem
extends Node3D

## Blaster de Qi estilo Fortnite: disparo hitscan automático con cargador,
## recarga, dispersión según postura (ADS precisa), headshots x2,
## números de daño flotantes y tracers de energía.
## El jugador lo equipa con F (alterna con espada) y construye con X.

signal ammo_changed(current: int, mag: int, reloading: bool)
signal firing_started
signal firing_stopped

const MAG_SIZE: int = 24
const RELOAD_TIME: float = 1.6
const FIRE_INTERVAL: float = 0.115
const BASE_DAMAGE: float = 7.0
const HEADSHOT_MULT: float = 2.0
const RANGE: float = 90.0
const SPREAD_HIP: float = 2.6
const SPREAD_ADS: float = 0.35

var ammo: int = MAG_SIZE
var reloading: bool = false
var aiming: bool = false
var equipped: bool = false
var trigger_held: bool = false

var _fire_timer: float = 0.0
var _reload_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _muzzle: Node3D
var _model: Node3D


func _ready() -> void:
	_rng.seed = 777
	_build_model()
	visible = false


func _build_model() -> void:
	_model = Node3D.new()
	_model.name = "BlasterModel"
	add_child(_model)
	var gold: Material = HumanoidBuilder.make_material(Color(0.88, 0.70, 0.26), 0.3, 0.8)
	var dark: Material = HumanoidBuilder.make_material(Color(0.16, 0.17, 0.20), 0.45, 0.4)
	var jade: Material = HumanoidBuilder.make_material(Color(0.30, 0.80, 0.62), 0.2, 0.1)
	var grip: Material = HumanoidBuilder.make_material(Color(0.32, 0.18, 0.10), 0.7)
	# Cuerpo principal
	_model.add_child(HumanoidBuilder.make_box(Vector3(0.07, 0.11, 0.42), Vector3(0, 0, -0.08), dark))
	# Cañón largo con anillos de qi
	_model.add_child(HumanoidBuilder.make_cylinder(0.022, 0.026, 0.34, Vector3(0, 0.03, -0.42), gold))
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.35, 0.95, 0.85)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.30, 0.90, 0.80)
	ring_mat.emission_energy_multiplier = 2.4
	for ri: int in 3:
		var ring: MeshInstance3D = HumanoidBuilder.make_cylinder(0.04, 0.04, 0.025, Vector3(0, 0.03, -0.32 - float(ri) * 0.11), ring_mat)
		ring.rotation_degrees = Vector3(90, 0, 0)
		_model.add_child(ring)
	# Cámara de cristal de qi (núcleo)
	_model.add_child(HumanoidBuilder.make_sphere(0.045, Vector3(0, 0.02, -0.05), jade))
	# Mira: poste + anillo
	_model.add_child(HumanoidBuilder.make_box(Vector3(0.015, 0.05, 0.015), Vector3(0, 0.09, -0.38), dark))
	var sight_ring: MeshInstance3D = HumanoidBuilder.make_cylinder(0.035, 0.035, 0.012, Vector3(0, 0.11, -0.38), ring_mat)
	sight_ring.rotation_degrees = Vector3(90, 0, 0)
	_model.add_child(sight_ring)
	# Empuñadura y cargador curvado
	var grip_m: MeshInstance3D = HumanoidBuilder.make_box(Vector3(0.055, 0.15, 0.075), Vector3(0, -0.11, 0.06), grip)
	grip_m.rotation_degrees = Vector3(14, 0, 0)
	_model.add_child(grip_m)
	var mag: MeshInstance3D = HumanoidBuilder.make_box(Vector3(0.05, 0.16, 0.09), Vector3(0, -0.10, -0.14), gold)
	mag.rotation_degrees = Vector3(-10, 0, 0)
	_model.add_child(mag)
	# Culata corta
	_model.add_child(HumanoidBuilder.make_box(Vector3(0.06, 0.09, 0.14), Vector3(0, -0.01, 0.16), dark))
	_muzzle = Node3D.new()
	_muzzle.name = "Muzzle"
	_muzzle.position = Vector3(0, 0.03, -0.62)
	_model.add_child(_muzzle)


func equip() -> void:
	equipped = true
	visible = true
	cancel_reload()


func unequip() -> void:
	equipped = false
	visible = false
	aiming = false
	trigger_held = false
	cancel_reload()


func try_reload() -> void:
	if reloading or ammo >= MAG_SIZE:
		return
	reloading = true
	_reload_timer = RELOAD_TIME
	ammo_changed.emit(ammo, MAG_SIZE, true)


func cancel_reload() -> void:
	if reloading:
		reloading = false
		ammo_changed.emit(ammo, MAG_SIZE, false)


func _process(delta: float) -> void:
	if not equipped:
		return
	if reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			reloading = false
			ammo = MAG_SIZE
			ammo_changed.emit(ammo, MAG_SIZE, false)
	if _fire_timer > 0.0:
		_fire_timer -= delta
	# Disparo automático mientras se mantiene el gatillo
	if trigger_held and not reloading:
		if _fire_timer <= 0.0 and ammo > 0:
			_fire_once()
		elif ammo <= 0 and not reloading:
			try_reload()


func _fire_once() -> void:
	_fire_timer = FIRE_INTERVAL
	ammo -= 1
	ammo_changed.emit(ammo, MAG_SIZE, false)
	firing_started.emit()
	# Origen: cámara (precisión hitscan desde el centro de pantalla en ADS)
	var player: CharacterBody3D = get_parent() as CharacterBody3D
	if player == null:
		return
	var cam: Camera3D = _find_camera(player)
	var origin: Vector3
	var dir: Vector3
	if aiming and cam != null:
		origin = cam.global_position
		dir = -cam.global_transform.basis.z
	else:
		origin = global_position + Vector3(0, 1.35, 0)
		var facing: Vector3 = -player.global_transform.basis.z
		facing.y = 0.0
		dir = facing.normalized() if facing.length() > 0.01 else -player.global_transform.basis.z
	# Dispersión (hip más amplia; ADS casi láser)
	var spread_deg: float = SPREAD_ADS if aiming else SPREAD_HIP
	dir = _apply_spread(dir, spread_deg)
	_shoot_ray(player, origin, dir)
	if ammo <= 0:
		try_reload()


func _find_camera(player: Node) -> Camera3D:
	var spring: Node = player.get_node_or_null("CamYaw/CamPitch/CamSpring/Camera3D")
	if spring != null:
		return spring as Camera3D
	return null


func _apply_spread(dir: Vector3, spread_deg: float) -> Vector3:
	if spread_deg <= 0.01:
		return dir
	var yaw: float = _rng.randf_range(-spread_deg, spread_deg)
	var pitch: float = _rng.randf_range(-spread_deg * 0.7, spread_deg * 0.7)
	var basis_rot: Basis = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch))
	return (basis_rot * dir).normalized()


func _shoot_ray(player: Node3D, origin: Vector3, dir: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + dir * RANGE)
	query.collision_mask = 0xFFFFFFFF
	query.exclude = [player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	var end_pos: Vector3 = origin + dir * RANGE
	var hit_enemy: Node3D = null
	var hit_flora: Node = null
	var hit_pos: Vector3 = end_pos
	var is_headshot: bool = false
	if not hit.is_empty():
		hit_pos = hit.get("position", end_pos) as Vector3
		var collider: Object = hit.get("collider") as Object
		if collider != null:
			hit_enemy = _resolve_enemy(collider)
			hit_flora = _resolve_flora(collider)
			if hit_enemy != null:
				# Headshot si el impacto está en el tercio superior del enemigo
				var local_y: float = (player.global_position - hit_pos).y
				var enemy_top: float = hit_enemy.global_position.y + 1.8
				is_headshot = hit_pos.y > enemy_top - 0.55 or local_y < -1.2
			elif hit_flora != null:
				# Flora cosechable cuenta como impacto sin headshot
				pass
	# Tracer visual desde el cañón hasta el impacto
	_spawn_tracer(_muzzle_global(), hit_pos, is_headshot)
	_spawn_impact(hit_pos, is_headshot)
	if hit_enemy != null:
		var gs: Node = get_tree().root.get_node_or_null("GameSystem")
		var base_dmg: float = BASE_DAMAGE
		if gs != null:
			base_dmg = BASE_DAMAGE + float(gs.get("player_level")) * 0.9
		var dmg: float = base_dmg * (HEADSHOT_MULT if is_headshot else 1.0)
		_spawn_damage_number(hit_pos, dmg, is_headshot)
		if hit_enemy.has_method("take_damage"):
			hit_enemy.call("take_damage", dmg, player.global_position)
	elif hit_flora != null:
		var fdmg: float = BASE_DAMAGE + float(GameSystem.player_level) * 0.9 if GameSystem != null else BASE_DAMAGE
		_spawn_damage_number(hit_pos, fdmg, false)
		if hit_flora.has_method("take_damage"):
			hit_flora.call("take_damage", fdmg, player.global_position)


func _muzzle_global() -> Vector3:
	if _muzzle != null:
		return _muzzle.global_position
	return global_position + Vector3(0, 1.3, 0)


func _resolve_enemy(collider: Object) -> Node3D:
	var n: Node = collider as Node
	while n != null:
		if n.is_in_group("enemies"):
			return n as Node3D
		# Enemigos tienen el collider en sí mismos (CharacterBody) o en un hijo con meta
		if n.has_meta("enemy_root"):
			var root_n: Node = n.get_meta("enemy_root") as Node
			if root_n != null:
				return root_n as Node3D
		n = n.get_parent()
	# El collider puede ser el propio cuerpo del enemigo
	if collider is Node3D and (collider as Node).is_in_group("enemies"):
		return collider as Node3D
	return null


func _resolve_flora(collider: Object) -> Node:
	var n: Node = collider as Node
	while n != null:
		if n.has_meta("flora_root"):
			return n.get_meta("flora_root") as Node
		if n is ExoticFlora:
			return n
		n = n.get_parent()
	return null


func _spawn_tracer(from_pos: Vector3, to_pos: Vector3, headshot: bool) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 1.0, 0.85, 0.9) if not headshot else Color(1.0, 0.80, 0.30, 0.95)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mid: Vector3 = (from_pos + to_pos) * 0.5
	var length: float = from_pos.distance_to(to_pos)
	if length < 0.05:
		return
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = 0.018
	mesh.bottom_radius = 0.018
	mesh.height = length
	mesh.radial_segments = 6
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.global_position = mid
	# Orientar el cilindro (eje Y) hacia la dirección del disparo
	var dir: Vector3 = (to_pos - from_pos).normalized()
	var up_ref: Vector3 = Vector3.UP
	if absf(dir.dot(up_ref)) > 0.99:
		up_ref = Vector3.RIGHT
	var x_axis: Vector3 = up_ref.cross(dir).normalized()
	var z_axis: Vector3 = dir.cross(x_axis).normalized()
	mi.global_transform = Transform3D(Basis(x_axis, dir, z_axis), mid)
	scene.add_child(mi)
	var tween: Tween = mi.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.09)
	tween.tween_callback(mi.queue_free)


func _spawn_impact(at: Vector3, headshot: bool) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 1.0, 0.90, 0.9) if not headshot else Color(1.0, 0.82, 0.30, 0.95)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.09 if not headshot else 0.14
	mesh.height = mesh.radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.global_position = at
	scene.add_child(mi)
	var tween: Tween = mi.create_tween()
	tween.tween_property(mi, "scale", Vector3.ONE * 2.2, 0.10)
	tween.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.14)
	tween.tween_callback(mi.queue_free)


func _spawn_damage_number(at: Vector3, dmg: float, headshot: bool) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var label: Label3D = Label3D.new()
	label.text = ("¡%d!" % int(round(dmg))) if headshot else ("%d" % int(round(dmg)))
	label.font_size = 96 if headshot else 72
	label.pixel_size = 0.006
	label.modulate = Color(1.0, 0.82, 0.25) if headshot else Color(1.0, 0.95, 0.90)
	label.outline_size = 14
	label.outline_modulate = Color(0.05, 0.05, 0.05, 0.95)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.global_position = at + Vector3(_rng.randf_range(-0.15, 0.15), 0.35, 0)
	scene.add_child(label)
	var start_y: float = label.global_position.y
	var tween: Tween = label.create_tween()
	tween.tween_property(label, "global_position:y", start_y + 0.9, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.55)
	tween.tween_callback(label.queue_free)
