extends Resource
class_name ExpeditionTableRowDef

@export var band_name: String = "A"
@export var min_clearing_count: int = 3
@export var max_clearing_count: int = 4
@export var objective_clear_encounters: int = 2
@export var objective_find_chests: int = 1
@export var elite_chance: float = 0.10
@export var legendary_chance: float = 0.05
@export var corridor_trap_chance: float = 0.20
@export var corridor_random_combat_chance: float = 0.30
@export var clearing_chest_chance: float = 0.30
@export var clearing_combat_chance: float = 0.40
@export var clearing_both_chance: float = 0.30
@export var reward_tier: String = "low"


func to_dictionary() -> Dictionary:
	return {
		"band_name": band_name,
		"min_clearing_count": min_clearing_count,
		"max_clearing_count": max_clearing_count,
		"objective_clear_encounters": objective_clear_encounters,
		"objective_find_chests": objective_find_chests,
		"elite_chance": elite_chance,
		"legendary_chance": legendary_chance,
		"corridor_trap_chance": corridor_trap_chance,
		"corridor_random_combat_chance": corridor_random_combat_chance,
		"clearing_chest_chance": clearing_chest_chance,
		"clearing_combat_chance": clearing_combat_chance,
		"clearing_both_chance": clearing_both_chance,
		"reward_tier": reward_tier,
	}
