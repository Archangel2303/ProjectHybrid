extends Node

const ROSTER_CAP: int = 40


func capture_chance(target, method: String) -> float:
	var base: float = 0.04 if target.breed and target.breed.is_legendary else 0.20
	var hp_missing_ratio: float = float(target.max_hp - target.current_hp) / float(max(1, target.max_hp))
	var hp_bonus: float = clampf(hp_missing_ratio * 0.25, 0.0, 0.25)
	var method_bonus_map: Dictionary = {
		"Soothe": 0.08,
		"Restrain": 0.05,
		"Overwhelm": 0.10,
	}
	var method_bonus: float = method_bonus_map.get(method, 0.0)
	return clampf(base + hp_bonus + method_bonus, 0.0, 0.95)


func attempt_capture(
	target,
	method: String,
	rng: RandomNumberGenerator,
	roster_size: int,
	_legendary_overflow_choice: String = "Release"
) -> Dictionary:
	var chance: float = capture_chance(target, method)
	var roll: bool = rng.randf() <= chance
	if not roll:
		return {
			"captured": false,
			"chance": chance,
			"requires_overflow_prompt": false,
			"roster_full": roster_size >= ROSTER_CAP,
			"legendary": target.breed and target.breed.is_legendary,
			"resonance_delta": 0,
			"legendary_escaped": false,
		}

	if roster_size >= ROSTER_CAP:
		if target.breed and target.breed.is_legendary:
			return {
				"captured": false,
				"chance": chance,
				"requires_overflow_prompt": true,
				"roster_full": true,
				"legendary": true,
				"resonance_delta": 0,
				"legendary_escaped": false,
			}
		return {
			"captured": false,
			"chance": chance,
			"requires_overflow_prompt": false,
			"roster_full": true,
			"legendary": false,
			"resonance_delta": 0,
			"legendary_escaped": false,
		}

	return {
		"captured": roll,
		"chance": chance,
		"requires_overflow_prompt": false,
		"roster_full": roster_size >= ROSTER_CAP,
		"legendary": target.breed and target.breed.is_legendary,
		"resonance_delta": 0,
		"legendary_escaped": false,
	}


func resolve_legendary_overflow(choice: String) -> Dictionary:
	match choice:
		"Release":
			return {
				"capture_finalized": true,
				"resonance_delta": 10,
				"legendary_escaped": false,
			}
		"Feed":
			return {
				"capture_finalized": true,
				"resonance_delta": 15,
				"legendary_escaped": false,
			}
		_:
			return {
				"capture_finalized": false,
				"resonance_delta": 0,
				"legendary_escaped": true,
			}
