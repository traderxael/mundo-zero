extends Node

## Tests de los autoloads GameSystem y QuestManager (convención test_*).
## Se instancian copias aisladas para no contaminar el estado global.
## NOTA: este runner no invoca before_all; se inicializa en _ready.

var gs: Node
var qm: Node


func _ready() -> void:
	var gs_script: GDScript = preload("res://scripts/autoload/game_system.gd") as GDScript
	var qm_script: GDScript = preload("res://scripts/autoload/quest_manager.gd") as GDScript
	gs = gs_script.new()
	qm = qm_script.new()
	add_child(gs)
	add_child(qm)


func _exit_tree() -> void:
	if is_instance_valid(gs):
		gs.queue_free()
	if is_instance_valid(qm):
		qm.queue_free()


# --- Helpers de aserción (el runner no inyecta GUT) ---
func assert_true(cond: bool, msg: String = "") -> void:
	if not cond:
		fail("assert_true falló. " + msg)


func assert_false(cond: bool, msg: String = "") -> void:
	if cond:
		fail("assert_false falló. " + msg)


func assert_eq(a: Variant, b: Variant, msg: String = "") -> void:
	if a != b:
		fail("assert_eq: %s != %s. %s" % [str(a), str(b), msg])


func fail(msg: String) -> void:
	push_error("TEST FAIL: " + msg)


func test_initial_level() -> void:
	assert_eq(int(gs.get("player_level")), 1)


func test_xp_curve_positive() -> void:
	assert_true(int(gs.call("xp_for_level", 1)) > 0)
	assert_eq(int(gs.call("xp_for_level", 10)), 0)


func test_xp_curve_grows() -> void:
	var prev: int = 0
	for lv: int in range(1, 10):
		var cur: int = int(gs.call("xp_for_level", lv))
		assert_true(cur > prev, "xp_for_level(%d) debe crecer" % lv)
		prev = cur


func test_level_up_unlocks_skill() -> void:
	var need: int = int(gs.call("xp_for_level", int(gs.get("player_level"))))
	gs.call("gain_xp", need)
	assert_eq(int(gs.get("player_level")), 2)
	var unlocked: Array = gs.get("unlocked_skills") as Array
	assert_true(unlocked.has("corte_qi"))


func test_title_level2() -> void:
	assert_eq(String(gs.call("get_title")), "Cultivador Novato")


func test_skill_cost_and_cooldown() -> void:
	gs.set("qi", float(gs.get("max_qi")))
	assert_true(bool(gs.call("try_use_skill", "corte_qi")))
	assert_false(bool(gs.call("try_use_skill", "corte_qi")))


func test_damage_and_heal() -> void:
	var hp0: float = float(gs.get("hp"))
	gs.call("take_damage", 20.0)
	assert_true(float(gs.get("hp")) < hp0)
	gs.call("heal", 9999.0)
	assert_eq(float(gs.get("hp")), float(gs.get("max_hp")))


func test_gold_and_items() -> void:
	gs.call("add_gold", 100)
	gs.call("add_item", "pocion_vida", 2)
	assert_true(bool(gs.call("has_item", "pocion_vida", 2)))
	assert_true(bool(gs.call("remove_item", "pocion_vida", 1)))
	assert_false(bool(gs.call("remove_item", "pocion_vida", 99)))
	assert_true(bool(gs.call("spend_gold", 30)))


func test_materials() -> void:
	gs.call("add_material", "madera", 30)
	gs.call("add_material", "piedra", 15)
	assert_eq(int(gs.call("get_material_count", "madera")), 30)
	assert_eq(int(gs.call("get_material_count", "piedra")), 15)
	assert_true(bool(gs.call("spend_material", "madera", 10)))
	assert_eq(int(gs.call("get_material_count", "madera")), 20)
	assert_false(bool(gs.call("spend_material", "piedra", 999)))


func test_quest_progress() -> void:
	assert_eq(int(qm.call("get_progress", "mision_02_hierbas")), 0)
	qm.call("start_quest", "mision_02_hierbas")
	assert_eq(int(qm.call("get_state", "mision_02_hierbas")), 1)
	qm.call("report_progress", "collect", "hierba_jiu", 2)
	assert_eq(int(qm.call("get_progress", "mision_02_hierbas")), 2)
	qm.call("report_progress", "collect", "hierba_jiu", 3)
	assert_eq(int(qm.call("get_state", "mision_02_hierbas")), 2)
