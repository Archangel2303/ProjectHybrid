extends Node

@export var gold: int = 0
var items: Dictionary = {}
var item_defs: Dictionary = {
	"cleanse_salve": {
		"item_id": "cleanse_salve",
		"name": "Cleanse Salve",
		"type": "consumable",
		"price": 20,
		"effect": "cleanse",
	},
	"stability_tonic": {
		"item_id": "stability_tonic",
		"name": "Stability Tonic",
		"type": "consumable",
		"price": 18,
		"effect": "stability_15",
	},
	"trauma_sedative": {
		"item_id": "trauma_sedative",
		"name": "Trauma Sedative",
		"type": "consumable",
		"price": 18,
		"effect": "trauma_minus_10",
	},
}


func reset_inventory() -> void:
	gold = 0
	items.clear()


func add_gold(amount: int) -> void:
	gold += max(0, amount)


func spend_gold(amount: int) -> bool:
	if amount < 0:
		return false
	if gold < amount:
		return false
	gold -= amount
	return true


func get_item_count(item_id: String) -> int:
	return int(items.get(item_id, 0))


func add_item(item_id: String, amount: int = 1) -> void:
	if not item_defs.has(item_id):
		return
	items[item_id] = get_item_count(item_id) + max(0, amount)


func remove_item(item_id: String, amount: int = 1) -> bool:
	var current: int = get_item_count(item_id)
	if current < amount:
		return false
	var remaining: int = current - amount
	if remaining <= 0:
		items.erase(item_id)
	else:
		items[item_id] = remaining
	return true


func list_owned_items() -> Array:
	var owned: Array = []
	for item_id in items.keys():
		if get_item_count(item_id) > 0 and item_defs.has(item_id):
			var row: Dictionary = item_defs[item_id].duplicate(true)
			row["count"] = get_item_count(item_id)
			owned.append(row)
	return owned


func random_consumable_id(rng: RandomNumberGenerator) -> String:
	var keys: Array = ["cleanse_salve", "stability_tonic", "trauma_sedative"]
	return keys[rng.randi_range(0, keys.size() - 1)]


func apply_item_to_target(item_id: String, target) -> bool:
	if not target:
		return false
	if get_item_count(item_id) <= 0:
		return false
	if not item_defs.has(item_id):
		return false

	var applied: bool = false
	match item_id:
		"cleanse_salve":
			applied = _apply_cleanse(target)
		"stability_tonic":
			target.restore_stability(15)
			applied = true
		"trauma_sedative":
			target.trauma = clampi(target.trauma - 10, 0, 100)
			applied = true
		_:
			applied = false

	if applied:
		remove_item(item_id, 1)
	return applied


func _apply_cleanse(target) -> bool:
	var cleansable: Array[String] = ["Scorched", "Overgrown", "Guarded", "Soaked", "Off-Balance", "Dread"]
	for status_name in cleansable:
		if target.has_status(status_name):
			target.remove_status(status_name)
			return true
	return false


func export_state() -> Dictionary:
	return {
		"gold": gold,
		"items": items.duplicate(true),
	}


func import_state(data: Dictionary) -> void:
	gold = int(data.get("gold", 0))
	items = Dictionary(data.get("items", {})).duplicate(true)
