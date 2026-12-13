extends CanvasLayer

## HUD principal: barras PV/Qi/XP, tracker de misión, habilidades,
## diálogo, ventana del Sistema (Tab), banners y ayuda de controles.

const SKILL_ORDER: Array[String] = ["dash_viento", "corte_qi", "pasos_bruma", "palma_jade", "respiracion_dragon", "espada_cielo"]

var _hp_bar: ProgressBar
var _hp_label: Label
var _qi_bar: ProgressBar
var _qi_label: Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _level_label: Label
var _title_label: Label
var _gold_label: Label
var _tracker_title: Label
var _tracker_text: Label
var _tracker_panel: PanelContainer
var _skill_slots: Dictionary = {}
var _boss_bar_panel: PanelContainer
var _boss_hp_bar: ProgressBar
var _boss_name_label: Label
var _banner_label: Label
var _toast_label: Label
var _interact_label: Label
var _dialogue_panel: PanelContainer
var _dialogue_speaker: Label
var _dialogue_text: Label
var _dialogue_hint: Label
var _system_panel: PanelContainer
var _system_content: Label
var _controls_panel: PanelContainer
var _death_overlay: ColorRect
var _intro_panel: PanelContainer
# --- Fortnite: crosshair, ammo, modo y materiales ---
var _crosshair: Control
var _crosshair_gap: float = 14.0
var _ammo_label: Label
var _mode_label: Label
var _materials_label: Label
var _build_selector: HBoxContainer
var _build_slot_panels: Dictionary = {}
var _fortnite_panel: PanelContainer
var _quality_label: Label

var _player: Node3D
var _dialogue_active: bool = false
var _dialogue_lines: Array = []
var _dialogue_index: int = 0
var _dialogue_npc_id: String = ""
var _nearby_npc: Node = null
var _objective_marker: Node3D
var _objective_beam: Node3D
var _marker_time: float = 0.0
var _boss_ref: Node = null
var _toast_timer: float = 0.0
var _system_open: bool = false
var _intro_done: bool = false


func _ready() -> void:
	layer = 10
	_build_ui()
	_connect_signals()
	_find_player_deferred()
	# Capturar ratón para la cámara
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_refresh_all()


func _find_player_deferred() -> void:
	await get_tree().process_frame
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		_player = players[0] as Node3D
	_create_objective_marker()
	_update_boss_ref()


func _create_objective_marker() -> void:
	if _objective_marker != null:
		return
	_objective_marker = Node3D.new()
	_objective_marker.name = "ObjectiveMarker3D"
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.95, 0.85, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(0.25, 0.85, 0.75)
	mat.emission_energy_multiplier = 2.4
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var diamond: MeshInstance3D = HumanoidBuilder.make_box(Vector3(0.45, 0.45, 0.45), Vector3.ZERO, mat)
	diamond.rotation_degrees = Vector3(45, 45, 0)
	_objective_marker.add_child(diamond)
	var beam_mat: StandardMaterial3D = StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.35, 0.95, 0.85, 0.28)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.emission_enabled = true
	beam_mat.emission = Color(0.25, 0.85, 0.75)
	beam_mat.emission_energy_multiplier = 1.2
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var beam_mesh: CylinderMesh = CylinderMesh.new()
	beam_mesh.top_radius = 0.35
	beam_mesh.bottom_radius = 0.55
	beam_mesh.height = 22.0
	beam_mesh.radial_segments = 12
	var beam: MeshInstance3D = MeshInstance3D.new()
	beam.mesh = beam_mesh
	beam.material_override = beam_mat
	beam.position = Vector3(0, 11.0, 0)
	_objective_beam = beam
	_objective_marker.add_child(beam)
	get_tree().current_scene.add_child(_objective_marker)
	_objective_marker.visible = false


func _update_boss_ref() -> void:
	_boss_ref = null
	for body: Node in get_tree().get_nodes_in_group("enemies"):
		var enemy: Node = body
		if str(enemy.get("kind")) == "long":
			_boss_ref = enemy
			break


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _label(text: String, size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	lbl.add_theme_constant_override("shadow_offset_x", 2)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	return lbl


func _build_ui() -> void:
	# --- Panel inferior izquierdo: stats ---
	var stats_panel: PanelContainer = PanelContainer.new()
	stats_panel.name = "StatsPanel"
	stats_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stats_panel.position = Vector2(16, -168)
	stats_panel.custom_minimum_size = Vector2(320, 152)
	stats_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.08, 0.14, 0.82), Color(0.30, 0.80, 0.75, 0.9)))
	add_child(stats_panel)
	var stats_box: VBoxContainer = VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 5)
	stats_panel.add_child(stats_box)

	var level_row: HBoxContainer = HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 10)
	stats_box.add_child(level_row)
	_level_label = _label("NIV 1", 24, Color(0.45, 0.95, 0.85))
	level_row.add_child(_level_label)
	_title_label = _label("Despertado", 17, Color(0.95, 0.90, 0.70))
	level_row.add_child(_title_label)
	_gold_label = _label("◆ 0", 15, Color(1.0, 0.85, 0.35))
	level_row.add_child(_gold_label)

	_hp_bar = _make_bar(stats_box, Color(0.85, 0.22, 0.22), Color(0.18, 0.06, 0.08))
	_hp_label = _label("PV 100/100", 14, Color(1.0, 0.85, 0.85))
	stats_box.add_child(_hp_label)
	_qi_bar = _make_bar(stats_box, Color(0.30, 0.80, 0.90), Color(0.06, 0.14, 0.20))
	_qi_label = _label("Qi 50/50", 14, Color(0.80, 0.92, 1.0))
	stats_box.add_child(_qi_label)
	_xp_bar = _make_bar(stats_box, Color(0.45, 0.90, 0.55), Color(0.08, 0.16, 0.08))
	_xp_bar.custom_minimum_size = Vector2(0, 12)
	_xp_label = _label("XP 0", 13, Color(0.80, 1.0, 0.85))
	stats_box.add_child(_xp_label)

	# --- Tracker de misión (arriba derecha) ---
	_tracker_panel = PanelContainer.new()
	_tracker_panel.name = "QuestTracker"
	_tracker_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tracker_panel.position = Vector2(-316, 16)
	_tracker_panel.custom_minimum_size = Vector2(300, 0)
	_tracker_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.08, 0.14, 0.80), Color(0.85, 0.68, 0.25, 0.9)))
	add_child(_tracker_panel)
	var tracker_box: VBoxContainer = VBoxContainer.new()
	tracker_box.add_theme_constant_override("separation", 3)
	_tracker_panel.add_child(tracker_box)
	_tracker_title = _label("MISIÓN", 13, Color(0.85, 0.68, 0.25))
	tracker_box.add_child(_tracker_title)
	_tracker_text = _label("", 15, Color(0.95, 0.95, 0.90))
	_tracker_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tracker_box.add_child(_tracker_text)

	# --- Barra de habilidades (abajo centro) ---
	var skills_row: HBoxContainer = HBoxContainer.new()
	skills_row.name = "SkillsRow"
	skills_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	skills_row.position = Vector2(-190, -78)
	skills_row.add_theme_constant_override("separation", 8)
	add_child(skills_row)
	for i: int in SKILL_ORDER.size():
		var skill_id: String = SKILL_ORDER[i]
		var slot: PanelContainer = PanelContainer.new()
		slot.name = "Skill_%s" % skill_id
		slot.custom_minimum_size = Vector2(56, 56)
		slot.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.10, 0.16, 0.85), Color(0.30, 0.80, 0.75, 0.7)))
		skills_row.add_child(slot)
		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_child(vbox)
		var icon: Label = _label("✦", 22, Color(0.45, 0.95, 0.85))
		icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(icon)
		var key_lbl: Label = _label("", 13, Color(1.0, 0.90, 0.55))
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(key_lbl)
		_skill_slots[skill_id] = {"panel": slot, "icon": icon, "key": key_lbl}

	# --- Barra del jefe (arriba centro) ---
	_boss_bar_panel = PanelContainer.new()
	_boss_bar_panel.name = "BossBar"
	_boss_bar_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_bar_panel.position = Vector2(-240, 14)
	_boss_bar_panel.custom_minimum_size = Vector2(480, 0)
	_boss_bar_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.10, 0.04, 0.06, 0.85), Color(0.90, 0.35, 0.25, 0.9)))
	_boss_bar_panel.visible = false
	add_child(_boss_bar_panel)
	var boss_box: VBoxContainer = VBoxContainer.new()
	boss_box.add_theme_constant_override("separation", 4)
	_boss_bar_panel.add_child(boss_box)
	_boss_name_label = _label("🐉 GUARDIÁN LONG", 17, Color(1.0, 0.65, 0.45))
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_box.add_child(_boss_name_label)
	_boss_hp_bar = _make_bar(boss_box, Color(0.90, 0.25, 0.18), Color(0.20, 0.05, 0.06))
	_boss_hp_bar.custom_minimum_size = Vector2(452, 16)

	# --- Banner central (nivel, misión) ---
	_banner_label = _label("", 34, Color(0.45, 0.98, 0.88))
	_banner_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner_label.position = Vector2(-400, 110)
	_banner_label.custom_minimum_size = Vector2(800, 50)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.modulate.a = 0.0
	add_child(_banner_label)

	# --- Toast inferior ---
	_toast_label = _label("", 16, Color(0.95, 0.95, 0.85))
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast_label.position = Vector2(-350, -150)
	_toast_label.custom_minimum_size = Vector2(700, 30)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.modulate.a = 0.0
	add_child(_toast_label)

	# --- Prompt de interacción ---
	_interact_label = _label("", 17, Color(1.0, 0.95, 0.75))
	_interact_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_interact_label.position = Vector2(-200, -118)
	_interact_label.custom_minimum_size = Vector2(400, 28)
	_interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_interact_label)

	# --- Caja de diálogo ---
	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.name = "DialogueBox"
	_dialogue_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialogue_panel.position = Vector2(-410, -250)
	_dialogue_panel.custom_minimum_size = Vector2(820, 0)
	_dialogue_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.06, 0.12, 0.92), Color(0.30, 0.80, 0.75, 0.9)))
	_dialogue_panel.visible = false
	add_child(_dialogue_panel)
	var dlg_box: VBoxContainer = VBoxContainer.new()
	dlg_box.add_theme_constant_override("separation", 6)
	_dialogue_panel.add_child(dlg_box)
	_dialogue_speaker = _label("", 18, Color(0.45, 0.95, 0.85))
	dlg_box.add_child(_dialogue_speaker)
	_dialogue_text = _label("", 17, Color(0.95, 0.95, 0.92))
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.custom_minimum_size = Vector2(790, 0)
	dlg_box.add_child(_dialogue_text)
	_dialogue_hint = _label("E ▸ continuar", 13, Color(0.75, 0.80, 0.85))
	dlg_box.add_child(_dialogue_hint)

	# --- Ventana del Sistema (Tab) ---
	_system_panel = PanelContainer.new()
	_system_panel.name = "SystemWindow"
	_system_panel.set_anchors_preset(Control.PRESET_CENTER)
	_system_panel.position = Vector2(-300, -240)
	_system_panel.custom_minimum_size = Vector2(600, 480)
	_system_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.07, 0.14, 0.96), Color(0.35, 0.90, 0.85, 1.0)))
	_system_panel.visible = false
	add_child(_system_panel)
	var sys_box: VBoxContainer = VBoxContainer.new()
	sys_box.add_theme_constant_override("separation", 8)
	_system_panel.add_child(sys_box)
	var sys_title: Label = _label("⬡ SISTEMA — ESTADO DEL JUGADOR", 20, Color(0.45, 0.98, 0.88))
	sys_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sys_box.add_child(sys_title)
	_system_content = _label("", 16, Color(0.88, 0.95, 0.95))
	_system_content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_system_content.custom_minimum_size = Vector2(570, 380)
	sys_box.add_child(_system_content)
	var sys_hint: Label = _label("Tab para cerrar · Q poción de vida · R poción de qi", 13, Color(0.65, 0.75, 0.80))
	sys_box.add_child(sys_hint)

	# --- Ayuda de controles (abajo derecha, discreta) ---
	_controls_panel = PanelContainer.new()
	_controls_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_controls_panel.position = Vector2(-252, -108)
	_controls_panel.custom_minimum_size = Vector2(236, 0)
	_controls_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.07, 0.12, 0.55), Color(0.40, 0.55, 0.55, 0.5)))
	add_child(_controls_panel)
	var ctrl: Label = _label("WASD moverse · Shift dash · Click atacar/disparar\nF blaster · RMB apuntar · R recargar · 1-5 habilidades\nX construcción · E hablar · Tab Sistema · Q poción\nEspacio saltar · Esc ratón", 12, Color(0.80, 0.88, 0.90))
	_controls_panel.add_child(ctrl)

	# --- Overlay de muerte ---
	_death_overlay = ColorRect.new()
	_death_overlay.color = Color(0.25, 0.02, 0.03, 0.0)
	_death_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_death_overlay)

	# --- Intro isekai ---
	_intro_panel = PanelContainer.new()
	_intro_panel.set_anchors_preset(Control.PRESET_CENTER)
	_intro_panel.position = Vector2(-360, -180)
	_intro_panel.custom_minimum_size = Vector2(720, 0)
	_intro_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.02, 0.05, 0.11, 0.94), Color(0.35, 0.90, 0.85, 1.0)))
	add_child(_intro_panel)
	var intro_box: VBoxContainer = VBoxContainer.new()
	intro_box.add_theme_constant_override("separation", 10)
	_intro_panel.add_child(intro_box)
	var intro_title: Label = _label("⬡ EL SISTEMA HA DESPERTADO", 24, Color(0.45, 0.98, 0.88))
	intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	intro_box.add_child(intro_title)
	var intro_body: Label = _label("Un destello de luz... Lin Xiao abre los ojos en el continente de Tianheng. Una ventana holográfica flota ante él:\n\n«JUGADOR DETECTADO — Lin Xiao, nivel 1. Misión principal: El Despertar. Habla con la Anciana Mei.»\n\nExplora la Aldea de Bambú, el Bosque Esmeralda, las Montañas de Hierro y el Lago Espiritual. Sube de nivel, aprende habilidades y enfréntate al Guardián Long.", 16, Color(0.90, 0.95, 0.95))
	intro_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro_body.custom_minimum_size = Vector2(690, 0)
	intro_box.add_child(intro_body)
	var intro_btn: Button = Button.new()
	intro_btn.text = "COMENZAR LA AVENTURA"
	intro_btn.custom_minimum_size = Vector2(0, 44)
	intro_btn.add_theme_font_size_override("font_size", 17)
	intro_btn.pressed.connect(func() -> void:
		_intro_panel.visible = false
		_intro_done = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_show_toast("Sigue el pilar de luz: habla con la Anciana Mei")
	)
	intro_box.add_child(intro_btn)

	_build_fortnite_ui()


func _build_fortnite_ui() -> void:
	# --- Crosshair central (4 líneas que se abren/cierran con la precisión) ---
	_crosshair = Control.new()
	_crosshair.name = "Crosshair"
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.position = Vector2(-40, -40)
	_crosshair.custom_minimum_size = Vector2(80, 80)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)
	for i: int in 4:
		var seg: ColorRect = ColorRect.new()
		seg.name = "Seg%d" % i
		seg.color = Color(0.45, 1.0, 0.90, 0.95)
		seg.custom_minimum_size = Vector2(12, 2) if i % 2 == 0 else Vector2(2, 12)
		_crosshair.add_child(seg)
	var dot: ColorRect = ColorRect.new()
	dot.color = Color(1.0, 0.85, 0.35, 0.95)
	dot.custom_minimum_size = Vector2(3, 3)
	dot.position = Vector2(38.5, 38.5)
	_crosshair.add_child(dot)
	_update_crosshair_layout()

	# --- Panel Fortnite inferior derecho: modo + ammo + materiales ---
	_fortnite_panel = PanelContainer.new()
	_fortnite_panel.name = "FortnitePanel"
	_fortnite_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_fortnite_panel.position = Vector2(-300, -150)
	_fortnite_panel.custom_minimum_size = Vector2(284, 0)
	_fortnite_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.08, 0.14, 0.82), Color(0.35, 0.90, 0.85, 0.85)))
	add_child(_fortnite_panel)
	var fbox: VBoxContainer = VBoxContainer.new()
	fbox.add_theme_constant_override("separation", 4)
	_fortnite_panel.add_child(fbox)
	_mode_label = _label("⚔  ESPADA JIAN  [F]", 16, Color(0.95, 0.90, 0.70))
	fbox.add_child(_mode_label)
	_ammo_label = _label("", 26, Color(0.45, 0.98, 0.88))
	_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fbox.add_child(_ammo_label)
	_materials_label = _label("🪵 0    🪨 0", 15, Color(0.90, 0.88, 0.80))
	fbox.add_child(_materials_label)
	# Selector de piezas (visible en modo build)
	_build_selector = HBoxContainer.new()
	_build_selector.add_theme_constant_override("separation", 6)
	_build_selector.visible = false
	fbox.add_child(_build_selector)
	var pieces: Array = [
		["pared", "1 · PARED"],
		["rampa", "2 · RAMPA"],
		["suelo", "3 · SUELO"],
	]
	for pdata: Array in pieces:
		var pid: String = String(pdata[0])
		var slot: PanelContainer = PanelContainer.new()
		slot.custom_minimum_size = Vector2(84, 34)
		slot.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.14, 0.20, 0.9), Color(0.40, 0.55, 0.60, 0.7)))
		var pl: Label = _label(String(pdata[1]), 13, Color(0.90, 0.90, 0.85))
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot.add_child(pl)
		_build_selector.add_child(slot)
		_build_slot_panels[pid] = slot
	_quality_label = _label("Calidad: ALTA [F9]", 11, Color(0.55, 0.75, 0.80))
	fbox.add_child(_quality_label)
	var build_hint: Label = _label("Click colocar · Click der. desmontar", 11, Color(0.65, 0.75, 0.80))
	fbox.add_child(build_hint)


func _update_crosshair_layout() -> void:
	if _crosshair == null:
		return
	var g: float = _crosshair_gap
	var segs: Array = _crosshair.get_children()
	# seg0 derecha, seg1 izquierda, seg2 arriba, seg3 abajo (con el dot al final)
	if segs.size() >= 4:
		(segs[0] as Control).position = Vector2(40.0 + g, 39.0)
		(segs[1] as Control).position = Vector2(28.0 - g, 39.0)
		(segs[2] as Control).position = Vector2(39.0, 28.0 - g)
		(segs[3] as Control).position = Vector2(39.0, 40.0 + g)


func _on_quality_changed(level_name: String) -> void:
	if _quality_label != null:
		_quality_label.text = "Calidad: %s [F9]" % level_name


## Refresca crosshair, ammo, modo y materiales. Llamado por el jugador
## y por las señales de GameSystem.materials_changed / ammo_changed.
func refresh_fortnite_ui() -> void:
	if _player == null or not is_instance_valid(_player):
		var players: Array[Node] = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			_player = players[0] as Node3D
	if _player == null:
		return
	var mode: String = "espada"
	if _player.has_method("get_weapon_mode"):
		mode = String(_player.call("get_weapon_mode"))
	var aiming: bool = false
	if _player.has_method("is_aiming"):
		aiming = bool(_player.call("is_aiming"))
	# Crosshair: visible con espada/blaster; se cierra en ADS
	if _crosshair != null:
		_crosshair.visible = mode != "build"
		_crosshair_gap = 3.0 if aiming else (8.0 if mode == "blaster" else 14.0)
		_update_crosshair_layout()
	# Modo + ammo
	if _mode_label != null:
		match mode:
			"blaster":
				_mode_label.text = "🔫  BLASTER DE QI  [F] cambiar"
				_mode_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.88))
			"build":
				_mode_label.text = "🏗  CONSTRUCCIÓN  [X] salir · 1/2/3 pieza"
				_mode_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
			_:
				_mode_label.text = "⚔  ESPADA JIAN  [F] blaster"
				_mode_label.add_theme_color_override("font_color", Color(0.95, 0.90, 0.70))
	if _ammo_label != null:
		if mode == "blaster" and _player.has_method("get_blaster"):
			var blaster: Node = _player.call("get_blaster") as Node
			if blaster != null:
				var cur: int = int(blaster.get("ammo"))
				var mag: int = int(blaster.get("MAG_SIZE")) if blaster.get("MAG_SIZE") != null else 24
				var rel: bool = bool(blaster.get("reloading"))
				if rel:
					_ammo_label.text = "RECARGANDO…"
					_ammo_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.30))
				else:
					_ammo_label.text = "%d / ∞" % cur
					_ammo_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.88) if cur > 4 else Color(1.0, 0.45, 0.35))
		elif mode == "build":
			_ammo_label.text = "—"
		else:
			_ammo_label.text = ""
	# Materiales
	if _materials_label != null:
		_materials_label.text = "🪵 %d    🪨 %d" % [GameSystem.get_material_count("madera"), GameSystem.get_material_count("piedra")]
	# Selector de piezas
	if _build_selector != null:
		_build_selector.visible = mode == "build"
		if mode == "build" and _player.has_method("get_builder"):
			var builder: Node = _player.call("get_builder") as Node
			if builder != null:
				var cur_piece: String = String(builder.get("current_piece"))
				for pid_v: Variant in _build_slot_panels.keys():
					var pid: String = String(pid_v)
					var slot: PanelContainer = _build_slot_panels[pid] as PanelContainer
					if pid == cur_piece:
						slot.add_theme_stylebox_override("panel", _panel_style(Color(0.14, 0.30, 0.22, 0.95), Color(0.45, 1.0, 0.75, 1.0)))
					else:
						slot.add_theme_stylebox_override("panel", _panel_style(Color(0.08, 0.14, 0.20, 0.9), Color(0.40, 0.55, 0.60, 0.7)))


func _make_bar(parent: Control, fill: Color, bg: Color) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 18)
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.value = 100.0
	var bg_style: StyleBoxFlat = StyleBoxFlat.new()
	bg_style.bg_color = bg
	bg_style.set_corner_radius_all(5)
	bg_style.border_color = Color(0, 0, 0, 0.5)
	bg_style.set_border_width_all(1)
	bar.add_theme_stylebox_override("background", bg_style)
	var fill_style: StyleBoxFlat = StyleBoxFlat.new()
	fill_style.bg_color = fill
	fill_style.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("fill", fill_style)
	parent.add_child(bar)
	return bar


func _connect_signals() -> void:
	GameSystem.stat_changed.connect(_refresh_stats)
	GameSystem.health_changed.connect(_refresh_stats)
	GameSystem.qi_changed.connect(_refresh_stats)
	GameSystem.gold_changed.connect(_refresh_stats)
	GameSystem.level_up.connect(_on_level_up)
	GameSystem.skill_unlocked.connect(_on_skill_unlocked)
	GameSystem.inventory_changed.connect(_refresh_system_window)
	GameSystem.materials_changed.connect(refresh_fortnite_ui)
	if has_node("/root/QualityManager"):
		var qm: Node = get_node("/root/QualityManager")
		if qm.has_signal("quality_changed"):
			qm.connect("quality_changed", Callable(self, "_on_quality_changed"))
	QuestManager.quest_progress.connect(func(_qid: String, _txt: String) -> void: _refresh_tracker())
	QuestManager.quest_completed.connect(_on_quest_completed)
	QuestManager.quest_started.connect(_on_quest_started)
	QuestManager.quest_objective_changed.connect(_refresh_tracker)
	QuestManager.quest_objective_changed.connect(_update_objective_marker)


func _refresh_all() -> void:
	# Conectar calidad (puede llegar después del primer _ready del manager)
	if has_node("/root/QualityManager"):
		var qm2: Node = get_node("/root/QualityManager")
		if qm2.has_signal("quality_changed") and not qm2.is_connected("quality_changed", Callable(self, "_on_quality_changed")):
			qm2.connect("quality_changed", Callable(self, "_on_quality_changed"))
		if qm2.has_method("get_level_name") and _quality_label != null:
			_quality_label.text = "Calidad: %s [F9]" % String(qm2.call("get_level_name"))
	_refresh_stats()
	_refresh_tracker()
	_refresh_skills()
	_update_objective_marker()


func _refresh_stats() -> void:
	_level_label.text = "NIV %d" % GameSystem.player_level
	_title_label.text = GameSystem.get_title()
	_gold_label.text = "◆ %d" % GameSystem.gold
	_hp_bar.max_value = GameSystem.max_hp
	_hp_bar.value = GameSystem.hp
	_hp_label.text = "PV %d/%d" % [int(ceil(GameSystem.hp)), int(GameSystem.max_hp)]
	_qi_bar.max_value = GameSystem.max_qi
	_qi_bar.value = GameSystem.qi
	_qi_label.text = "Qi %d/%d" % [int(ceil(GameSystem.qi)), int(GameSystem.max_qi)]
	var needed: int = GameSystem.xp_for_level(GameSystem.player_level)
	if needed > 0:
		_xp_bar.max_value = float(needed)
		_xp_bar.value = float(GameSystem.player_xp)
		_xp_label.text = "XP %d/%d" % [GameSystem.player_xp, needed]
	else:
		_xp_bar.max_value = 1.0
		_xp_bar.value = 1.0
		_xp_label.text = "XP MAX"
	_refresh_skills()


func _refresh_skills() -> void:
	for skill_id: String in SKILL_ORDER:
		if not _skill_slots.has(skill_id):
			continue
		var slot_data: Dictionary = _skill_slots[skill_id]
		var panel: PanelContainer = slot_data["panel"] as PanelContainer
		var icon: Label = slot_data["icon"] as Label
		var key_lbl: Label = slot_data["key"] as Label
		var skill: Dictionary = GameSystem.get_skill(skill_id)
		var unlocked: bool = GameSystem.unlocked_skills.has(skill_id)
		var cd: float = float(GameSystem.skill_cooldowns.get(skill_id, 0.0))
		var cost: float = float(skill.get("cost", 0.0))
		var can_pay: bool = GameSystem.qi >= cost
		key_lbl.text = String(skill.get("key_label", ""))
		if not unlocked:
			icon.text = "🔒"
			icon.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
			panel.modulate = Color(0.55, 0.55, 0.55)
		elif cd > 0.0:
			icon.text = "◷"
			icon.add_theme_color_override("font_color", Color(0.7, 0.7, 0.55))
			panel.modulate = Color(0.75, 0.75, 0.75)
		elif not can_pay:
			icon.text = "✦"
			icon.add_theme_color_override("font_color", Color(0.45, 0.65, 0.95))
			panel.modulate = Color(0.8, 0.85, 1.0)
		else:
			icon.text = "✦"
			icon.add_theme_color_override("font_color", Color(1, 1, 1))
			panel.modulate = Color(1, 1, 1)
		# Etiqueta de coste pequeña en el icono
		if unlocked and cost > 0.0:
			icon.text = "✦\n%d" % int(cost)


func _refresh_tracker() -> void:
	var quest: Dictionary = QuestManager.get_active_quest()
	if quest.is_empty():
		_tracker_title.text = "SIN MISIÓN ACTIVA"
		_tracker_text.text = "Explora Tianheng libremente."
		return
	_tracker_title.text = "★ " + String(quest.get("name", "Misión"))
	var qid: String = String(quest.get("id", ""))
	_tracker_text.text = QuestManager.get_track_text(qid)
	var dist: String = _objective_distance_text(quest)
	if dist != "":
		_tracker_text.text += "\n" + dist


func _objective_distance_text(quest: Dictionary) -> String:
	if _player == null or not is_instance_valid(_player):
		return ""
	var target: Vector3 = _get_quest_target_position(quest)
	if target == Vector3.INF:
		return ""
	var d: float = (_player.global_position - target).length()
	return "➤ %d m" % int(d)


func _on_level_up(new_level: int) -> void:
	_show_banner("¡NIVEL %d!" % new_level)
	_show_toast("Nueva clase: %s · PV/Qi restaurados" % GameSystem.get_title())
	if _player != null and _player.has_method("play_levelup_effect"):
		_player.call("play_levelup_effect")
	_refresh_stats()
	_refresh_system_window()


func _on_skill_unlocked(skill_id: String) -> void:
	var skill: Dictionary = GameSystem.get_skill(skill_id)
	if not skill.is_empty():
		_show_toast("Habilidad desbloqueada: %s (tecla %s)" % [String(skill.get("name", skill_id)), String(skill.get("key_label", ""))])
	_refresh_skills()
	_refresh_system_window()


func _on_quest_completed(quest_id: String) -> void:
	var quest: Dictionary = QuestManager.get_quest(quest_id)
	_show_banner("★ MISIÓN COMPLETADA")
	_show_toast("%s — +%d XP · +%d oro" % [String(quest.get("name", quest_id)), int(quest.get("xp", 0)), int(quest.get("gold", 0))])
	_refresh_tracker()
	_refresh_system_window()
	if quest_id == "mision_07_long":
		_show_banner("¡EL GUARDIÁN LONG HA SIDO DERROTADO!")
		_show_toast("Tianheng está en paz. ¡Gracias por jugar Mundo Zero!")


func _on_quest_started(quest_id: String) -> void:
	var quest: Dictionary = QuestManager.get_quest(quest_id)
	if not quest.is_empty():
		_show_toast("Nueva misión: %s" % String(quest.get("name", quest_id)))
	_refresh_tracker()
	_update_objective_marker()


func _show_banner(text: String) -> void:
	_banner_label.text = text
	var tween: Tween = create_tween()
	tween.tween_property(_banner_label, "modulate:a", 1.0, 0.25)
	tween.tween_interval(1.6)
	tween.tween_property(_banner_label, "modulate:a", 0.0, 0.6)


func _show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_timer = 3.2
	var tween: Tween = create_tween()
	tween.tween_property(_toast_label, "modulate:a", 1.0, 0.2)


func _refresh_system_window() -> void:
	if _system_content == null:
		return
	var lines: Array[String] = []
	lines.append("Jugador: Lin Xiao  ·  %s" % GameSystem.get_title())
	lines.append("Nivel: %d   XP: %d/%d" % [GameSystem.player_level, GameSystem.player_xp, GameSystem.xp_for_level(GameSystem.player_level)])
	lines.append("PV: %d/%d   Qi: %d/%d   Oro: ◆ %d" % [int(ceil(GameSystem.hp)), int(GameSystem.max_hp), int(ceil(GameSystem.qi)), int(GameSystem.max_qi), GameSystem.gold])
	lines.append("")
	lines.append("— Estadísticas —")
	lines.append("Ataque: %d   Defensa: %d   Agilidad: %d   Vitalidad: %d" % [int(GameSystem.get_attack_power()), int(GameSystem.get_defense()), int(GameSystem.get_agility()), int(GameSystem.get_vitality())])
	lines.append("")
	lines.append("— Habilidades —")
	for skill: Dictionary in GameSystem.SKILLS:
		var sid: String = String(skill["id"])
		var unlocked: bool = GameSystem.unlocked_skills.has(sid)
		var mark: String = "✦" if unlocked else "🔒 Nv%d" % int(skill["unlock_level"])
		lines.append("%s [%s] %s — %s (Qi %d, CD %.0fs)" % [mark, String(skill.get("key_label", "")), String(skill.get("name", sid)), String(skill.get("desc", "")), int(float(skill.get("cost", 0.0))), float(skill.get("cooldown", 0.0))])
	lines.append("")
	lines.append("— Inventario —")
	if GameSystem.inventory.is_empty():
		lines.append("(vacío)")
	else:
		for item_id: String in GameSystem.inventory.keys():
			var iname: String = String(QuestManager.ITEM_NAMES.get(item_id, item_id))
			lines.append("• %s x%d" % [iname, int(GameSystem.inventory[item_id])])
	lines.append("")
	lines.append("— Misión activa —")
	var aq: Dictionary = QuestManager.get_active_quest()
	if aq.is_empty():
		lines.append("Ninguna. La historia principal ha terminado.")
	else:
		lines.append("%s — %s" % [String(aq.get("name", "")), QuestManager.get_track_text(String(aq.get("id", "")))])
	_system_content.text = "\n".join(lines)


func _toggle_system() -> void:
	_system_open = not _system_open
	_system_panel.visible = _system_open
	if _system_open:
		_refresh_system_window()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("system_ui"):
		_toggle_system()
		get_viewport().set_input_as_handled()
		return
	if _dialogue_active and event.is_action_pressed("interact"):
		_advance_dialogue()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact") and _nearby_npc != null:
		if _nearby_npc.has_method("interact"):
			_nearby_npc.call("interact")
		get_viewport().set_input_as_handled()


func _advance_dialogue() -> void:
	_dialogue_index += 1
	if _dialogue_index >= _dialogue_lines.size():
		_dialogue_active = false
		_dialogue_panel.visible = false
		var qm: Node = get_tree().root.get_node_or_null("QuestManager")
		if qm != null:
			qm.call("report_progress", "talk", _dialogue_npc_id, 0)
		return
	_dialogue_text.text = String(_dialogue_lines[_dialogue_index])


func show_dialogue(npc_id: String, npc_name: String, lines: Array) -> void:
	_dialogue_active = true
	_dialogue_npc_id = npc_id
	_dialogue_lines = lines.duplicate()
	_dialogue_index = 0
	_dialogue_speaker.text = npc_name
	_dialogue_text.text = String(lines[0]) if lines.size() > 0 else ""
	_dialogue_panel.visible = true


func _process(delta: float) -> void:
	_marker_time += delta
	# Toast fade
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			var tw: Tween = create_tween()
			tw.tween_property(_toast_label, "modulate:a", 0.0, 0.5)
	# Refrescar habilidades (cooldowns) + Fortnite (crosshair/ammo/modo)
	_refresh_skills()
	refresh_fortnite_ui()
	# Interacción cercana
	_update_interaction()
	# Marcador de objetivo
	_update_marker_position(delta)
	# Barra del jefe
	_update_boss_bar()
	# Overlay de muerte según PV
	var dead_frac: float = 1.0 - clampf(GameSystem.hp / maxf(1.0, GameSystem.max_hp), 0.0, 1.0)
	_death_overlay.color.a = dead_frac * 0.45


func _update_interaction() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var best: Node = null
	var best_dist: float = 3.2
	for node: Node in get_tree().get_nodes_in_group("npcs"):
		var npc: Node3D = node as Node3D
		if npc == null:
			continue
		var d: float = npc.global_position.distance_to(_player.global_position)
		if d < best_dist:
			best_dist = d
			best = node
	_nearby_npc = best
	if best != null and not _dialogue_active:
		var npc_name: String = String(best.get("npc_name")) if best.get("npc_name") != null else "NPC"
		_interact_label.text = "[E] Hablar con %s" % npc_name
	else:
		_interact_label.text = ""


func _update_marker_position(delta: float) -> void:
	if _objective_marker == null or not is_instance_valid(_objective_marker):
		return
	var quest: Dictionary = QuestManager.get_active_quest()
	if quest.is_empty():
		_objective_marker.visible = false
		return
	var target: Vector3 = _get_quest_target_position(quest)
	if target == Vector3.INF:
		_objective_marker.visible = false
		return
	_objective_marker.visible = true
	_objective_marker.global_position = target + Vector3(0, 2.6 + sin(_marker_time * 2.0) * 0.25, 0)
	_objective_marker.rotation.y += delta * 1.8


func _get_quest_target_position(quest: Dictionary) -> Vector3:
	var qid: String = String(quest.get("id", ""))
	var qtype: String = String(quest.get("type", ""))
	match qtype:
		"talk":
			var npc_id: String = String(quest.get("target_npc", ""))
			for node: Node in get_tree().get_nodes_in_group("npcs"):
				if String(node.get("npc_id")) == npc_id:
					return (node as Node3D).global_position
			return Vector3.INF
		"collect":
			var best: Vector3 = Vector3.INF
			var best_d: float = INF
			var target_id: String = String(quest.get("target_id", ""))
			for node: Node in get_tree().get_nodes_in_group("pickups"):
				if String(node.get("item_id")) == target_id:
					var p: Vector3 = (node as Node3D).global_position
					if _player != null and is_instance_valid(_player):
						var d: float = p.distance_to(_player.global_position)
						if d < best_d:
							best_d = d
							best = p
					else:
						best = p
			if best != Vector3.INF:
				return best
			# Fallback por zona si ya recolectó todo: vuelve al NPC de la cadena
			return _fallback_zone_position(quest)
		"kill", "boss":
			var best2: Vector3 = Vector3.INF
			var best_d2: float = INF
			var kind_id: String = String(quest.get("target_id", ""))
			for node: Node in get_tree().get_nodes_in_group("enemies"):
				if String(node.get("kind")) == kind_id:
					var ep: Vector3 = (node as Node3D).global_position
					if _player != null and is_instance_valid(_player):
						var d2: float = ep.distance_to(_player.global_position)
						if d2 < best_d2:
							best_d2 = d2
							best2 = ep
					else:
						best2 = ep
			if best2 != Vector3.INF:
				return best2
			return _fallback_zone_position(quest)
		"reach":
			return Vector3(70, 2.0, -75)
	return Vector3.INF


func _fallback_zone_position(quest: Dictionary) -> Vector3:
	match String(quest.get("id", "")):
		"mision_02_hierbas":
			return Vector3(35, 2.0, 45)
		"mision_03_lobos":
			return Vector3(35, 2.0, 45)
		"mision_05_mina":
			return Vector3(-70, 2.0, -55)
		"mision_06_golems":
			return Vector3(25, 2.0, -45)
		"mision_07_long":
			return Vector3(70, 2.0, -75)
		"sec_01_miel":
			return Vector3(-45, 2.0, 75)
		"sec_02_espiritus":
			return Vector3(70, 2.0, -75)
		"sec_04_tesoros":
			return Vector3(25, 2.0, -45)
	return Vector3.INF


func _update_objective_marker() -> void:
	_update_marker_position(0.0)


func _update_boss_bar() -> void:
	if _boss_ref == null or not is_instance_valid(_boss_ref):
		_update_boss_ref()
		if _boss_ref == null:
			_boss_bar_panel.visible = false
			return
	var boss_dead: bool = bool(_boss_ref.call("is_dead")) if _boss_ref.has_method("is_dead") else false
	var frac: float = float(_boss_ref.call("get_hp_fraction")) if _boss_ref.has_method("get_hp_fraction") else 0.0
	var show: bool = not boss_dead
	if _player != null and is_instance_valid(_player) and is_instance_valid(_boss_ref):
		var d: float = (_player.global_position - (_boss_ref as Node3D).global_position).length()
		show = show and d < 45.0
	_boss_bar_panel.visible = show
	if show:
		_boss_hp_bar.value = frac * 100.0
		_boss_hp_bar.max_value = 100.0


## Llamado por main.gd tras instanciar el mundo (para conectar diálogos de NPC).
func bind_npc_dialogues() -> void:
	for node: Node in get_tree().get_nodes_in_group("npcs"):
		if node.has_signal("dialogue_requested"):
			if not node.is_connected("dialogue_requested", Callable(self, "show_dialogue")):
				node.connect("dialogue_requested", Callable(self, "show_dialogue"))
