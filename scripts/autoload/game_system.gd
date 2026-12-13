extends Node

## Sistema isekai: nivel, XP, vida, Qi, stats y habilidades del protagonista.

signal stat_changed
signal health_changed
signal qi_changed
signal level_up(new_level: int)
signal skill_unlocked(skill_id: String)
signal inventory_changed
signal gold_changed
signal materials_changed

const MAX_LEVEL: int = 10
const BASE_MAX_HP: float = 100.0
const BASE_MAX_QI: float = 50.0
const BASE_GOLD: int = 0

## Las 6 habilidades del sistema. Los IDs coinciden con los iconos en la HUD.
const SKILLS: Array = [
	{
		"id": "dash_viento",
		"name": "Dash de Viento",
		"desc": "Impulso rápido hacia adelante.",
		"cost": 0.0,
		"cooldown": 1.5,
		"unlock_level": 1,
		"key_label": "Shift",
	},
	{
		"id": "corte_qi",
		"name": "Corte de Qi",
		"desc": "Proyectil de energía que corta a los enemigos.",
		"cost": 12.0,
		"cooldown": 4.0,
		"unlock_level": 2,
		"key_label": "1",
	},
	{
		"id": "pasos_bruma",
		"name": "Pasos de Bruma",
		"desc": "Dashea y se vuelve intangible un instante.",
		"cost": 18.0,
		"cooldown": 7.0,
		"unlock_level": 4,
		"key_label": "2",
	},
	{
		"id": "palma_jade",
		"name": "Palma de Jade",
		"desc": "Onda expansiva que empuja y daña en área.",
		"cost": 25.0,
		"cooldown": 9.0,
		"unlock_level": 6,
		"key_label": "3",
	},
	{
		"id": "respiracion_dragon",
		"name": "Respiración de Dragón",
		"desc": "Aliento devastador de fuego espiritual.",
		"cost": 40.0,
		"cooldown": 16.0,
		"unlock_level": 8,
		"key_label": "4",
	},
	{
		"id": "espada_cielo",
		"name": "Espada del Cielo",
		"desc": "Golpe descendente de la espada jian imbuida en qi.",
		"cost": 22.0,
		"cooldown": 6.0,
		"unlock_level": 3,
		"key_label": "5",
	},
]

## Títulos por nivel: la clase evoluciona a medida que sube de nivel.
const TITLES: Array[String] = [
	"Despertado",
	"Cultivador Novato",
	"Espadachín de Qi",
	"Discípulo de la Bruma",
	"Guardián del Lago",
	"Maestro de la Palma de Jade",
	"Portador de la Espada del Cielo",
	"Sombra del Dragón",
	"Semidiós de Tianheng",
	"Leyenda Viviente",
]

var player_level: int = 1
var player_xp: int = 0
var hp: float = BASE_MAX_HP
var max_hp: float = BASE_MAX_HP
var qi: float = BASE_MAX_QI
var max_qi: float = BASE_MAX_QI
var gold: int = BASE_GOLD
var unlocked_skills: Array[String] = ["dash_viento"]
var skill_cooldowns: Dictionary = {}
var inventory: Dictionary = {}
## Materiales de construcción estilo Fortnite (se cosechan pegando a árboles/rocas).
var materials: Dictionary = {"madera": 0, "piedra": 0}

var _qi_regen: float = 4.0
var _hp_regen: float = 1.2


func _ready() -> void:
	for skill: Dictionary in SKILLS:
		skill_cooldowns[String(skill["id"])] = 0.0
	apply_level_stats(false)


func _process(delta: float) -> void:
	var qi_before: float = qi
	qi = clampf(qi + _qi_regen * delta, 0.0, max_qi)
	hp = clampf(hp + _hp_regen * delta, 0.0, max_hp)
	if not is_equal_approx(qi, qi_before):
		qi_changed.emit()
	for skill_id: String in skill_cooldowns.keys():
		var cd: float = float(skill_cooldowns[skill_id])
		if cd > 0.0:
			skill_cooldowns[skill_id] = maxf(0.0, cd - delta)


## XP necesaria para pasar del nivel dado al siguiente.
func xp_for_level(level: int) -> int:
	if level >= MAX_LEVEL:
		return 0
	return int(60.0 * pow(float(level), 1.45) + 40.0 * float(level))


func gain_xp(amount: int) -> void:
	if amount <= 0:
		return
	player_xp += amount
	var needed: int = xp_for_level(player_level)
	while needed > 0 and player_xp >= needed and player_level < MAX_LEVEL:
		player_xp -= needed
		player_level += 1
		apply_level_stats(true)
		_unlock_skills_for_level()
		needed = xp_for_level(player_level)
		level_up.emit(player_level)
	stat_changed.emit()


func apply_level_stats(full_heal: bool) -> void:
	var lv: float = float(player_level)
	max_hp = BASE_MAX_HP + (lv - 1.0) * 22.0
	max_qi = BASE_MAX_QI + (lv - 1.0) * 8.0
	if full_heal:
		hp = max_hp
		qi = max_qi
		health_changed.emit()
		qi_changed.emit()


func _unlock_skills_for_level() -> void:
	for skill: Dictionary in SKILLS:
		var skill_id: String = String(skill["id"])
		if int(skill["unlock_level"]) <= player_level and not unlocked_skills.has(skill_id):
			unlocked_skills.append(skill_id)
			skill_unlocked.emit(skill_id)


func get_title() -> String:
	var idx: int = clampi(player_level - 1, 0, TITLES.size() - 1)
	return TITLES[idx]


func get_attack_power() -> float:
	return 14.0 + float(player_level - 1) * 5.0


func get_defense() -> float:
	return 3.0 + float(player_level - 1) * 0.8


func get_agility() -> float:
	return 10.0 + float(player_level - 1) * 1.0


func get_vitality() -> float:
	return 10.0 + float(player_level - 1) * 1.5


func take_damage(amount: float) -> void:
	var reduced: float = maxf(1.0, amount - get_defense() * 0.35)
	hp = clampf(hp - reduced, 0.0, max_hp)
	health_changed.emit()


func heal(amount: float) -> void:
	hp = clampf(hp + amount, 0.0, max_hp)
	health_changed.emit()


func restore_qi(amount: float) -> void:
	qi = clampf(qi + amount, 0.0, max_qi)
	qi_changed.emit()


func is_alive() -> bool:
	return hp > 0.0


func spend_qi(amount: float) -> bool:
	if qi < amount:
		return false
	qi -= amount
	qi_changed.emit()
	return true


func try_use_skill(skill_id: String) -> bool:
	if not unlocked_skills.has(skill_id):
		return false
	if float(skill_cooldowns.get(skill_id, 0.0)) > 0.0:
		return false
	var skill: Dictionary = get_skill(skill_id)
	if skill.is_empty():
		return false
	if not spend_qi(float(skill.get("cost", 0.0))):
		return false
	skill_cooldowns[skill_id] = float(skill.get("cooldown", 0.0))
	return true


func get_skill(skill_id: String) -> Dictionary:
	for skill: Dictionary in SKILLS:
		if String(skill["id"]) == skill_id:
			return skill
	return {}


func skill_ready(skill_id: String) -> bool:
	return unlocked_skills.has(skill_id) and float(skill_cooldowns.get(skill_id, 0.0)) <= 0.0


func add_gold(amount: int) -> void:
	gold += amount
	gold_changed.emit()


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	gold_changed.emit()
	return true


func add_item(item_id: String, amount: int = 1) -> void:
	inventory[item_id] = int(inventory.get(item_id, 0)) + amount
	inventory_changed.emit()


func remove_item(item_id: String, amount: int = 1) -> bool:
	var count: int = int(inventory.get(item_id, 0))
	if count < amount:
		return false
	count -= amount
	if count <= 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = count
	inventory_changed.emit()
	return true


func has_item(item_id: String, amount: int = 1) -> bool:
	return int(inventory.get(item_id, 0)) >= amount


func get_item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


## Ítem directo para pruebas y debug (tests de XP/misiones).
func grant_item(item_id: String, amount: int = 1) -> void:
	add_item(item_id, amount)


func add_material(material_id: String, amount: int) -> void:
	materials[material_id] = int(materials.get(material_id, 0)) + amount
	materials_changed.emit()


func spend_material(material_id: String, amount: int) -> bool:
	var count: int = int(materials.get(material_id, 0))
	if count < amount:
		return false
	materials[material_id] = count - amount
	materials_changed.emit()
	return true


func get_material_count(material_id: String) -> int:
	return int(materials.get(material_id, 0))
