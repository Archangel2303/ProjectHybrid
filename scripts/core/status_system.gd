extends Node

var status_defs: Dictionary = {}


func _ready() -> void:
	_build_locked_statuses()


func _build_locked_statuses() -> void:
	status_defs.clear()
	status_defs["Scorched"] = _make_status("Scorched", 2, "dot")
	status_defs["Overgrown"] = _make_status("Overgrown", 2, "speed_down")
	status_defs["Guarded"] = _make_status("Guarded", 2, "armor_up")
	status_defs["Soaked"] = _make_status("Soaked", 1, "next_hit_bonus", true)
	status_defs["Off-Balance"] = _make_status("Off-Balance", 1, "swap_row")
	status_defs["Dread"] = _make_status("Dread", 2, "action_fail")
	status_defs["Shaken"] = _make_status("Shaken", 999, "break")


func _make_status(status_name: String, duration: int, effect_type: String, consumed_on_hit: bool = false) -> Resource:
	var status: Resource = load("res://scripts/resources/status_def.gd").new()
	status.status_name = status_name
	status.duration = duration
	status.effect_type = effect_type
	status.consumed_on_hit = consumed_on_hit
	return status


func get_status(status_name: String) -> Resource:
	return status_defs.get(status_name)


func apply_move_status(defender, move, rng: RandomNumberGenerator) -> bool:
	if not move.applies_status:
		return false
	if rng.randf() > move.status_chance:
		return false
	defender.apply_status(move.applies_status)
	if move.applies_status.status_name == "Off-Balance":
		defender.row = 1 - defender.row
	return true
