extends Node3D

## Mundo Zero — escena principal.
## Instancia el mundo (Tianheng), al jugador y la HUD.
## Captura el ratón y conecta diálogos.

var hud: CanvasLayer


func _ready() -> void:
	# Mundo procedural
	var world_builder: WorldBuilder = WorldBuilder.new()
	world_builder.name = "World"
	add_child(world_builder)

	# Jugador en la Aldea de Bambú
	var player_scene: PackedScene = preload("res://scenes/player/player.tscn")
	var player: Player = player_scene.instantiate() as Player
	player.name = "LinXiao"
	var spawn: Vector3 = world_builder.ground_pos(-55, 52)
	player.position = spawn + Vector3(0, 0.6, 0)
	player.rotation.y = deg_to_rad(180)
	add_child(player)
	# SpawnPoint de respawn cerca del jugador
	if player.respawn_point != null:
		player.respawn_point.global_position = spawn + Vector3(0, 0.4, 3)

	# HUD
	var hud_scene: PackedScene = preload("res://ui/hud.tscn")
	hud = hud_scene.instantiate() as CanvasLayer
	add_child(hud)
	if hud.has_method("bind_npc_dialogues"):
		hud.call("bind_npc_dialogues")

	# Interacción con NPCs: escucha señales vía HUD (bind ya conectó)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Iniciar secundarias conocidas al empezar (excepto la del lago, que se activa sola)
	var qm: Node = get_tree().root.get_node_or_null("QuestManager")
	if qm != null:
		qm.call("start_quest", "sec_01_miel")
		qm.call("start_quest", "sec_03_explorar_lago")
		qm.call("start_quest", "sec_02_espiritus")
		qm.call("start_quest", "sec_04_tesoros")
