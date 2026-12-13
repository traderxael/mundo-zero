extends CharacterBody3D
class_name Player

## Lin Xiao: protagonista isekai. Tercera persona con SpringArm3D,
## movimiento, espada jian, dashes y habilidades del Sistema.

const SPEED: float = 7.0
const SPRINT_SPEED: float = 11.0
const GRAVITY: float = 22.0
const JUMP_VELOCITY: float = 7.5
const TURN_SPEED: float = 10.0
const ATTACK_RANGE: float = 2.6
const ATTACK_ARC_DOT: float = 0.35

var model: Node3D
var visual_root: Node3D
var sword_holder: Node3D
var cam_yaw: Node3D
var cam_pitch: Node3D
var cam_spring: SpringArm3D
var camera_ref: Camera3D

## Sistemas Fortnite
var blaster: BlasterSystem
var builder: BuildSystem
var weapon_mode: String = "espada" # "espada" | "blaster" | "build"

var _walk_phase: float = 0.0
var _attack_timer: float = 0.0
var _invuln_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_direction: Vector3 = Vector3.ZERO
var _dash_speed: float = 0.0
var _camera_sensitivity: float = 0.0032
var _time_alive: float = 0.0
var dead: bool = false

@onready var respawn_point: Marker3D = $SpawnPoint as Marker3D


func _ready() -> void:
	add_to_group("player")
	_build_visuals()
	_build_camera()
	_build_collision()
	_build_fortnite_systems()
	collision_layer = 2
	collision_mask = 1


func _build_fortnite_systems() -> void:
	blaster = BlasterSystem.new()
	blaster.name = "Blaster"
	add_child(blaster)
	# El blaster va en la mano izquierda (la espada queda en la derecha)
	var ante_izq: Node3D = model.get_node_or_null("antebrazo_izq") as Node3D
	var mano_izq: Node3D = null
	if ante_izq != null:
		mano_izq = ante_izq.get_node_or_null("mano") as Node3D
	if mano_izq != null:
		mano_izq.add_child(blaster)
		blaster.position = Vector3(0, -0.05, 0.02)
		blaster.rotation_degrees = Vector3(90, 0, 0)
	else:
		blaster.position = Vector3(-0.35, 1.05, 0.25)
	builder = BuildSystem.new()
	builder.name = "Builder"
	add_child(builder)
	blaster.ammo_changed.connect(func(_c: int, _m: int, _r: bool) -> void:
		_notify_hud())
	builder.build_mode_changed.connect(func(is_active: bool) -> void:
		if is_active:
			_set_weapon_mode("build")
		elif weapon_mode == "build":
			_set_weapon_mode("espada" if not blaster.equipped else "blaster")
		_notify_hud())


func _set_weapon_mode(mode: String) -> void:
	weapon_mode = mode
	if mode == "blaster":
		blaster.equip()
		if sword_holder != null:
			sword_holder.visible = false
	elif mode == "espada":
		blaster.unequip()
		if sword_holder != null:
			sword_holder.visible = true
	elif mode == "build":
		blaster.unequip()
		if sword_holder != null:
			sword_holder.visible = false
	_notify_hud()


func _notify_hud() -> void:
	var hud: Node = get_tree().current_scene.get_node_or_null("HUD") if get_tree().current_scene != null else null
	if hud != null and hud.has_method("refresh_fortnite_ui"):
		hud.call("refresh_fortnite_ui")


func get_weapon_mode() -> String:
	return weapon_mode


func get_blaster() -> BlasterSystem:
	return blaster


func get_builder() -> BuildSystem:
	return builder


func _build_visuals() -> void:
	visual_root = Node3D.new()
	visual_root.name = "VisualRoot"
	add_child(visual_root)

	model = HumanoidReal.build({
		"skin": Color(0.93, 0.72, 0.56),
		"hair": Color(0.07, 0.06, 0.07),
		"robe": Color(0.93, 0.91, 0.85),
		"pants": Color(0.16, 0.20, 0.28),
		"belt": Color(0.10, 0.45, 0.34),
		"trim": Color(0.85, 0.68, 0.25),
		"buns": true,
		"male": true,
	})
	model.name = "LinXiao"
	visual_root.add_child(model)

	# Espada jian en la mano derecha (empuñada en el antebrazo/mano real)
	sword_holder = Node3D.new()
	sword_holder.name = "SwordHolder"
	var ante_der: Node3D = model.get_node_or_null("antebrazo_der") as Node3D
	var mano: Node3D = null
	if ante_der != null:
		mano = ante_der.get_node_or_null("mano") as Node3D
	if mano != null:
		mano.add_child(sword_holder)
		sword_holder.position = Vector3(0, -0.06, 0.01)
		sword_holder.rotation_degrees = Vector3(90, 0, 0)
	else:
		var brazo_der2: Node3D = model.get_node_or_null("brazo_der") as Node3D
		if brazo_der2 != null:
			brazo_der2.add_child(sword_holder)
			sword_holder.position = Vector3(0, -0.55, 0.02)
			sword_holder.rotation_degrees = Vector3(-90, 0, 0)
	var jian: Node3D = HumanoidReal.make_jian()
	sword_holder.add_child(jian)


func _build_camera() -> void:
	cam_yaw = Node3D.new()
	cam_yaw.name = "CamYaw"
	cam_yaw.position = Vector3(0, 1.7, 0)
	add_child(cam_yaw)

	cam_pitch = Node3D.new()
	cam_pitch.name = "CamPitch"
	cam_yaw.add_child(cam_pitch)

	cam_spring = SpringArm3D.new()
	cam_spring.name = "CamSpring"
	cam_spring.spring_length = 7.0
	cam_spring.margin = 0.3
	cam_spring.collision_mask = 1
	cam_pitch.add_child(cam_spring)

	var camera: Camera3D = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 62.0
	cam_spring.add_child(camera)
	camera.current = true
	camera_ref = camera
	cam_spring.add_excluded_object(get_rid())
	cam_pitch.rotation_degrees = Vector3(-18, 0, 0)


func _build_collision() -> void:
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 0.38
	shape.height = 1.7
	var col: CollisionShape3D = CollisionShape3D.new()
	col.name = "Body"
	col.shape = shape
	col.position = Vector3(0, 0.9, 0)
	add_child(col)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		var mouse_mode: int = Input.mouse_mode
		if mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		cam_yaw.rotate_y(-motion.relative.x * _camera_sensitivity)
		cam_pitch.rotate_x(-motion.relative.y * _camera_sensitivity)
		cam_pitch.rotation_degrees.x = clampf(cam_pitch.rotation_degrees.x, -55.0, 35.0)
	# ===== Modo construcción (tiene prioridad sobre combate) =====
	if event.is_action_pressed("build_mode"):
		if builder != null:
			builder.toggle()
		get_viewport().set_input_as_handled()
		return
	if weapon_mode == "build" and builder != null and builder.active:
		if event.is_action_pressed("build_piece_1"):
			builder.set_piece(BuildSystem.PIECE_WALL)
		elif event.is_action_pressed("build_piece_2"):
			builder.set_piece(BuildSystem.PIECE_RAMP)
		elif event.is_action_pressed("build_piece_3"):
			builder.set_piece(BuildSystem.PIECE_FLOOR)
		elif event.is_action_pressed("build_confirm"):
			builder.try_place()
		elif event.is_action_pressed("aim"):
			builder.try_remove()
		_notify_hud()
		# Mientras construye, no ataca ni usa habilidades
		if event.is_action_pressed("build_confirm") or event.is_action_pressed("aim"):
			get_viewport().set_input_as_handled()
			return
	# ===== Swap espada <-> blaster (F) =====
	if event.is_action_pressed("weapon_swap"):
		if weapon_mode == "blaster":
			_set_weapon_mode("espada")
		else:
			_set_weapon_mode("blaster")
		get_viewport().set_input_as_handled()
		return
	# ===== ADS (RMB): apuntado con mira -> zoom + precisión =====
	if event.is_action_pressed("aim") and weapon_mode == "blaster" and blaster != null:
		blaster.aiming = true
		_update_ads_camera(true)
	if event.is_action_released("aim") and blaster != null:
		blaster.aiming = false
		_update_ads_camera(false)
	# ===== Disparo (LMB mantenido = automático) =====
	if event.is_action_pressed("attack") and weapon_mode == "blaster" and blaster != null:
		blaster.trigger_held = true
	if event.is_action_released("attack") and blaster != null:
		blaster.trigger_held = false
	# ===== Recarga con R (prioriza sobre poción de Qi) =====
	if event.is_action_pressed("reload"):
		if weapon_mode == "blaster" and blaster != null:
			blaster.try_reload()
			_notify_hud()
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("attack") and weapon_mode != "blaster":
		_try_attack()
	if event.is_action_pressed("skill_dash"):
		_try_dash("dash_viento", false)
	if event.is_action_pressed("skill_1") and weapon_mode != "build":
		_use_corte_qi()
	if event.is_action_pressed("skill_2"):
		_try_dash("pasos_bruma", true)
	if event.is_action_pressed("skill_3") and weapon_mode != "build":
		_use_palma_jade()
	if event.is_action_pressed("skill_4") and weapon_mode != "build":
		_use_respiracion_dragon()
	if event.is_action_pressed("skill_5") and weapon_mode != "build":
		_use_espada_cielo()
	if event.is_action_pressed("heal_potion"):
		if GameSystem.remove_item("pocion_vida", 1):
			GameSystem.heal(45.0)
	if event.is_action_pressed("qi_potion"):
		# Solo si no estamos en modo blaster (R ya se usó para recargar)
		if weapon_mode != "blaster" and GameSystem.remove_item("pocion_qi", 1):
			GameSystem.qi = clampf(GameSystem.qi + 40.0, 0.0, GameSystem.max_qi)
			GameSystem.qi_changed.emit()
	if event.is_action_pressed("reload") and weapon_mode == "blaster":
		# (ya manejado arriba; mantener compatibilidad)
		pass


## ADS: acerca la cámara sobre el hombro, reduce FOV (zoom) y baja la
## sensibilidad del ratón. Al soltar RMB se restaura.
func _update_ads_camera(on: bool) -> void:
	if camera_ref == null or cam_spring == null:
		return
	if blaster != null:
		blaster.aiming = on
	if on:
		cam_spring.spring_length = 3.2
		camera_ref.fov = 46.0
		_camera_sensitivity = 0.0018
		# El cuerpo mira hacia donde apunta la cámara
		if cam_yaw != null:
			visual_root.rotation.y = cam_yaw.rotation.y
	else:
		cam_spring.spring_length = 7.0
		camera_ref.fov = 62.0
		_camera_sensitivity = 0.0032
	_notify_hud()


func is_aiming() -> bool:
	return blaster != null and blaster.aiming


func _check_lava_damage(delta: float) -> void:
	# Daño continuo si el jugador está sobre el lago de lava (centro volcán)
	var world: Node = get_tree().current_scene.find_child("World", true, false) if get_tree().current_scene != null else null
	var volcano_pos: Vector3 = Vector3(78, 0, -78)
	if world != null and world.has_method("ground_pos"):
		volcano_pos = world.get("VOLCANO_POS") as Vector3 if world.get("VOLCANO_POS") != null else volcano_pos
	var flat: Vector3 = Vector3(global_position.x, 0, global_position.z)
	var center_flat: Vector3 = Vector3(volcano_pos.x, 0, volcano_pos.z)
	if flat.distance_to(center_flat) < 10.5:
		take_damage(22.0 * delta)


func _physics_process(delta: float) -> void:
	_time_alive += delta
	if _attack_timer > 0.0:
		_attack_timer -= delta
	if _invuln_timer > 0.0:
		_invuln_timer -= delta
	if dead:
		velocity = Vector3.ZERO
		move_and_slide()
		return
	_check_lava_damage(delta)
	# Al apuntar, el cuerpo sigue la cámara (strafe de shooter)
	if is_aiming() and cam_yaw != null:
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, cam_yaw.rotation.y, clampf(12.0 * delta, 0.0, 1.0))

	# Dirección desde input, relativa a la cámara
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_yaw: Basis = cam_yaw.global_transform.basis
	var forward: Vector3 = -basis_yaw.z
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = basis_yaw.x
	right.y = 0.0
	right = right.normalized()
	var wish_dir: Vector3 = (forward * -input_dir.y + right * input_dir.x)
	if wish_dir.length() > 0.01:
		wish_dir = wish_dir.normalized()

	var sprinting: bool = Input.is_action_pressed("sprint")
	var speed: float = SPRINT_SPEED if sprinting else SPEED

	if _dash_timer > 0.0:
		_dash_timer -= delta
		velocity.x = _dash_direction.x * _dash_speed
		velocity.z = _dash_direction.z * _dash_speed
	else:
		velocity.x = wish_dir.x * speed
		velocity.z = wish_dir.z * speed

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		if Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
		elif velocity.y < 0.0:
			velocity.y = -0.5

	move_and_slide()

	# Orientar el modelo hacia el movimiento (o hacia la cámara al atacar)
	var moving: bool = wish_dir.length() > 0.05
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	if moving and _dash_timer <= 0.0:
		var target_yaw: float = atan2(-wish_dir.x, -wish_dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(TURN_SPEED * delta, 0.0, 1.0))
	elif _dash_timer > 0.0 and _dash_direction.length() > 0.01:
		var dash_yaw: float = atan2(-_dash_direction.x, -_dash_direction.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, dash_yaw, clampf(14.0 * delta, 0.0, 1.0))

	# Animación procedural
	var animating: bool = horizontal_speed > 0.4 and is_on_floor()
	if animating:
		_walk_phase += delta * horizontal_speed * 1.35
		HumanoidReal.animate_walk(model, _walk_phase, 0.55)
	elif _attack_timer > 0.0:
		_animate_attack()
	else:
		HumanoidReal.animate_idle(model, _time_alive)
	if _dash_timer > 0.0:
		model.rotation.x = 0.18

	# Respawn visual al morir
	if GameSystem.hp <= 0.0 and not dead:
		dead = true
		_die()


func _animate_attack() -> void:
	var windup_end: float = 0.12
	var t: float = 0.38 - _attack_timer
	var brazo_der: Node3D = model.get_node_or_null("brazo_der") as Node3D
	var ante_der: Node3D = model.get_node_or_null("antebrazo_der") as Node3D
	var brazo_izq: Node3D = model.get_node_or_null("brazo_izq") as Node3D
	if brazo_der == null:
		return
	if t < windup_end:
		# Preparación: hombro atrás/arriba, codo flexionado cargando el corte
		brazo_der.rotation = Vector3(deg_to_rad(-115.0), 0, deg_to_rad(18.0))
		if ante_der != null:
			ante_der.rotation.x = deg_to_rad(-55.0)
	else:
		var swing: float = clampf((t - windup_end) / 0.16, 0.0, 1.0)
		brazo_der.rotation = Vector3(deg_to_rad(lerpf(-115.0, 40.0, swing)), 0, deg_to_rad(lerpf(18.0, -12.0, swing)))
		if ante_der != null:
			ante_der.rotation.x = deg_to_rad(lerpf(-55.0, -8.0, swing))
	if brazo_izq != null:
		brazo_izq.rotation.x = deg_to_rad(-20.0)


func _die() -> void:
	model.rotation.x = deg_to_rad(-90.0)
	await get_tree().create_timer(2.5).timeout
	if not is_inside_tree():
		return
	dead = false
	model.rotation = Vector3.ZERO
	HumanoidReal.reset_pose(model)
	if respawn_point != null:
		global_position = respawn_point.global_position + Vector3(0, 0.5, 0)
	GameSystem.hp = GameSystem.max_hp
	GameSystem.qi = GameSystem.max_qi
	GameSystem.health_changed.emit()
	GameSystem.qi_changed.emit()
	velocity = Vector3.ZERO


func take_damage(amount: float) -> void:
	if dead or _invuln_timer > 0.0:
		return
	GameSystem.take_damage(amount)
	_flash_damage()


func _flash_damage() -> void:
	var tween: Tween = create_tween()
	tween.tween_property(visual_root, "scale", Vector3.ONE * 1.04, 0.06)
	tween.tween_property(visual_root, "scale", Vector3.ONE, 0.12)


func respawn_at(point: Vector3) -> void:
	global_position = point + Vector3(0, 0.6, 0)
	velocity = Vector3.ZERO


func _facing_dir() -> Vector3:
	var f: Vector3 = -visual_root.global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.01:
		f = -cam_yaw.global_transform.basis.z
		f.y = 0.0
	return f.normalized()


func _get_attack_origin() -> Vector3:
	return global_position + Vector3(0, 1.1, 0)


func _try_attack() -> void:
	if dead or _attack_timer > 0.0:
		return
	_attack_timer = 0.38
	var origin: Vector3 = _get_attack_origin()
	var facing: Vector3 = _facing_dir()
	var damage: float = GameSystem.get_attack_power()
	var _hit_any: bool = false
	for body: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node3D = body as Node3D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_dead") and bool(enemy.call("is_dead")):
			continue
		var to_enemy: Vector3 = enemy.global_position - origin
		var dist: float = to_enemy.length()
		if dist <= ATTACK_RANGE:
			var flat: Vector3 = to_enemy
			flat.y = 0.0
			if flat.length() > 0.01 and flat.normalized().dot(facing) >= ATTACK_ARC_DOT:
				if enemy.has_method("take_damage"):
					enemy.call("take_damage", damage, global_position)
					_hit_any = true
	# Cosecha Fortnite: golpear flora/rocas/árboles da madera/piedra
	var harvested: bool = _try_harvest_melee(origin, facing, damage)
	if harvested:
		_hit_any = true
	# Efecto de corte visible
	_spawn_slash_effect(origin + facing * 1.2, facing)


## Raycast corto hacia adelante: si golpea un harvestable, le aplica daño
## (la flora da materiales por golpe; árboles/rocas genéricos también).
func _try_harvest_melee(origin: Vector3, facing: Vector3, damage: float) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + facing * (ATTACK_RANGE + 0.6))
	query.collision_mask = 1
	query.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider") as Object
	if collider == null:
		return false
	var node: Node = collider as Node
	# Flora exótica cosechable (setas, cactus, rocas volcánicas)
	while node != null:
		if node.has_meta("flora_root"):
			var flora: Node = node.get_meta("flora_root") as Node
			if flora != null and flora.has_method("take_damage"):
				flora.call("take_damage", damage, global_position)
				return true
		if node is ExoticFlora:
			node.call("take_damage", damage, global_position)
			return true
		node = node.get_parent()
	# Árboles/rocas genéricos del mundo: marcarlos con grupo harvestables en el futuro;
	# por ahora, cosecha por proximidad a troncos con materiales PBR (heurística por nombre)
	var col_node: Node = collider as Node
	var p: Node = col_node
	while p != null:
		if p.is_in_group("harvestables"):
			# Grupo compartido con flora: buscar el dueño
			if p.has_meta("flora_owner"):
				var owner_n: Node = p.get_meta("flora_owner") as Node
				if owner_n != null and owner_n.has_method("take_damage"):
					owner_n.call("take_damage", damage, global_position)
					return true
		p = p.get_parent()
	return false


func _spawn_slash_effect(at: Vector3, facing: Vector3) -> void:
	var holder: Node3D = Node3D.new()
	holder.name = "SlashEffect"
	holder.global_position = at
	holder.rotation.y = atan2(facing.x, facing.z)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.95, 0.90, 0.85)
	mat.emission_enabled = true
	mat.emission = Color(0.35, 0.85, 0.75)
	mat.emission_energy_multiplier = 2.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(1.7, 0.10, 0.06)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.rotation_degrees = Vector3(0, 0, -28)
	holder.add_child(mi)
	mi.scale = Vector3(0.4, 1.0, 1.0)
	get_tree().current_scene.add_child(holder)
	var tween: Tween = holder.create_tween()
	tween.tween_property(mi, "scale", Vector3(1.3, 1.0, 1.0), 0.09)
	tween.parallel().tween_property(mi, "rotation_degrees:z", -55.0, 0.14)
	tween.tween_property(mi, "scale", Vector3(0.01, 1.0, 1.0), 0.10)
	tween.tween_callback(holder.queue_free)


func _try_dash(skill_id: String, intangible: bool) -> void:
	if dead:
		return
	if not GameSystem.try_use_skill(skill_id):
		return
	var dir: Vector3 = _facing_dir()
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input_dir.length() > 0.1:
		var basis_yaw: Basis = cam_yaw.global_transform.basis
		var forward: Vector3 = -basis_yaw.z
		forward.y = 0.0
		dir = (forward * -input_dir.y + basis_yaw.x * input_dir.x).normalized()
	_dash_direction = dir
	_dash_timer = 0.22 if intangible else 0.18
	_dash_speed = 26.0 if intangible else 22.0
	if intangible:
		_invuln_timer = 0.45
	# Estela visual
	for i: int in 4:
		_spawn_ghost()


func _spawn_ghost() -> void:
	var ghost: Node3D = Node3D.new()
	ghost.name = "DashGhost"
	ghost.position = global_position + Vector3(0, 0.9, 0)
	ghost.rotation = visual_root.rotation
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.90, 0.85, 0.35)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh: CapsuleMesh = CapsuleMesh.new()
	mesh.radius = 0.36
	mesh.height = 1.7
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	ghost.add_child(mi)
	get_tree().current_scene.add_child(ghost)
	var tween: Tween = ghost.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tween.tween_callback(ghost.queue_free)


func _use_corte_qi() -> void:
	if dead or not GameSystem.try_use_skill("corte_qi"):
		return
	var origin: Vector3 = _get_attack_origin()
	var dir: Vector3 = _facing_dir()
	var qi_mat: StandardMaterial3D = StandardMaterial3D.new()
	qi_mat.albedo_color = Color(0.40, 0.95, 0.85, 0.9)
	qi_mat.emission_enabled = true
	qi_mat.emission = Color(0.30, 0.90, 0.80)
	qi_mat.emission_energy_multiplier = 3.0
	qi_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qi_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.85, 0.16, 0.08)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = qi_mat
	var proj: Node3D = Node3D.new()
	proj.name = "CorteQi"
	proj.add_child(mi)
	proj.global_position = origin + dir * 0.8
	proj.rotation.y = atan2(dir.x, dir.z)
	get_tree().current_scene.add_child(proj)
	var target: Vector3 = origin + dir * 18.0
	var tween: Tween = proj.create_tween()
	tween.tween_property(proj, "global_position", target, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(proj.queue_free)
	_apply_projectile_damage(proj, dir, 18.0, GameSystem.get_attack_power() * 1.9)


func _apply_projectile_damage(proj: Node3D, dir: Vector3, range_dist: float, damage: float) -> void:
	var start: Vector3 = proj.global_position
	for body: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node3D = body as Node3D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_dead") and bool(enemy.call("is_dead")):
			continue
		var to_enemy: Vector3 = enemy.global_position - start
		var along: float = to_enemy.dot(dir)
		if along < 0.0 or along > range_dist:
			continue
		var closest: Vector3 = start + dir * along
		var perp: Vector3 = enemy.global_position - closest
		perp.y = 0.0
		if perp.length() <= 1.1:
			if enemy.has_method("take_damage"):
				enemy.call("take_damage", damage, global_position)


func _use_palma_jade() -> void:
	if dead or not GameSystem.try_use_skill("palma_jade"):
		return
	var origin: Vector3 = _get_attack_origin()
	var radius: float = 4.2
	var damage: float = GameSystem.get_attack_power() * 1.6
	# Anillo expansivo
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.95, 0.60, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.30, 0.85, 0.40)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = torus
	mi.material_override = mat
	mi.rotation_degrees = Vector3(90, 0, 0)
	var holder: Node3D = Node3D.new()
	holder.add_child(mi)
	holder.global_position = origin + Vector3(0, -0.6, 0)
	get_tree().current_scene.add_child(holder)
	var tween: Tween = holder.create_tween()
	tween.tween_property(mi, "scale", Vector3(radius, radius, 1.0), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.45)
	tween.tween_callback(holder.queue_free)
	for body: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node3D = body as Node3D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_dead") and bool(enemy.call("is_dead")):
			continue
		if enemy.global_position.distance_to(origin) <= radius:
			if enemy.has_method("take_damage"):
				enemy.call("take_damage", damage, global_position)


func _use_respiracion_dragon() -> void:
	if dead or not GameSystem.try_use_skill("respiracion_dragon"):
		return
	var origin: Vector3 = _get_attack_origin()
	var dir: Vector3 = _facing_dir()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.18, 0.75)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.10)
	mat.emission_energy_multiplier = 3.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cone: CylinderMesh = CylinderMesh.new()
	cone.top_radius = 0.25
	cone.bottom_radius = 2.4
	cone.height = 9.0
	cone.radial_segments = 16
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cone
	mi.material_override = mat
	var holder: Node3D = Node3D.new()
	holder.name = "DragonBreath"
	holder.add_child(mi)
	mi.position = Vector3(0, 0, -4.5)
	mi.rotation_degrees = Vector3(90, 0, 0)
	holder.global_position = origin + dir * 0.5
	holder.rotation.y = atan2(dir.x, dir.z)
	get_tree().current_scene.add_child(holder)
	var tween: Tween = holder.create_tween()
	tween.tween_property(holder, "scale", Vector3(1.25, 1.25, 1.25), 0.15)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tween.tween_callback(holder.queue_free)
	var damage: float = GameSystem.get_attack_power() * 3.2
	for body: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node3D = body as Node3D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_dead") and bool(enemy.call("is_dead")):
			continue
		var to_enemy: Vector3 = enemy.global_position - origin
		var along: float = to_enemy.dot(dir)
		if along < 0.0 or along > 9.5:
			continue
		var closest: Vector3 = origin + dir * along
		var perp: Vector3 = enemy.global_position - closest
		perp.y = 0.0
		var width: float = lerpf(0.8, 3.0, along / 9.5)
		if perp.length() <= width:
			if enemy.has_method("take_damage"):
				enemy.call("take_damage", damage, global_position)


func _use_espada_cielo() -> void:
	if dead or not GameSystem.try_use_skill("espada_cielo"):
		return
	_attack_timer = 0.38
	var origin: Vector3 = _get_attack_origin()
	var facing: Vector3 = _facing_dir()
	var target_point: Vector3 = origin + facing * 2.2
	# Haz vertical
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.92, 1.0, 0.8)
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.80, 1.0)
	mat.emission_energy_multiplier = 3.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.55
	cyl.height = 14.0
	cyl.radial_segments = 16
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = mat
	var holder: Node3D = Node3D.new()
	holder.add_child(mi)
	holder.global_position = target_point + Vector3(0, 5.0, 0)
	get_tree().current_scene.add_child(holder)
	mi.scale = Vector3(0.3, 1.0, 0.3)
	var tween: Tween = holder.create_tween()
	tween.tween_property(mi, "scale", Vector3(1.4, 1.0, 1.4), 0.18)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tween.tween_callback(holder.queue_free)
	var damage: float = GameSystem.get_attack_power() * 2.4
	for body: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node3D = body as Node3D
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.has_method("is_dead") and bool(enemy.call("is_dead")):
			continue
		if enemy.global_position.distance_to(target_point) <= 2.4:
			if enemy.has_method("take_damage"):
				enemy.call("take_damage", damage, global_position)
	_spawn_slash_effect(target_point, facing)


func play_levelup_effect() -> void:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.35, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.75, 0.25)
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.9
	cyl.bottom_radius = 0.9
	cyl.height = 6.0
	cyl.radial_segments = 20
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = mat
	var holder: Node3D = Node3D.new()
	holder.add_child(mi)
	holder.global_position = global_position + Vector3(0, 3.0, 0)
	get_tree().current_scene.add_child(holder)
	var tween: Tween = holder.create_tween()
	tween.tween_property(holder, "rotation:y", PI * 2.0, 1.1)
	tween.parallel().tween_property(mat, "albedo_color:a", 0.0, 1.1)
	tween.tween_callback(holder.queue_free)
