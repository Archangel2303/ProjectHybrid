extends Node

@export var phase_1_stats: Dictionary = {
	"label": "Phase 1 - Neutral",
	"hp": 350,
	"power": 30,
	"armor": 18,
	"speed": 12,
}

@export var phase_2_positive_stats: Dictionary = {
	"label": "Phase 2 - Resonant Harsh",
	"hp": 420,
	"power": 38,
	"armor": 20,
	"speed": 14,
}

@export var phase_2_negative_stats: Dictionary = {
	"label": "Phase 2 - Resonant Gentle",
	"hp": 420,
	"power": 28,
	"armor": 24,
	"speed": 14,
}

@export var phase_2_neutral_stats: Dictionary = {
	"label": "Phase 2 - Resonant Neutral",
	"hp": 420,
	"power": 33,
	"armor": 22,
	"speed": 14,
}

@export var phase_3_stats: Dictionary = {
	"label": "Phase 3 - Apex",
	"hp": 500,
	"power": 44,
	"armor": 26,
	"speed": 16,
}

var current_phase: int = 1
var resonance_at_start: int = 0
var encounter_complete: bool = false


func start_encounter(resonance_value: int) -> void:
	resonance_at_start = resonance_value
	current_phase = 1
	encounter_complete = false


func current_phase_profile() -> Dictionary:
	match current_phase:
		1:
			return phase_1_stats
		2:
			if resonance_at_start < 0:
				return phase_2_negative_stats
			if resonance_at_start > 0:
				return phase_2_positive_stats
			return phase_2_neutral_stats
		_:
			return phase_3_stats


func on_phase_defeated() -> Dictionary:
	if current_phase < 3:
		current_phase += 1
	else:
		encounter_complete = true
	return {
		"current_phase": current_phase,
		"profile": current_phase_profile(),
		"encounter_complete": encounter_complete,
	}


func is_final_phase() -> bool:
	return current_phase == 3
