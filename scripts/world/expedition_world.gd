extends Node3D

const ExpeditionTableDefScript = preload("res://scripts/resources/expedition_table_def.gd")

@export var table_defs: Array[Resource] = []

@onready var player: CharacterBody3D = $Player
@onready var followers: Node3D = $Followers
@onready var hud: Control = $CanvasLayer/UI_ExpeditionHUD
@onready var scene_flow: CanvasLayer = $SceneFlow
@onready var debug_overlay: CanvasLayer = $WorldDebugOverlay
@onready var corridor_trigger: Area3D = $Corridor/SurpriseTrigger
@onready var exit_trigger: Area3D = $Corridor/ExitTrigger
@onready var chest_trigger: Area3D = $Clearing/ChestArea
@onready var encounter_trigger: Area3D = $Clearing/EncounterArea

var expedition_state: Dictionary = {}
var current_table_row: Dictionary = {}
var corridor_surprise_done: bool = false


func _ready() -> void:
	player.add_to_group("player")
	player.connect("interact_pressed", _on_interact_pressed)
	followers.call("rebuild_from_party", CampaignManager.call("get_party"))
	hud.connect("retreat_pressed", _on_retreat_pressed)
	corridor_trigger.body_entered.connect(_on_corridor_midpoint_entered)
	exit_trigger.body_entered.connect(_on_corridor_exit_entered)
	chest_trigger.body_entered.connect(_on_chest_area_entered)
	encounter_trigger.body_entered.connect(_on_encounter_area_entered)
	_initialize_or_restore_expedition_state()
	_apply_battle_return_if_present()
	_refresh_hud()


func _physics_process(delta: float) -> void:
	followers.call("update_positions", player.global_position, player.global_transform.basis, delta)
	_refresh_debug_overlay()


func _initialize_or_restore_expedition_state() -> void:
	expedition_state = Dictionary(CampaignManager.current_expedition)
	if expedition_state.is_empty() or not bool(expedition_state.get("active", false)):
		var biome_name: String = CampaignManager.current_biome
		var start: Dictionary = CampaignManager.call("start_expedition_run", biome_name)
		if not start.get("ok", false):
			var hub_scene: PackedScene = load("res://scenes/HubWorld.tscn")
			scene_flow.call("transition_to", hub_scene)
			return
		expedition_state = Dictionary(CampaignManager.current_expedition)
	if not expedition_state.has("world"):
		_setup_world_expedition()
	else:
		corridor_surprise_done = bool(expedition_state.world.get("corridor_surprise_done", false))


func _setup_world_expedition() -> void:
	var biome_name: String = String(expedition_state.get("biome", CampaignManager.current_biome))
	var biome_level: int = int(expedition_state.get("biome_level", BiomeManager.call("get_biome_level", biome_name)))
	var row: Dictionary = _roll_table_row(biome_name, biome_level)
	current_table_row = row
	var rng: RandomNumberGenerator = CampaignManager.rng
	var total_clearings: int = rng.randi_range(int(row.get("min_clearing_count", 3)), int(row.get("max_clearing_count", 4)))
	var invasion: bool = BiomeManager.call("roll_invasion_encounter", biome_name, rng)
	var objective_type: String = _roll_objective(row)
	var clearings: Array = []
	for i in total_clearings:
		var content_roll: String = _roll_clearing_content(row)
		clearings.append({
			"index": i,
			"has_chest": content_roll == "chest" or content_roll == "both",
			"has_encounter": content_roll == "combat" or content_roll == "both",
			"chest_opened": false,
			"encounter_done": false,
			"elite": false,
			"legendary": false,
		})
	if total_clearings > 0 and invasion:
		clearings[0]["legendary"] = true
	elif total_clearings > 0 and CampaignManager.rng.randf() < float(row.get("legendary_chance", 0.0)):
		clearings[total_clearings - 1]["legendary"] = true
	if total_clearings > 1 and CampaignManager.rng.randf() < float(row.get("elite_chance", 0.0)):
		clearings[max(0, total_clearings - 2)]["elite"] = true
	expedition_state["world"] = {
		"clearings": clearings,
		"current_clearing": 0,
		"phase": "corridor",
		"corridor_surprise_done": false,
		"invasion": invasion,
		"objective_type": objective_type,
		"objective_progress": 0,
		"objective_target": _objective_target(objective_type, row),
		"reward_tier": String(row.get("reward_tier", "low")),
		"table_row": row,
	}
	CampaignManager.current_expedition = expedition_state


func _roll_table_row(biome_name: String, biome_level: int) -> Dictionary:
	for def in table_defs:
		if def is ExpeditionTableDefScript and def.biome_id == biome_name:
			var row = def.get_row_for_level(biome_level)
			if row:
				return _table_row_to_dictionary(row)
	return {
		"band_name": "A",
		"min_clearing_count": 3,
		"max_clearing_count": 4,
		"objective_clear_encounters": 2,
		"objective_find_chests": 1,
		"elite_chance": 0.1,
		"legendary_chance": 0.05,
		"corridor_trap_chance": 0.2,
		"corridor_random_combat_chance": 0.3,
		"clearing_chest_chance": 0.3,
		"clearing_combat_chance": 0.4,
		"clearing_both_chance": 0.3,
		"reward_tier": "low",
	}


func _table_row_to_dictionary(row: Resource) -> Dictionary:
	if row.has_method("to_dictionary"):
		return row.call("to_dictionary")
	return {
		"band_name": str(_row_prop(row, "band_name", "A")),
		"min_clearing_count": int(_row_prop(row, "min_clearing_count", 3)),
		"max_clearing_count": int(_row_prop(row, "max_clearing_count", 4)),
		"objective_clear_encounters": int(_row_prop(row, "objective_clear_encounters", 2)),
		"objective_find_chests": int(_row_prop(row, "objective_find_chests", 1)),
		"elite_chance": float(_row_prop(row, "elite_chance", 0.1)),
		"legendary_chance": float(_row_prop(row, "legendary_chance", 0.05)),
		"corridor_trap_chance": float(_row_prop(row, "corridor_trap_chance", 0.2)),
		"corridor_random_combat_chance": float(_row_prop(row, "corridor_random_combat_chance", 0.3)),
		"clearing_chest_chance": float(_row_prop(row, "clearing_chest_chance", 0.3)),
		"clearing_combat_chance": float(_row_prop(row, "clearing_combat_chance", 0.4)),
		"clearing_both_chance": float(_row_prop(row, "clearing_both_chance", 0.3)),
		"reward_tier": str(_row_prop(row, "reward_tier", "low")),
	}


func _row_prop(row: Resource, key: String, default_value: Variant) -> Variant:
	var value: Variant = row.get(key)
	if value == null:
		return default_value
	return value


func _roll_objective(row: Dictionary) -> String:
	var choices: Array[String] = ["clear_encounters", "find_chests", "defeat_elite"]
	if float(row.get("legendary_chance", 0.0)) > 0.0:
		choices.append("defeat_legendary")
	return choices[CampaignManager.rng.randi_range(0, choices.size() - 1)]


func _objective_target(objective_type: String, row: Dictionary) -> int:
	match objective_type:
		"clear_encounters":
			return max(1, int(row.get("objective_clear_encounters", 2)))
		"find_chests":
			return max(1, int(row.get("objective_find_chests", 1)))
		_:
			return 1


func _roll_clearing_content(row: Dictionary) -> String:
	var roll: float = CampaignManager.rng.randf()
	var chest: float = float(row.get("clearing_chest_chance", 0.3))
	var combat: float = float(row.get("clearing_combat_chance", 0.4))
	if roll < chest:
		return "chest"
	if roll < chest + combat:
		return "combat"
	return "both"


func _on_interact_pressed() -> void:
	# Interactables are auto-triggered by proximity in this MVP pass.
	pass


func _on_corridor_midpoint_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if corridor_surprise_done:
		return
	corridor_surprise_done = true
	expedition_state.world["corridor_surprise_done"] = true
	CampaignManager.current_expedition = expedition_state
	_roll_corridor_surprise()


func _roll_corridor_surprise() -> void:
	var row: Dictionary = expedition_state.world.get("table_row", current_table_row)
	var roll: float = CampaignManager.rng.randf()
	var trap_chance: float = float(row.get("corridor_trap_chance", 0.2))
	var random_combat_chance: float = float(row.get("corridor_random_combat_chance", 0.3))
	if roll < trap_chance:
		_apply_trap_effect()
	elif roll < trap_chance + random_combat_chance:
		var small_pack: bool = CampaignManager.rng.randf() < 0.45
		_launch_battle("Combat", "corridor_random", 2 if small_pack else 3)
	else:
		hud.call("set_message", "Corridor is quiet.")


func _apply_trap_effect() -> void:
	var trap_roll: int = CampaignManager.rng.randi_range(0, 2)
	var party: Array = CampaignManager.call("get_party")
	match trap_roll:
		0:
			for unit in party:
				unit.take_direct_damage(10)
			hud.call("set_message", "Trap: Spike! Party took 10 damage.")
		1:
			for unit in party:
				unit.trauma = clampi(unit.trauma + 10, 0, 100)
			hud.call("set_message", "Trap: Horror Fog! +10 trauma.")
		_:
			for unit in party:
				unit.stability = clampi(unit.stability - 10, 0, 100)
			hud.call("set_message", "Trap: Slip! -10 stability.")
	_refresh_hud()


func _on_corridor_exit_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if String(expedition_state.world.get("phase", "corridor")) != "corridor":
		return
	expedition_state.world["phase"] = "clearing"
	CampaignManager.current_expedition = expedition_state
	_place_player_for_phase()
	hud.call("set_message", "Entered clearing.")


func _on_chest_area_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if String(expedition_state.world.get("phase", "")) != "clearing":
		return
	var clearing: Dictionary = _current_clearing()
	if not bool(clearing.get("has_chest", false)) or bool(clearing.get("chest_opened", false)):
		return
	clearing["chest_opened"] = true
	_update_current_clearing(clearing)
	var gold_gain: int = 12 + CampaignManager.rng.randi_range(0, 12)
	InventoryManager.call("add_gold", gold_gain)
	if CampaignManager.rng.randf() < 0.45:
		var item_id: String = InventoryManager.call("random_consumable_id", CampaignManager.rng)
		InventoryManager.call("add_item", item_id, 1)
	hud.call("set_message", "Chest opened: +%d gold." % gold_gain)
	_progress_objective("find_chests")
	_try_unlock_next_phase()


func _on_encounter_area_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if String(expedition_state.world.get("phase", "")) != "clearing":
		return
	var clearing: Dictionary = _current_clearing()
	if not bool(clearing.get("has_encounter", false)) or bool(clearing.get("encounter_done", false)):
		return
	if bool(clearing.get("legendary", false)):
		_launch_battle("Legendary", "clearing_legendary")
	elif bool(clearing.get("elite", false)):
		_launch_battle("Elite", "clearing_elite")
	else:
		_launch_battle("Combat", "clearing_encounter")


func _launch_battle(node_type: String, source: String, enemy_count_override: int = -1) -> void:
	CampaignManager.set_meta("world_battle_context", {
		"node_type": node_type,
		"source": source,
		"clearing_index": int(expedition_state.world.get("current_clearing", 0)),
		"enemy_count_override": enemy_count_override,
	})
	var battle_scene: PackedScene = load("res://scenes/BattleWorld.tscn")
	scene_flow.call("transition_to", battle_scene)


func _apply_battle_return_if_present() -> void:
	if not CampaignManager.has_meta("world_battle_result"):
		return
	var battle_data: Dictionary = Dictionary(CampaignManager.get_meta("world_battle_result", {}))
	CampaignManager.remove_meta("world_battle_result")
	if battle_data.is_empty():
		return
	var context: Dictionary = Dictionary(battle_data.get("context", {}))
	var result: Dictionary = Dictionary(battle_data.get("result", {}))
	if not bool(result.get("victory", false)):
		var outcome: Dictionary = CampaignManager.call("evaluate_expedition_outcome", CampaignManager.call("get_party"), false)
		if outcome.get("outcome", "") == CampaignManager.OUTCOME_RETURN_HUB_NO_REWARDS:
			CampaignManager.current_expedition.clear()
			var hub_scene: PackedScene = load("res://scenes/HubWorld.tscn")
			scene_flow.call("transition_to", hub_scene)
			return
	var source: String = String(context.get("source", ""))
	if source == "corridor_random":
		hud.call("set_message", "Random encounter resolved.")
		CampaignManager.call("apply_combat_node_rewards", "Combat")
		return
	var clearing: Dictionary = _current_clearing()
	clearing["encounter_done"] = true
	_update_current_clearing(clearing)
	if source == "clearing_legendary":
		_progress_objective("defeat_legendary")
		BiomeManager.call("set_legendary_defeated", CampaignManager.current_biome, true)
	elif source == "clearing_elite":
		_progress_objective("defeat_elite")
	else:
		_progress_objective("clear_encounters")
	CampaignManager.call("apply_combat_node_rewards", String(context.get("node_type", "Combat")))
	_try_unlock_next_phase()


func _try_unlock_next_phase() -> void:
	var clearing: Dictionary = _current_clearing()
	var done: bool = (not bool(clearing.get("has_chest", false)) or bool(clearing.get("chest_opened", false))) and (not bool(clearing.get("has_encounter", false)) or bool(clearing.get("encounter_done", false)))
	if not done:
		_refresh_hud()
		return
	var world: Dictionary = expedition_state.world
	var idx: int = int(world.get("current_clearing", 0)) + 1
	if idx >= Array(world.get("clearings", [])).size():
		_complete_world_expedition()
		return
	world["current_clearing"] = idx
	world["phase"] = "corridor"
	world["corridor_surprise_done"] = false
	corridor_surprise_done = false
	expedition_state["world"] = world
	CampaignManager.current_expedition = expedition_state
	_place_player_for_phase()
	_refresh_hud()


func _complete_world_expedition() -> void:
	var objective_done: bool = int(expedition_state.world.get("objective_progress", 0)) >= int(expedition_state.world.get("objective_target", 1))
	if objective_done:
		CampaignManager.call("apply_expedition_result", true, 0, 0, 0.0, 0.0, "Neutral", [])
	var reward_tier: String = String(expedition_state.world.get("reward_tier", "low"))
	if reward_tier == "high":
		InventoryManager.call("add_gold", 80)
	elif reward_tier == "mid":
		InventoryManager.call("add_gold", 50)
	else:
		InventoryManager.call("add_gold", 25)
	CampaignManager.call("complete_expedition", false)
	var hub_scene: PackedScene = load("res://scenes/HubWorld.tscn")
	scene_flow.call("transition_to", hub_scene)


func _progress_objective(tag: String) -> void:
	if String(expedition_state.world.get("objective_type", "")) != tag:
		return
	expedition_state.world["objective_progress"] = int(expedition_state.world.get("objective_progress", 0)) + 1
	CampaignManager.current_expedition = expedition_state
	_refresh_hud()


func _current_clearing() -> Dictionary:
	var world: Dictionary = expedition_state.world
	var clearings: Array = Array(world.get("clearings", []))
	var idx: int = clampi(int(world.get("current_clearing", 0)), 0, max(0, clearings.size() - 1))
	if clearings.is_empty():
		return {}
	return Dictionary(clearings[idx])


func _update_current_clearing(updated: Dictionary) -> void:
	var world: Dictionary = expedition_state.world
	var clearings: Array = Array(world.get("clearings", []))
	var idx: int = clampi(int(world.get("current_clearing", 0)), 0, max(0, clearings.size() - 1))
	if clearings.is_empty():
		return
	clearings[idx] = updated
	world["clearings"] = clearings
	expedition_state["world"] = world
	CampaignManager.current_expedition = expedition_state
	_refresh_hud()


func _place_player_for_phase() -> void:
	if String(expedition_state.world.get("phase", "corridor")) == "corridor":
		player.global_position = Vector3(0, 1.0, 20)
	else:
		player.global_position = Vector3(0, 1.0, -10)


func _refresh_hud() -> void:
	var world: Dictionary = expedition_state.get("world", {})
	var clearings: Array = Array(world.get("clearings", []))
	var idx: int = int(world.get("current_clearing", 0))
	hud.call("set_header", String(expedition_state.get("biome", "?")), int(expedition_state.get("biome_level", 1)), min(idx + 1, max(1, clearings.size())), max(1, clearings.size()))
	hud.call("set_objective", "Objective: %s (%d/%d)" % [String(world.get("objective_type", "none")), int(world.get("objective_progress", 0)), int(world.get("objective_target", 1))])
	var party_lines: Array[String] = []
	for unit in CampaignManager.call("get_party"):
		party_lines.append("%s %d/%d STB %d TRM %d" % [unit.nickname, unit.current_hp, unit.max_hp, unit.stability, unit.trauma])
	hud.call("set_party_summary", "\n".join(party_lines))


func _refresh_debug_overlay() -> void:
	var world: Dictionary = expedition_state.get("world", {})
	debug_overlay.call("set_lines", [
		"Biome: %s" % String(expedition_state.get("biome", CampaignManager.current_biome)),
		"Biome Level: %d" % int(expedition_state.get("biome_level", 1)),
		"Clearing Index: %d" % int(world.get("current_clearing", 0)),
		"Phase: %s" % String(world.get("phase", "corridor")),
		"Objective: %s" % String(world.get("objective_type", "none")),
		"Resonance: %d" % ResonanceManager.resonance,
	])


func _on_retreat_pressed() -> void:
	CampaignManager.call("retreat_expedition")
	var hub_scene: PackedScene = load("res://scenes/HubWorld.tscn")
	scene_flow.call("transition_to", hub_scene)
