extends Node


func resolve_damage(attacker, defender, move) -> Dictionary:
	var raw: int = max((move.power + attacker.power) - defender.effective_armor(), 1)
	var type_multiplier: float = get_type_multiplier(move.type, defender.get_types())
	if attacker.get_types().has(move.type):
		type_multiplier *= 1.10
	type_multiplier = clampf(type_multiplier, 0.50, 1.75)
	var soaked_bonus: float = defender.consume_soaked_bonus()
	var final_damage: int = max(1, int(round(raw * type_multiplier * (1.0 + soaked_bonus))))
	defender.take_damage(final_damage)
	return {
		"damage": final_damage,
		"raw": raw,
		"type_multiplier": type_multiplier,
		"soaked_bonus": soaked_bonus,
	}


func get_type_multiplier(attack_type: String, defender_types: Array[String]) -> float:
	if attack_type == "True":
		return 1.0
	var multiplier: float = 1.0
	for defender_type in defender_types:
		if attack_type == "Void" or defender_type == "Void":
			multiplier *= 1.10
		elif _is_strong_against(attack_type, defender_type):
			multiplier *= 1.25
		elif _is_weak_against(attack_type, defender_type):
			multiplier *= 0.80
	return clampf(multiplier, 0.50, 1.75)


func _is_strong_against(attack_type: String, defender_type: String) -> bool:
	return (
		(attack_type == "Scorch" and defender_type == "Overgrowth")
		or (attack_type == "Overgrowth" and defender_type == "Tide")
		or (attack_type == "Tide" and defender_type == "Scorch")
	)


func _is_weak_against(attack_type: String, defender_type: String) -> bool:
	return _is_strong_against(defender_type, attack_type)
