extends RefCounted
class_name KeepsakeInstance

const MAX_MOVES: int = 3

var nickname: String = ""

var breed: Resource
var form: Resource

var level: int = 0
var xp: int = 0

var max_hp: int = 100
var power: int = 20
var armor: int = 10
var speed: int = 15

var current_hp: int = 100

var stability: int = 100
var trauma: int = 0
var bond: int = 50

var strain_flag: bool = false
var friend_flag: bool = false
var autonomy_turn_granted: bool = false

var passive_id: String = ""
var moves: Array[Resource] = []

var quirks: Array[String] = []
var injuries: Array[String] = []

var active_statuses: Dictionary = {}
var row: int = 0
var legendary_state: String = "base"

@export var break_base_chance: float = 0.35
@export var break_overflow_cap: int = 20
@export var break_min_chance: float = 0.05
@export var break_max_chance: float = 0.95
@export var triad_modifier_cap: float = 0.12
@export var shaken_injury_chance: float = 0.08
@export var shaken_break_fail_chance: float = 0.05
@export var max_injuries: int = 2


func initialize(p_breed: Resource, p_form: Resource, p_level: int = 0, p_name: String = "") -> void:
	breed = p_breed
	form = p_form
	level = p_level
	nickname = p_name
	passive_id = form.passive_default if form else ""
	_recompute_stats()
	current_hp = max_hp
	moves = _pick_moves()


func _recompute_stats() -> void:
	max_hp = 100
	power = 20
	armor = 10
	speed = 15
	if form:
		max_hp += int(form.per_level_growth.get("hp", 0)) * level
		power += int(form.per_level_growth.get("power", 0)) * level
		armor += int(form.per_level_growth.get("armor", 0)) * level
		speed += int(form.per_level_growth.get("speed", 0)) * level
	current_hp = clampi(current_hp, 1, max_hp)


func _pick_moves() -> Array[Resource]:
	var selected: Array[Resource] = []
	if form:
		for move in form.move_pool:
			if selected.size() >= MAX_MOVES:
				break
			selected.append(move)
	if breed and breed.signature_move and selected.size() < MAX_MOVES:
		selected.append(breed.signature_move)
	return selected


func get_types() -> Array[String]:
	if not form:
		return []
	return form.types


func is_alive() -> bool:
	return current_hp > 0


func effective_speed() -> int:
	if has_status("Overgrown"):
		return int(round(speed * 0.75))
	return speed


func effective_armor() -> int:
	if has_status("Guarded"):
		return int(round(armor * 1.30))
	return armor


func has_status(status_name: String) -> bool:
	return active_statuses.has(status_name)


func apply_status(status_def: Resource) -> void:
	if not status_def:
		return
	if active_statuses.has(status_def.status_name):
		active_statuses[status_def.status_name]["remaining"] = status_def.duration
	else:
		active_statuses[status_def.status_name] = {
			"def": status_def,
			"remaining": status_def.duration,
		}


func remove_status(status_name: String) -> void:
	if active_statuses.has(status_name):
		active_statuses.erase(status_name)


func consume_soaked_bonus() -> float:
	if has_status("Soaked"):
		remove_status("Soaked")
		return 0.15
	return 0.0


func tick_status_end_turn() -> void:
	_sync_shaken_state()
	var keys: Array = active_statuses.keys()
	for status_name in keys:
		if status_name == "Scorched":
			var scorch_damage: int = max(1, int(round(max_hp * 0.05)))
			take_direct_damage(scorch_damage)
		active_statuses[status_name]["remaining"] -= 1
		if active_statuses[status_name]["remaining"] <= 0:
			active_statuses.erase(status_name)
	_sync_shaken_state()


func can_act(rng: RandomNumberGenerator) -> bool:
	if evaluate_break_trigger(rng):
		autonomy_turn_granted = true
		trauma = 60
	if has_status("Dread") and rng.randf() < 0.25:
		return false
	if has_status("Shaken"):
		if rng.randf() < shaken_injury_chance:
			apply_injury("Stress Fracture")
		if rng.randf() < shaken_break_fail_chance:
			return false
	return true


func consume_autonomy_turn() -> bool:
	var granted: bool = autonomy_turn_granted
	autonomy_turn_granted = false
	return granted


func evaluate_break_trigger(rng: RandomNumberGenerator) -> bool:
	if trauma < 100:
		return false
	return rng.randf() < get_break_chance()


func get_break_chance() -> float:
	var overflow: int = clampi(trauma - 100, 0, break_overflow_cap)
	var break_chance: float = break_base_chance + (float(overflow) / 100.0)
	break_chance += _triad_modifier(stability)
	break_chance += _triad_modifier(bond)
	return clampf(break_chance, break_min_chance, break_max_chance)


func _triad_modifier(value: int) -> float:
	var v: int = clampi(value, 0, 100)
	if v <= 20:
		return triad_modifier_cap
	if v < 40:
		return lerpf(triad_modifier_cap, 0.0, float(v - 20) / 20.0)
	if v <= 60:
		return 0.0
	if v < 80:
		return lerpf(0.0, -triad_modifier_cap, float(v - 60) / 20.0)
	return -triad_modifier_cap


func apply_injury(injury_name: String) -> void:
	if injuries.size() >= max_injuries:
		return
	if injuries.has(injury_name):
		return
	injuries.append(injury_name)


func _sync_shaken_state() -> void:
	if stability <= 0 and not has_status("Shaken"):
		var shaken: Resource = load("res://scripts/resources/status_def.gd").new()
		shaken.status_name = "Shaken"
		shaken.duration = 999
		shaken.effect_type = "break"
		apply_status(shaken)
	elif stability > 0 and has_status("Shaken"):
		remove_status("Shaken")


func take_damage(amount: int) -> void:
	current_hp = max(current_hp - max(1, amount), 0)
	stability = max(stability - max(1, int(round(amount * 0.10))), 0)
	_sync_shaken_state()


func take_direct_damage(amount: int) -> void:
	current_hp = max(current_hp - max(1, amount), 0)


func restore_stability(amount: int) -> void:
	stability = min(stability + amount, 100)
	_sync_shaken_state()


func set_assignment_flag(building_id: String) -> void:
	if building_id == "Pressure":
		strain_flag = true
	elif building_id == "Comfort":
		friend_flag = true


func set_capture_method_flags(method: String) -> void:
	if method == "Overwhelm":
		strain_flag = true
	elif method == "Soothe":
		friend_flag = true


func serialize() -> Dictionary:
	var move_ids: Array[String] = []
	for move in moves:
		if move and move.move_id != "":
			move_ids.append(move.move_id)

	return {
		"name": nickname,
		"breed_id": breed.breed_id if breed else "",
		"form_id": form.form_id if form else "",
		"level": level,
		"xp": xp,
		"max_hp": max_hp,
		"power": power,
		"armor": armor,
		"speed": speed,
		"current_hp": current_hp,
		"stability": stability,
		"trauma": trauma,
		"bond": bond,
		"passive_id": passive_id,
		"moves": move_ids,
		"quirks": quirks.duplicate(),
		"injuries": injuries.duplicate(),
		"strain_flag": strain_flag,
		"friend_flag": friend_flag,
	}


func deserialize(data: Dictionary, content_registry: Node) -> void:
	nickname = String(data.get("name", nickname))
	breed = content_registry.call("get_breed", String(data.get("breed_id", "")))
	form = content_registry.call("get_form", String(data.get("breed_id", "")), String(data.get("form_id", "")))
	level = int(data.get("level", 0))
	xp = int(data.get("xp", 0))
	max_hp = int(data.get("max_hp", 100))
	power = int(data.get("power", 20))
	armor = int(data.get("armor", 10))
	speed = int(data.get("speed", 15))
	current_hp = int(data.get("current_hp", max_hp))
	stability = int(data.get("stability", 100))
	trauma = int(data.get("trauma", 0))
	bond = int(data.get("bond", 50))
	passive_id = String(data.get("passive_id", ""))
	quirks.clear()
	for entry in Array(data.get("quirks", [])):
		quirks.append(String(entry))
	injuries.clear()
	for entry in Array(data.get("injuries", [])):
		injuries.append(String(entry))
	strain_flag = bool(data.get("strain_flag", false))
	friend_flag = bool(data.get("friend_flag", false))
	moves.clear()
	for move_id in Array(data.get("moves", [])):
		var move = content_registry.call("get_move", String(move_id))
		if move:
			moves.append(move)
	if moves.is_empty():
		moves = _pick_moves()
	_sync_shaken_state()


func building_heal() -> void:
	current_hp = max_hp


func building_comfort() -> void:
	bond = clampi(bond + 10, 0, 100)
	friend_flag = true


func building_pressure() -> void:
	trauma = clampi(trauma + 10, 0, 100)
	strain_flag = true


func building_stability() -> void:
	restore_stability(15)


func gain_xp(amount: int, rng: RandomNumberGenerator) -> void:
	xp += amount
	while xp >= xp_to_next(level):
		xp -= xp_to_next(level)
		level += 1
		_apply_level_growth()
	if form and form.next_form and level >= 9:
		evolve(form.next_form)
	else:
		try_early_evolution(rng)


func xp_to_next(current_level: int) -> int:
	return 40 + (10 * current_level)


func _apply_level_growth() -> void:
	if not form:
		return
	max_hp += int(form.per_level_growth.get("hp", 0))
	power += int(form.per_level_growth.get("power", 0))
	armor += int(form.per_level_growth.get("armor", 0))
	speed += int(form.per_level_growth.get("speed", 0))
	current_hp = max_hp


func try_early_evolution(rng: RandomNumberGenerator) -> void:
	if not form or not form.next_form:
		return
	var strain_chance: float = 0.03 + (0.01 * level)
	var friend_chance: float = 0.01 + (0.006 * level)
	if strain_flag and trauma >= bond and rng.randf() < strain_chance:
		evolve(form.next_form)
		return
	if friend_flag and bond > trauma and rng.randf() < friend_chance:
		evolve(form.next_form)


func evolve(target_form: Resource) -> void:
	if not target_form:
		return
	form = target_form
	if breed and breed.is_legendary:
		if bond >= 70:
			legendary_state = "idyllic"
		elif trauma >= 70:
			legendary_state = "savage"
		else:
			legendary_state = "base"
	max_hp += int(form.evolution_bonus.get("hp", 0))
	power += int(form.evolution_bonus.get("power", 0))
	armor += int(form.evolution_bonus.get("armor", 0))
	speed += int(form.evolution_bonus.get("speed", 0))
	passive_id = form.passive_default
	if moves.size() == 0:
		moves = _pick_moves()
	current_hp = max_hp
	strain_flag = false
	friend_flag = false
