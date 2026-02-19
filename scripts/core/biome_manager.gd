extends Node

const MAX_LEVEL: int = 6
@export var invasion_chance: float = 0.02

var biome_states: Dictionary = {}


func _ready() -> void:
	_ensure_defaults()


func _ensure_defaults() -> void:
	for biome_name in ["Ashen Wilds", "Rooted Fen", "Glass Delta", "Gale Spires", "Silent Vault"]:
		_ensure_biome(biome_name)


func _ensure_biome(biome_name: String) -> void:
	if biome_states.has(biome_name):
		return
	biome_states[biome_name] = {
		"biome_level": 1,
		"legendary_defeated": false,
		"legendary_captured": false,
		"legendary_escaped": false,
	}


func get_biome_state(biome_name: String) -> Dictionary:
	_ensure_biome(biome_name)
	return biome_states[biome_name].duplicate(true)


func get_biome_level(biome_name: String) -> int:
	_ensure_biome(biome_name)
	return int(biome_states[biome_name]["biome_level"])


func mission_success(biome_name: String) -> int:
	_ensure_biome(biome_name)
	var next_level: int = min(get_biome_level(biome_name) + 1, MAX_LEVEL)
	biome_states[biome_name]["biome_level"] = next_level
	return next_level


func enemy_multiplier(biome_name: String) -> float:
	var level: int = get_biome_level(biome_name)
	return 1.0 + (0.08 * float(level - 1))


func expedition_length(biome_name: String) -> int:
	var level: int = get_biome_level(biome_name)
	return clampi(3 + (level - 1), 3, 8)


func set_legendary_defeated(biome_name: String, value: bool = true) -> void:
	_ensure_biome(biome_name)
	biome_states[biome_name]["legendary_defeated"] = value


func set_legendary_captured(biome_name: String, value: bool = true) -> void:
	_ensure_biome(biome_name)
	biome_states[biome_name]["legendary_captured"] = value
	if value:
		biome_states[biome_name]["legendary_escaped"] = false


func set_legendary_escaped(biome_name: String, value: bool = true) -> void:
	_ensure_biome(biome_name)
	if not biome_states[biome_name]["legendary_captured"]:
		biome_states[biome_name]["legendary_escaped"] = value


func biome_cleared(biome_name: String) -> bool:
	_ensure_biome(biome_name)
	return bool(
		biome_states[biome_name]["legendary_defeated"]
		or biome_states[biome_name]["legendary_captured"]
	)


func roll_invasion_encounter(biome_name: String, rng: RandomNumberGenerator) -> bool:
	_ensure_biome(biome_name)
	if not biome_states[biome_name]["legendary_escaped"]:
		return false
	if biome_states[biome_name]["legendary_captured"]:
		return false
	return rng.randf() < invasion_chance
