extends Node

const KeepsakeScript = preload("res://scripts/entities/keepsake_instance.gd")

signal roster_updated
signal party_updated
signal expedition_updated
signal week_advanced(week: int)

const OUTCOME_CONTINUE: String = "continue"
const OUTCOME_RETURN_HUB_NO_REWARDS: String = "return_hub_no_rewards"
const OUTCOME_RETURN_HUB_RETREAT: String = "return_hub_retreat"

@export var roster_cap: int = 40
@export var building_slots: int = 3

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var current_biome: String = "Ashen Wilds"
var week_count: int = 0

var roster: Array = []
var active_party_indices: Array[int] = []
var dead_archive: Array[Dictionary] = []

var building_assignments: Dictionary = {
	"Infirmary": [],
	"Comfort Hall": [],
	"Pressure Room": [],
	"Stability Clinic": [],
}

var trapper_offers: Array = []
var current_expedition: Dictionary = {}

var campaign_flags: Dictionary = {
	"heart_unlocked": false,
	"bosses_defeated_count": 0,
	"ending_reached": false,
}

var campaign_totals: Dictionary = {
	"deaths": 0,
	"sacrifices": 0,
}


func _ready() -> void:
	rng.randomize()


func reset_campaign(p_seed: int = 0) -> void:
	if p_seed != 0:
		rng.seed = p_seed
	else:
		rng.randomize()
	week_count = 0
	current_biome = "Ashen Wilds"
	roster.clear()
	active_party_indices.clear()
	dead_archive.clear()
	trapper_offers.clear()
	current_expedition.clear()
	campaign_flags = {"heart_unlocked": false, "bosses_defeated_count": 0, "ending_reached": false}
	campaign_totals = {"deaths": 0, "sacrifices": 0}
	for key in building_assignments.keys():
		building_assignments[key] = []


func start_new_campaign(starter_breed_id: String) -> void:
	reset_campaign()
	var content_registry: Node = get_node("/root/ContentRegistry")
	var starter = content_registry.call("create_keepsake", starter_breed_id, 0, "Starter")
	if starter:
		roster.append(starter)
	for breed_id in ["emberkin", "tideling", "grovewisp"]:
		if roster.size() >= 3:
			break
		if breed_id == starter_breed_id:
			continue
		var ally = content_registry.call("create_keepsake", breed_id, 0, "%s Ally" % breed_id.capitalize())
		if ally:
			roster.append(ally)
	for idx in min(3, roster.size()):
		active_party_indices.append(idx)
	get_node("/root/InventoryManager").call("add_gold", 100)
	refresh_trapper_inventory()
	emit_signal("roster_updated")
	emit_signal("party_updated")


func export_state() -> Dictionary:
	var roster_data: Array = []
	for keepsake in roster:
		roster_data.append(keepsake.serialize())
	var offer_data: Array = []
	for offer in trapper_offers:
		offer_data.append(offer.serialize())
	return {
		"week_count": week_count,
		"current_biome": current_biome,
		"roster": roster_data,
		"active_party_indices": active_party_indices,
		"dead_archive": dead_archive.duplicate(true),
		"building_assignments": building_assignments.duplicate(true),
		"trapper_offers": offer_data,
		"campaign_flags": campaign_flags.duplicate(true),
		"campaign_totals": campaign_totals.duplicate(true),
		"current_expedition": current_expedition.duplicate(true),
	}


func import_state(data: Dictionary) -> void:
	reset_campaign()
	week_count = int(data.get("week_count", 0))
	current_biome = String(data.get("current_biome", "Ashen Wilds"))
	campaign_flags = Dictionary(data.get("campaign_flags", campaign_flags)).duplicate(true)
	campaign_totals = Dictionary(data.get("campaign_totals", campaign_totals)).duplicate(true)
	dead_archive.clear()
	for entry in Array(data.get("dead_archive", [])):
		if typeof(entry) == TYPE_DICTIONARY:
			dead_archive.append(Dictionary(entry).duplicate(true))
	building_assignments = Dictionary(data.get("building_assignments", building_assignments)).duplicate(true)
	active_party_indices.clear()
	for idx in Array(data.get("active_party_indices", [])):
		active_party_indices.append(int(idx))
	current_expedition = Dictionary(data.get("current_expedition", {})).duplicate(true)

	var content_registry: Node = get_node("/root/ContentRegistry")
	roster.clear()
	for entry in Array(data.get("roster", [])):
		var k = KeepsakeScript.new()
		k.deserialize(entry, content_registry)
		roster.append(k)
	trapper_offers.clear()
	for entry in Array(data.get("trapper_offers", [])):
		var offer = KeepsakeScript.new()
		offer.deserialize(entry, content_registry)
		trapper_offers.append(offer)

	emit_signal("roster_updated")
	emit_signal("party_updated")
	emit_signal("expedition_updated")


func get_party() -> Array:
	var party: Array = []
	for idx in active_party_indices:
		if idx >= 0 and idx < roster.size():
			party.append(roster[idx])
	return party


func can_embark() -> bool:
	return get_party().size() == 3


func add_party_member(roster_index: int) -> bool:
	if active_party_indices.has(roster_index) or active_party_indices.size() >= 3:
		return false
	if roster_index < 0 or roster_index >= roster.size():
		return false
	active_party_indices.append(roster_index)
	emit_signal("party_updated")
	return true


func remove_party_member(roster_index: int) -> bool:
	if not active_party_indices.has(roster_index):
		return false
	active_party_indices.erase(roster_index)
	emit_signal("party_updated")
	return true


func rename_roster_member(roster_index: int, new_name: String) -> void:
	if roster_index < 0 or roster_index >= roster.size():
		return
	roster[roster_index].nickname = new_name
	emit_signal("roster_updated")


func release_roster_member(roster_index: int) -> bool:
	if roster_index < 0 or roster_index >= roster.size():
		return false
	roster.remove_at(roster_index)
	_reindex_after_roster_change(roster_index)
	emit_signal("roster_updated")
	emit_signal("party_updated")
	return true


func _reindex_after_roster_change(removed_index: int) -> void:
	var updated_party: Array[int] = []
	for idx in active_party_indices:
		if idx == removed_index:
			continue
		updated_party.append(idx - 1 if idx > removed_index else idx)
	active_party_indices = updated_party
	for building_name in building_assignments.keys():
		var updated: Array = []
		for idx in building_assignments[building_name]:
			if idx == removed_index:
				continue
			updated.append(idx - 1 if idx > removed_index else idx)
		building_assignments[building_name] = updated


func assign_to_building(building_name: String, roster_index: int) -> bool:
	if not building_assignments.has(building_name):
		return false
	if roster_index < 0 or roster_index >= roster.size():
		return false
	var slots: Array = building_assignments[building_name]
	if slots.has(roster_index) or slots.size() >= building_slots:
		return false
	slots.append(roster_index)
	building_assignments[building_name] = slots
	return true


func clear_building_assignment(building_name: String, roster_index: int) -> void:
	if building_assignments.has(building_name):
		building_assignments[building_name].erase(roster_index)


func resolve_building_tasks() -> void:
	for idx in building_assignments.get("Infirmary", []):
		if idx >= 0 and idx < roster.size():
			roster[idx].building_heal()
	for idx in building_assignments.get("Comfort Hall", []):
		if idx >= 0 and idx < roster.size():
			roster[idx].building_comfort()
	for idx in building_assignments.get("Pressure Room", []):
		if idx >= 0 and idx < roster.size():
			roster[idx].building_pressure()
	for idx in building_assignments.get("Stability Clinic", []):
		if idx >= 0 and idx < roster.size():
			roster[idx].building_stability()
	for key in building_assignments.keys():
		building_assignments[key] = []
	emit_signal("roster_updated")


func refresh_trapper_inventory() -> void:
	trapper_offers.clear()
	var roll: float = rng.randf()
	var count: int = 0
	if roll < 0.50:
		count = 0
	elif roll < 0.85:
		count = 1
	else:
		count = 2
	var content_registry: Node = get_node("/root/ContentRegistry")
	var pool: Array[String] = content_registry.call("recruit_pool_for_biome", current_biome)
	var biome_level: int = get_node("/root/BiomeManager").call("get_biome_level", current_biome)
	for i in count:
		var breed_id: String = pool[rng.randi_range(0, pool.size() - 1)]
		var recruit = content_registry.call("create_keepsake", breed_id, max(0, biome_level - 1), "Recruit %d" % (i + 1))
		recruit.bond = 40
		recruit.stability = 80
		recruit.trauma = 10
		trapper_offers.append(recruit)


func trapper_recruit_cost() -> int:
	var biome_level: int = get_node("/root/BiomeManager").call("get_biome_level", current_biome)
	return 30 + max(0, biome_level - 1) * 10


func recruit_from_trapper(offer_index: int, release_roster_index: int = -1) -> Dictionary:
	if offer_index < 0 or offer_index >= trapper_offers.size():
		return {"ok": false, "reason": "invalid_offer"}
	var inventory: Node = get_node("/root/InventoryManager")
	var cost: int = trapper_recruit_cost()
	if not inventory.call("spend_gold", cost):
		return {"ok": false, "reason": "insufficient_gold"}
	if roster.size() >= roster_cap:
		if release_roster_index < 0 or release_roster_index >= roster.size():
			inventory.call("add_gold", cost)
			return {"ok": false, "reason": "roster_full"}
		release_roster_member(release_roster_index)
	roster.append(trapper_offers[offer_index])
	trapper_offers.remove_at(offer_index)
	emit_signal("roster_updated")
	return {"ok": true}


func start_expedition_run(biome_name: String) -> Dictionary:
	if not can_embark():
		return {"ok": false, "reason": "party_not_full"}
	current_biome = biome_name
	var biome_manager: Node = get_node("/root/BiomeManager")
	var biome_level: int = biome_manager.call("get_biome_level", biome_name)
	var invasion_triggered: bool = biome_manager.call("roll_invasion_encounter", biome_name, rng)
	var nodes: Array = _generate_expedition_nodes(biome_name, biome_level, invasion_triggered)
	current_expedition = {
		"biome": biome_name,
		"biome_level": biome_level,
		"nodes": nodes,
		"index": 0,
		"party_indices": active_party_indices.duplicate(),
		"run_stash_gold": 0,
		"run_stash_items": {},
		"deaths": 0,
		"sacrifices": 0,
		"moral_event": "Neutral",
		"legendary_states": [],
		"active": true,
	}
	emit_signal("expedition_updated")
	return {"ok": true, "nodes": nodes, "invasion_triggered": invasion_triggered}


func _generate_expedition_nodes(biome_name: String, biome_level: int, invasion_triggered: bool) -> Array:
	var node_count: int = clampi(biome_level + 2, 3, 8)
	var nodes: Array = [{"type": "Combat", "label": "Combat Start"}]
	var event_inserted: bool = false
	for i in range(1, node_count - 1):
		if not event_inserted and (i == int(node_count * 0.5) or rng.randf() < 0.35):
			nodes.append({"type": "Event", "label": "Field Event"})
			event_inserted = true
		else:
			nodes.append({"type": "Combat", "label": "Combat Node"})
	if not event_inserted and nodes.size() > 1:
		nodes[1] = {"type": "Event", "label": "Field Event"}
	if biome_level >= 6 and nodes.size() > 2:
		nodes[nodes.size() - 2] = {"type": "Elite", "label": "Elite Node"}
	var biome_state: Dictionary = get_node("/root/BiomeManager").call("get_biome_state", biome_name)
	var legendary_done: bool = bool(biome_state.get("legendary_defeated", false) or biome_state.get("legendary_captured", false))
	nodes.append({"type": "Legendary", "label": "Legendary Node"} if not legendary_done else {"type": "Elite" if biome_level >= 4 else "Combat", "label": "Final Node"})
	if invasion_triggered and nodes.size() > 0:
		nodes[0] = {"type": "Legendary", "label": "Invasion Encounter"}
	return nodes


func get_current_expedition_node() -> Dictionary:
	if current_expedition.is_empty() or not current_expedition.get("active", false):
		return {}
	var idx: int = int(current_expedition.get("index", 0))
	var nodes: Array = current_expedition.get("nodes", [])
	if idx < 0 or idx >= nodes.size():
		return {}
	return nodes[idx]


func advance_expedition_node() -> void:
	if current_expedition.is_empty():
		return
	current_expedition["index"] = int(current_expedition.get("index", 0)) + 1
	emit_signal("expedition_updated")


func current_expedition_completed() -> bool:
	if current_expedition.is_empty():
		return true
	return int(current_expedition.get("index", 0)) >= Array(current_expedition.get("nodes", [])).size()


func apply_event_choice(choice_id: String) -> Dictionary:
	if current_expedition.is_empty():
		return {}
	var party: Array = get_party()
	var moral: String = "Neutral"
	match choice_id:
		"Compassion":
			moral = "Compassion"
			for unit in party:
				unit.bond = clampi(unit.bond + 5, 0, 100)
		"Exploitative":
			moral = "Exploitative"
			for unit in party:
				unit.trauma = clampi(unit.trauma + 5, 0, 100)
		_:
			for unit in party:
				unit.stability = clampi(unit.stability + 3, 0, 100)
	if rng.randf() < 0.05 and party.size() > 0:
		party[rng.randi_range(0, party.size() - 1)].apply_injury("Event Scar")
	current_expedition["moral_event"] = moral
	advance_expedition_node()
	return {"moral": moral}


func apply_combat_node_rewards(node_type: String) -> Dictionary:
	if current_expedition.is_empty():
		return {}
	var gold_reward: int = 10
	var item_chance: float = 0.20
	if node_type == "Elite":
		gold_reward = 20
		item_chance = 0.40
	elif node_type == "Legendary":
		gold_reward = 50
		item_chance = 1.0
	current_expedition["run_stash_gold"] = int(current_expedition.get("run_stash_gold", 0)) + gold_reward
	var item_id: String = ""
	if rng.randf() < item_chance:
		item_id = get_node("/root/InventoryManager").call("random_consumable_id", rng)
		var run_items: Dictionary = Dictionary(current_expedition.get("run_stash_items", {}))
		run_items[item_id] = int(run_items.get(item_id, 0)) + 1
		current_expedition["run_stash_items"] = run_items
	return {"gold": gold_reward, "item": item_id}


func apply_node_combat_result(victory: bool, node_type: String) -> Dictionary:
	var party: Array = get_party()
	if not victory:
		if evaluate_expedition_outcome(party, false)["outcome"] == OUTCOME_RETURN_HUB_NO_REWARDS:
			for unit in party:
				record_death(unit, "wipe")
			current_expedition.clear()
			return {"return_hub": true, "wipe": true}
		_record_combat_deaths(party)
		return {"return_hub": false, "wipe": false}
	_record_combat_deaths(party)
	var reward: Dictionary = apply_combat_node_rewards(node_type)
	if node_type == "Legendary":
		get_node("/root/BiomeManager").call("set_legendary_defeated", current_biome, true)
		_update_boss_progress()
		get_node("/root/SaveManager").call("save_game")
	advance_expedition_node()
	if current_expedition_completed():
		return {"return_hub": true, "wipe": false, "expedition_result": complete_expedition(false), "reward": reward}
	return {"return_hub": false, "wipe": false, "reward": reward}


func retreat_expedition() -> Dictionary:
	return complete_expedition(true)


func complete_expedition(retreated: bool) -> Dictionary:
	if current_expedition.is_empty():
		return {}
	var outcome: Dictionary = evaluate_expedition_outcome(
		get_party(),
		retreated,
		{"gold": current_expedition.get("run_stash_gold", 0), "items": current_expedition.get("run_stash_items", {})}
	)
	if bool(outcome.get("keep_loot", false)):
		var inventory: Node = get_node("/root/InventoryManager")
		inventory.call("add_gold", int(current_expedition.get("run_stash_gold", 0)))
		for item_id in Dictionary(current_expedition.get("run_stash_items", {})).keys():
			inventory.call("add_item", item_id, int(current_expedition["run_stash_items"][item_id]))
	var result: Dictionary = apply_expedition_result(
		bool(outcome.get("objective_success", false)),
		int(current_expedition.get("deaths", 0)),
		int(current_expedition.get("sacrifices", 0)),
		_average_party_value("trauma"),
		_average_party_value("bond"),
		String(current_expedition.get("moral_event", "Neutral")),
		Array(current_expedition.get("legendary_states", []))
	)
	week_count += 1
	resolve_building_tasks()
	refresh_trapper_inventory()
	get_node("/root/SaveManager").call("save_game")
	current_expedition.clear()
	emit_signal("week_advanced", week_count)
	return {"outcome": outcome, "expedition": result, "week": week_count}


func _average_party_value(property_name: String) -> float:
	var party: Array = get_party()
	if party.is_empty():
		return 0.0
	var total: float = 0.0
	for unit in party:
		total += float(unit.get(property_name))
	return total / float(party.size())


func record_death(unit, cause: String) -> void:
	if not unit:
		return
	for entry in dead_archive:
		if entry.get("name", "") == unit.nickname and entry.get("week", -1) == week_count and entry.get("cause", "") == cause:
			return
	dead_archive.append({
		"name": unit.nickname,
		"breed_id": unit.breed.breed_id if unit.breed else "",
		"form_id": unit.form.form_id if unit.form else "",
		"level": unit.level,
		"cause": cause,
		"week": week_count,
	})
	campaign_totals["deaths"] = int(campaign_totals.get("deaths", 0)) + 1
	if not current_expedition.is_empty():
		current_expedition["deaths"] = int(current_expedition.get("deaths", 0)) + 1


func add_sacrifice(unit) -> void:
	record_death(unit, "sacrifice")
	campaign_totals["sacrifices"] = int(campaign_totals.get("sacrifices", 0)) + 1
	if not current_expedition.is_empty():
		current_expedition["sacrifices"] = int(current_expedition.get("sacrifices", 0)) + 1


func _record_combat_deaths(party: Array) -> void:
	for unit in party:
		if unit and not unit.is_alive():
			record_death(unit, "combat")


func evaluate_expedition_outcome(party: Array, retreated: bool, loot_kept: Dictionary = {}) -> Dictionary:
	var alive_count: int = 0
	for unit in party:
		if unit and unit.is_alive():
			alive_count += 1
	if alive_count <= 0:
		return {"outcome": OUTCOME_RETURN_HUB_NO_REWARDS, "return_to_hub": true, "keep_loot": false, "mission_rewards": false, "objective_success": false, "loot": {}}
	if retreated:
		return {"outcome": OUTCOME_RETURN_HUB_RETREAT, "return_to_hub": true, "keep_loot": true, "mission_rewards": false, "objective_success": false, "loot": loot_kept}
	return {"outcome": OUTCOME_CONTINUE, "return_to_hub": false, "keep_loot": true, "mission_rewards": true, "objective_success": true, "loot": loot_kept}


func apply_expedition_result(success: bool, deaths: int, sacrifices: int, avg_trauma: float, avg_bond: float, moral_event: String, legendary_states: Array) -> Dictionary:
	var biome_manager: Node = get_node("/root/BiomeManager")
	var resonance_manager: Node = get_node("/root/ResonanceManager")
	if success:
		biome_manager.call("mission_success", current_biome)
	if legendary_states.size() > 0:
		biome_manager.call("set_legendary_defeated", current_biome, true)
	var resonance_delta: int = resonance_manager.call("apply_expedition_delta", deaths, sacrifices, avg_trauma, avg_bond, moral_event, legendary_states)
	return {
		"biome": current_biome,
		"biome_level": biome_manager.call("get_biome_level", current_biome),
		"enemy_multiplier": biome_manager.call("enemy_multiplier", current_biome),
		"expedition_length": biome_manager.call("expedition_length", current_biome),
		"resonance_delta": resonance_delta,
		"resonance_total": resonance_manager.get("resonance"),
		"ending_preview": resonance_manager.call("ending_state"),
		"biome_cleared": biome_manager.call("biome_cleared", current_biome),
	}


func _update_boss_progress() -> void:
	var biome_manager: Node = get_node("/root/BiomeManager")
	var count: int = 0
	for biome_name in biome_manager.get("biome_states").keys():
		var state: Dictionary = biome_manager.call("get_biome_state", biome_name)
		if bool(state.get("legendary_defeated", false) or state.get("legendary_captured", false)):
			count += 1
	campaign_flags["bosses_defeated_count"] = count
	if count >= 5:
		campaign_flags["heart_unlocked"] = true


func resolve_campaign_end(legendary_states: Array) -> Dictionary:
	var resonance_manager: Node = get_node("/root/ResonanceManager")
	var delta: int = resonance_manager.call("apply_campaign_end_legendary_states", legendary_states)
	campaign_flags["ending_reached"] = true
	return {"campaign_end_delta": delta, "resonance_total": resonance_manager.get("resonance"), "ending": resonance_manager.call("ending_state")}


func start_heart_of_turning() -> Dictionary:
	var resonance_manager: Node = get_node("/root/ResonanceManager")
	var heart_manager: Node = get_node("/root/HeartBossManager")
	heart_manager.call("start_encounter", int(resonance_manager.get("resonance")))
	current_expedition = {
		"biome": "Heart",
		"biome_level": 6,
		"nodes": [{"type": "HeartPhase", "label": "Heart Phase 1"}, {"type": "HeartPhase", "label": "Heart Phase 2"}, {"type": "HeartPhase", "label": "Heart Phase 3"}],
		"index": 0,
		"party_indices": active_party_indices.duplicate(),
		"run_stash_gold": 0,
		"run_stash_items": {},
		"deaths": 0,
		"sacrifices": 0,
		"moral_event": "Neutral",
		"legendary_states": [],
		"active": true,
	}
	emit_signal("expedition_updated")
	return {"phase": 1, "profile": heart_manager.call("current_phase_profile")}


func on_heart_phase_defeated() -> Dictionary:
	var heart_manager: Node = get_node("/root/HeartBossManager")
	var result: Dictionary = heart_manager.call("on_phase_defeated")
	advance_expedition_node()
	return result
