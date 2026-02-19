extends Node

var resonance: int = 0


func apply_expedition_delta(
	deaths: int,
	sacrifices: int,
	avg_trauma: float,
	avg_bond: float,
	moral_event: String,
	legendary_states: Array
) -> int:
	var delta: int = 0
	delta += deaths * 10
	delta += sacrifices * 15
	delta += int(round(avg_trauma / 10.0))
	delta -= int(round(avg_bond / 10.0))
	delta += _moral_delta(moral_event)
	if legendary_states.size() > 0:
		delta += _legendary_delta(legendary_states)

	resonance += delta
	return delta


func apply_moral_event(moral_event: String) -> int:
	var delta: int = _moral_delta(moral_event)
	resonance += delta
	return delta


func apply_campaign_end_legendary_states(legendary_states: Array) -> int:
	var delta: int = _legendary_delta(legendary_states)
	resonance += delta
	return delta


func _moral_delta(moral_event: String) -> int:
	match moral_event:
		"Compassion":
			return -10
		"Exploitative":
			return 10
		_:
			return 0


func _legendary_delta(legendary_states: Array) -> int:
	var delta: int = 0
	for state in legendary_states:
		if state == "idyllic":
			delta -= 25
		elif state == "savage":
			delta += 25
	return delta


func ending_state() -> String:
	if resonance <= -50:
		return "Idyllic"
	if resonance >= 100:
		return "Harsh"
	return "Natural"
