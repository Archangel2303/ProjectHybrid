extends Node

const MAX_SLOTS: int = 5
const SAVE_FILE_TEMPLATE: String = "user://keepsakes_save_%d.json"

signal game_saved(slot: int)
signal game_loaded(slot: int)

var selected_slot: int = 1


func _slot_path(slot: int) -> String:
	return SAVE_FILE_TEMPLATE % clampi(slot, 1, MAX_SLOTS)


func set_selected_slot(slot: int) -> void:
	selected_slot = clampi(slot, 1, MAX_SLOTS)


func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(_slot_path(slot))


func save_game(slot: int = -1) -> bool:
	var target_slot: int = selected_slot if slot < 1 else slot
	set_selected_slot(target_slot)

	var campaign_manager: Node = get_node("/root/CampaignManager")
	var biome_manager: Node = get_node("/root/BiomeManager")
	var resonance_manager: Node = get_node("/root/ResonanceManager")
	var inventory_manager: Node = get_node("/root/InventoryManager")

	var payload: Dictionary = {
		"meta": {
			"slot": selected_slot,
			"timestamp": Time.get_unix_time_from_system(),
			"roster_count": campaign_manager.get("roster").size(),
			"week": campaign_manager.get("week_count"),
			"resonance": int(resonance_manager.get("resonance")),
		},
		"campaign": campaign_manager.call("export_state"),
		"biomes": biome_manager.get("biome_states"),
		"resonance": int(resonance_manager.get("resonance")),
		"inventory": inventory_manager.call("export_state"),
	}

	var file: FileAccess = FileAccess.open(_slot_path(selected_slot), FileAccess.WRITE)
	if not file:
		push_warning("[SaveManager] Failed opening save file for write: slot %d" % selected_slot)
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	emit_signal("game_saved", selected_slot)
	return true


func load_game(slot: int = -1) -> bool:
	var target_slot: int = selected_slot if slot < 1 else slot
	set_selected_slot(target_slot)
	if not slot_exists(selected_slot):
		return false

	var file: FileAccess = FileAccess.open(_slot_path(selected_slot), FileAccess.READ)
	if not file:
		return false
	var text: String = file.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false

	var payload: Dictionary = parsed
	var campaign_manager: Node = get_node("/root/CampaignManager")
	var biome_manager: Node = get_node("/root/BiomeManager")
	var resonance_manager: Node = get_node("/root/ResonanceManager")
	var inventory_manager: Node = get_node("/root/InventoryManager")

	campaign_manager.call("import_state", Dictionary(payload.get("campaign", {})))
	biome_manager.set("biome_states", Dictionary(payload.get("biomes", {})).duplicate(true))
	resonance_manager.set("resonance", int(payload.get("resonance", 0)))
	inventory_manager.call("import_state", Dictionary(payload.get("inventory", {})))
	emit_signal("game_loaded", selected_slot)
	return true


func new_game(p_seed: int = 0) -> void:
	var campaign_manager: Node = get_node("/root/CampaignManager")
	var inventory_manager: Node = get_node("/root/InventoryManager")
	var resonance_manager: Node = get_node("/root/ResonanceManager")
	var biome_manager: Node = get_node("/root/BiomeManager")

	campaign_manager.call("reset_campaign", p_seed)
	inventory_manager.call("reset_inventory")
	resonance_manager.set("resonance", 0)
	biome_manager.call("_ensure_defaults")


func delete_save(slot: int) -> bool:
	var target_slot: int = clampi(slot, 1, MAX_SLOTS)
	if not slot_exists(target_slot):
		return false
	return DirAccess.remove_absolute(_slot_path(target_slot)) == OK


func list_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	for slot in range(1, MAX_SLOTS + 1):
		slots.append(get_slot_summary(slot))
	return slots


func get_slot_summary(slot: int) -> Dictionary:
	var target_slot: int = clampi(slot, 1, MAX_SLOTS)
	if not slot_exists(target_slot):
		return {
			"slot": target_slot,
			"exists": false,
			"timestamp": 0,
			"roster_count": 0,
			"week": 0,
			"resonance": 0,
		}
	var data: Dictionary = _read_slot_payload(target_slot)
	var meta: Dictionary = Dictionary(data.get("meta", {}))
	return {
		"slot": target_slot,
		"exists": true,
		"timestamp": int(meta.get("timestamp", 0)),
		"roster_count": int(meta.get("roster_count", 0)),
		"week": int(meta.get("week", 0)),
		"resonance": int(meta.get("resonance", 0)),
	}


func get_collection_for_slot(slot: int) -> Array[String]:
	if not slot_exists(slot):
		return []
	var payload: Dictionary = _read_slot_payload(slot)
	var breeds: Dictionary = {}
	var campaign: Dictionary = Dictionary(payload.get("campaign", {}))
	for unit in Array(campaign.get("roster", [])):
		if typeof(unit) == TYPE_DICTIONARY:
			var breed_id: String = String(unit.get("breed_id", ""))
			if breed_id != "":
				breeds[breed_id] = true
	for entry in Array(campaign.get("dead_archive", [])):
		if typeof(entry) == TYPE_DICTIONARY:
			var archived_breed: String = String(entry.get("breed_id", ""))
			if archived_breed != "":
				breeds[archived_breed] = true
	var list: Array[String] = []
	for key in breeds.keys():
		list.append(String(key))
	list.sort()
	return list


func _read_slot_payload(slot: int) -> Dictionary:
	if not slot_exists(slot):
		return {}
	var file: FileAccess = FileAccess.open(_slot_path(slot), FileAccess.READ)
	if not file:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return Dictionary(parsed)
