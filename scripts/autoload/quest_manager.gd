extends Node

## Gestor de misiones del Sistema: estados, progreso y recompensas.

signal quest_started(quest_id: String)
signal quest_progress(quest_id: String, objective_text: String)
signal quest_completed(quest_id: String)
signal quest_objective_changed

enum State { NOT_STARTED, ACTIVE, COMPLETED }

const KILL = "kill"
const COLLECT = "collect"
const TALK = "talk"
const REACH = "reach"
const BOSS = "boss"

const QUESTS: Array = [
	{
		"id": "mision_01_despertar",
		"name": "El Despertar",
		"desc": "La ventana del Sistema apareció ante tus ojos. Habla con la anciana Mei del pueblo.",
		"type": TALK,
		"target_npc": "meiling",
		"required": 1,
		"track_text": "Habla con la Anciana Mei",
		"xp": 40,
		"gold": 0,
		"items": {},
	},
	{
		"id": "mision_02_hierbas",
		"name": "Hierbas para la Aldea",
		"desc": "Meiling necesita hierbas espirituales del Bosque Esmeralda.",
		"type": COLLECT,
		"target_id": "hierba_jiu",
		"required": 5,
		"track_text": "Recolecta hierbas Jiuling (0/5)",
		"xp": 90,
		"gold": 30,
		"items": {"pocion_vida": 1},
	},
	{
		"id": "mision_03_lobos",
		"name": "Fauces en la Sombra",
		"desc": "Los lobos acechadores rondan el Bosque Esmeralda. Acaba con ellos.",
		"type": KILL,
		"target_id": "lobo",
		"required": 4,
		"track_text": "Derrota lobos acechadores (0/4)",
		"xp": 140,
		"gold": 50,
		"items": {},
	},
	{
		"id": "mision_04_elfos",
		"name": "Alianza del Bosque",
		"desc": "Presentate ante la guardiana élfica Sárael en el claro esmeralda.",
		"type": TALK,
		"target_npc": "sarael",
		"required": 1,
		"track_text": "Habla con Sárael, guardiana élfica",
		"xp": 120,
		"gold": 60,
		"items": {"pocion_qi": 1},
	},
	{
		"id": "mision_05_mina",
		"name": "Corazón de la Montaña",
		"desc": "Extrae cristal espiritual bruto en la mina de las Montañas de Hierro y vuelve con Durin.",
		"type": COLLECT,
		"target_id": "cristal_mina",
		"required": 3,
		"track_text": "Extrae cristales de la mina (0/3)",
		"xp": 200,
		"gold": 120,
		"items": {"pocion_vida": 2},
	},
	{
		"id": "mision_06_golems",
		"name": "El Guardián Dormido",
		"desc": "Los gólems de piedra protegen la entrada a las Ruinas Espirituales.",
		"type": KILL,
		"target_id": "golem",
		"required": 3,
		"track_text": "Derrota gólems de piedra (0/3)",
		"xp": 260,
		"gold": 150,
		"items": {"pocion_qi": 2},
	},
	{
		"id": "mision_07_long",
		"name": "El Último Dragón",
		"desc": "El Guardián Long ha despertado en el Lago Espiritual. Enfréntalo y restablece el equilibrio de Tianheng.",
		"type": BOSS,
		"target_id": "long",
		"required": 1,
		"track_text": "Derrota al Guardián Long",
		"xp": 600,
		"gold": 500,
		"items": {"pocion_vida": 3},
	},
	# --- Secundarias ---
	{
		"id": "sec_01_miel",
		"name": "Miel de Bambú",
		"desc": "Recolecta miel de bambú dorada en la arboleda del sur para el tendero Bao.",
		"type": COLLECT,
		"target_id": "miel_bambu",
		"required": 3,
		"track_text": "Recolecta miel de bambú (0/3)",
		"xp": 80,
		"gold": 45,
		"items": {},
	},
	{
		"id": "sec_02_espiritus",
		"name": "Luces Errantes",
		"desc": "Los espíritus del lago deben volver a su descanso.",
		"type": KILL,
		"target_id": "espiritu",
		"required": 3,
		"track_text": "Purifica espíritus errantes (0/3)",
		"xp": 180,
		"gold": 90,
		"items": {},
	},
	{
		"id": "sec_03_explorar_lago",
		"name": "Orilla del Lago",
		"desc": "Visita el Lago Espiritual al noreste del continente.",
		"type": REACH,
		"target_id": "lago_zona",
		"required": 1,
		"track_text": "Llega al Lago Espiritual",
		"xp": 60,
		"gold": 20,
		"items": {},
	},
	{
		"id": "sec_04_tesoros",
		"name": "Cristales Perdidos",
		"desc": "La clan kitsune perdió cristales espirituales en las ruinas. Recupéralos.",
		"type": COLLECT,
		"target_id": "cristal_ruinas",
		"required": 2,
		"track_text": "Recupera cristales de las ruinas (0/2)",
		"xp": 150,
		"gold": 80,
		"items": {},
	},
]

## Orden de la cadena principal.
const MAIN_CHAIN: Array[String] = [
	"mision_01_despertar",
	"mision_02_hierbas",
	"mision_03_lobos",
	"mision_04_elfos",
	"mision_05_mina",
	"mision_06_golems",
	"mision_07_long",
]

const ITEM_NAMES: Dictionary = {
	"pocion_vida": "Poción de Vida",
	"pocion_qi": "Poción de Qi",
	"hierba_jiu": "Hierba Jiuling",
	"miel_bambu": "Miel de Bambú",
	"cristal_mina": "Cristal de Mina",
	"cristal_ruinas": "Cristal Espiritual",
}

var states: Dictionary = {}
var progress: Dictionary = {}
var active_quest_id: String = ""


func _get_game_system() -> Node:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	return tree.root.get_node_or_null("GameSystem")


func _ready() -> void:
	for quest: Dictionary in QUESTS:
		states[String(quest["id"])] = State.NOT_STARTED
		progress[String(quest["id"])] = 0
	active_quest_id = MAIN_CHAIN[0]
	states[active_quest_id] = State.ACTIVE


func get_quest(quest_id: String) -> Dictionary:
	for quest: Dictionary in QUESTS:
		if String(quest["id"]) == quest_id:
			return quest
	return {}


func get_state(quest_id: String) -> int:
	return int(states.get(quest_id, State.NOT_STARTED))


func get_progress(quest_id: String) -> int:
	return int(progress.get(quest_id, 0))


func start_quest(quest_id: String) -> void:
	if get_state(quest_id) != State.NOT_STARTED:
		return
	states[quest_id] = State.ACTIVE
	if active_quest_id.is_empty():
		active_quest_id = quest_id
	quest_started.emit(quest_id)
	quest_objective_changed.emit()


func set_active_quest(quest_id: String) -> void:
	if get_state(quest_id) == State.ACTIVE:
		active_quest_id = quest_id
		quest_objective_changed.emit()


func get_active_quest() -> Dictionary:
	if active_quest_id.is_empty():
		return {}
	return get_quest(active_quest_id)


func get_track_text(quest_id: String) -> String:
	var quest: Dictionary = get_quest(quest_id)
	if quest.is_empty():
		return ""
	var txt: String = String(quest.get("track_text", quest.get("name", "")))
	var required: int = int(quest.get("required", 1))
	var done: int = get_progress(quest_id)
	if required > 1:
		txt = txt.replace("(%d/%d)" % [0, 0], "(%d/%d)" % [done, required])
		if not txt.contains("("):
			txt += " (%d/%d)" % [done, required]
		else:
			var open: int = txt.find("(")
			var close: int = txt.find(")")
			if open >= 0 and close > open:
				txt = txt.substr(0, open + 1) + "%d/%d" % [done, required] + txt.substr(close)
	return txt


## Avanza el progreso de misiones activas cuyo objetivo coincida.
## Devuelve true si alguna misión avanzó (para que la HUD refresque).
func report_progress(kind: String, target_id: String, amount: int = 1) -> bool:
	var advanced: bool = false
	for quest: Dictionary in QUESTS:
		var quest_id: String = String(quest["id"])
		if get_state(quest_id) != State.ACTIVE:
			continue
		if String(quest.get("type", "")) != kind:
			continue
		var target: String = String(quest.get("target_id", quest.get("target_npc", "")))
		if target != target_id and target_id != "":
			continue
		progress[quest_id] = mini(int(quest.get("required", 1)), get_progress(quest_id) + amount)
		advanced = true
		quest_progress.emit(quest_id, get_track_text(quest_id))
		if get_progress(quest_id) >= int(quest.get("required", 1)):
			complete_quest(quest_id)
		quest_objective_changed.emit()
	return advanced


func complete_quest(quest_id: String) -> void:
	if get_state(quest_id) == State.COMPLETED:
		return
	states[quest_id] = State.COMPLETED
	var quest: Dictionary = get_quest(quest_id)
	var gs: Node = _get_game_system()
	if gs != null:
		gs.call("gain_xp", int(quest.get("xp", 0)))
		gs.call("add_gold", int(quest.get("gold", 0)))
		var items: Dictionary = quest.get("items", {})
		for item_id: String in items.keys():
			gs.call("add_item", item_id, int(items[item_id]))
	quest_completed.emit(quest_id)
	if quest_id == active_quest_id:
		active_quest_id = _next_main_quest(quest_id)
	quest_objective_changed.emit()


func _next_main_quest(finished_id: String) -> String:
	var idx: int = MAIN_CHAIN.find(finished_id)
	if idx < 0:
		return ""
	for next_idx: int in range(idx + 1, MAIN_CHAIN.size()):
		var nid: String = MAIN_CHAIN[next_idx]
		if get_state(nid) == State.NOT_STARTED:
			states[nid] = State.ACTIVE
			quest_started.emit(nid)
			return nid
	return ""


func is_main_finished() -> bool:
	for quest_id: String in MAIN_CHAIN:
		if get_state(quest_id) != State.COMPLETED:
			return false
	return true
