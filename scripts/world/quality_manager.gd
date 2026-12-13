extends Node

## Calidad adaptativa automática: mide FPS reales y degrada en escalones
## (escala de render, niebla volumétrica, SDFGI, SSAO, DOF, sombras,
## distancia de niebla) para que el juego corra fluido también en GPUs viejas.
## El jugador puede forzar nivel con --quality=low|medium|high|ultra o tecla F9
## (cicla bajo -> medio -> alto -> ultra) sin reiniciar.

signal quality_changed(level_name: String)

enum Level { LOW, MEDIUM, HIGH, ULTRA }

const NAMES: Array[String] = ["BAJA", "MEDIA", "ALTA", "ULTRA"]
const MEASURE_SECONDS: float = 2.5
const DOWNGRADE_FPS: float = 38.0
const UPGRADE_FPS: float = 55.0

var level: int = Level.HIGH
var forced: bool = false
var _measure_time: float = 0.0
var _frames: int = 0
var _cooldown: float = 4.0
var _env: Environment
var _sun: DirectionalLight3D
var _cam_attr: CameraAttributesPractical
var _world_env: WorldEnvironment


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Detectar GPU/args: forzar si viene --quality=
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for a: String in args:
		if a.begins_with("--quality="):
			var q: String = a.trim_prefix("--quality=").to_lower()
			forced = true
			match q:
				"low", "baja": level = Level.LOW
				"medium", "media": level = Level.MEDIUM
				"ultra": level = Level.ULTRA
				_: level = Level.HIGH
		if a.begins_with("--no-adaptive"):
			forced = true
	call_deferred("_find_targets_and_apply")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		forced = true
		level = (level + 1) % 4
		_apply(level)
		quality_changed.emit(NAMES[level])
		print("[Quality] Manual -> ", NAMES[level])


func _find_targets_and_apply() -> void:
	# Buscar el WorldEnvironment y el sol creados por el WorldBuilder
	var we_list: Array[Node] = get_tree().get_nodes_in_group("world_environment")
	if we_list.is_empty():
		# Buscar por tipo en toda la escena
		var stack: Array = [get_tree().current_scene]
		while not stack.is_empty():
			var n: Node = stack.pop_back() as Node
			if n is WorldEnvironment:
				_world_env = n as WorldEnvironment
				break
			if n != null:
				for c: Node in n.get_children():
					stack.append(c)
	else:
		_world_env = we_list[0] as WorldEnvironment
	if _world_env == null:
		# Fallback: crear entorno mínimo LOW si aún no existe
		push_warning("[Quality] Sin WorldEnvironment al inicio; se aplicará LOW al encontrarlo")
		return
	_env = _world_env.environment
	_cam_attr = _world_env.camera_attributes as CameraAttributesPractical
	# Sol: primer DirectionalLight3D
	var lights: Array[Node] = get_tree().get_nodes_in_group("directional_light")
	if lights.size() > 0:
		_sun = lights[0] as DirectionalLight3D
	else:
		var stack2: Array = [get_tree().current_scene]
		while not stack2.is_empty():
			var n2: Node = stack2.pop_back() as Node
			if n2 is DirectionalLight3D:
				_sun = n2 as DirectionalLight3D
				break
			if n2 != null:
				for c2: Node in n2.get_children():
					stack2.append(c2)
	_apply(level)
	quality_changed.emit(NAMES[level])


func refresh_targets() -> void:
	_world_env = null
	_env = null
	_sun = null
	_cam_attr = null
	_find_targets_and_apply()


func _process(delta: float) -> void:
	if forced:
		return
	if _env == null:
		# Intentar localizar de nuevo (el mundo puede tardar en _ready)
		_measure_time += delta
		if _measure_time > 1.0:
			_measure_time = 0.0
			_find_targets_and_apply()
		return
	_frames += 1
	_measure_time += delta
	if _cooldown > 0.0:
		_cooldown -= delta
	if _measure_time >= MEASURE_SECONDS:
		var fps: float = float(_frames) / _measure_time
		_frames = 0
		_measure_time = 0.0
		if _cooldown > 0.0:
			return
		if fps < DOWNGRADE_FPS and level > Level.LOW:
			level -= 1
			_apply(level)
			quality_changed.emit(NAMES[level])
			_cooldown = 3.0
			print("[Quality] FPS ", roundi(fps), " -> bajo a ", NAMES[level])
		elif fps > UPGRADE_FPS and level < Level.ULTRA:
			# Solo subir si veníamos de forzado bajo; en auto arrancamos en ALTA
			pass


func _apply(lvl: int) -> void:
	if _env == null:
		return
	var vp: Viewport = get_viewport()
	match lvl:
		Level.LOW:
			# Escala de render al 60% (el mayor ahorro en GPUs débiles)
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 0.62
			_env.volumetric_fog_enabled = false
			_env.sdfgi_enabled = false
			_env.ssao_enabled = false
			_env.fog_enabled = true
			_env.fog_density = 0.010
			_env.fog_sky_affect = 0.6
			_env.glow_enabled = false
			if _sun != null:
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				_sun.directional_shadow_max_distance = 120.0
			if _cam_attr != null:
				_cam_attr.dof_blur_far_enabled = false
				_cam_attr.dof_blur_near_enabled = false
		Level.MEDIUM:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 0.82
			_env.volumetric_fog_enabled = false
			_env.sdfgi_enabled = false
			_env.ssao_enabled = true
			_env.fog_enabled = true
			_env.fog_density = 0.006
			_env.glow_enabled = true
			_env.glow_intensity = 0.25
			if _sun != null:
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				_sun.directional_shadow_max_distance = 160.0
			if _cam_attr != null:
				_cam_attr.dof_blur_far_enabled = false
		Level.HIGH:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 1.0
			_env.volumetric_fog_enabled = true
			_env.volumetric_fog_density = 0.022
			_env.sdfgi_enabled = true
			_env.ssao_enabled = true
			_env.fog_density = 0.0045
			_env.glow_enabled = true
			_env.glow_intensity = 0.35
			if _sun != null:
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				_sun.directional_shadow_max_distance = 220.0
			if _cam_attr != null:
				_cam_attr.dof_blur_far_enabled = true
		Level.ULTRA:
			vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			vp.scaling_3d_scale = 1.0
			_env.volumetric_fog_enabled = true
			_env.volumetric_fog_density = 0.035
			_env.sdfgi_enabled = true
			_env.ssao_enabled = true
			_env.fog_density = 0.0045
			_env.glow_enabled = true
			_env.glow_intensity = 0.35
			if _sun != null:
				_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
				_sun.directional_shadow_max_distance = 260.0
			if _cam_attr != null:
				_cam_attr.dof_blur_far_enabled = true
				_cam_attr.dof_blur_near_enabled = true
	print("[Quality] Nivel: ", NAMES[level])


func get_level_name() -> String:
	return NAMES[level]


func get_level() -> int:
	return level


func set_forced_level(new_level: int) -> void:
	forced = true
	level = clampi(new_level, 0, 3)
	_apply(level)
	quality_changed.emit(NAMES[level])
