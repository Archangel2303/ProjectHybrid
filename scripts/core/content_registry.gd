extends Node

const StatusDefScript = preload("res://scripts/resources/status_def.gd")
const MoveDefScript = preload("res://scripts/resources/move_def.gd")
const FormDefScript = preload("res://scripts/resources/form_def.gd")
const BreedDefScript = preload("res://scripts/resources/breed_def.gd")
const KeepsakeScript = preload("res://scripts/entities/keepsake_instance.gd")

var statuses: Dictionary = {}
var moves: Dictionary = {}
var breeds: Dictionary = {}


func _ready() -> void:
	_build_debug_content()


func _build_debug_content() -> void:
	statuses.clear()
	moves.clear()
	breeds.clear()

	_add_status("Scorched", 2, "dot")
	_add_status("Overgrown", 2, "speed_down")
	_add_status("Guarded", 2, "armor_up")
	_add_status("Soaked", 1, "next_hit_bonus", true)
	_add_status("Off-Balance", 1, "swap_row")
	_add_status("Dread", 2, "action_fail")
	_add_status("Shaken", 999, "break")

	_add_move("strike", "Strike", "True", 50)
	_add_move("scorch_strike", "Scorch Strike", "Scorch", 45)
	_add_move("tide_strike", "Tide Strike", "Tide", 45)
	_add_move("growth_strike", "Growth Strike", "Overgrowth", 45)
	_add_move("void_strike", "Void Strike", "Void", 42)
	_add_move("burn_lash", "Burn Lash", "Scorch", 40, "Scorched", 0.5)
	_add_move("tidal_setup", "Tidal Setup", "Tide", 0, "Soaked", 1.0, false, "base", true)
	_add_move("root_bind", "Root Bind", "Overgrowth", 0, "Overgrown", 1.0, false, "base", true)
	_add_move("grave_howl", "Grave Howl", "Void", 0, "Dread", 1.0, false, "base", true)

	var ember_form = _make_form("base", ["Scorch"], ["scorch_strike", "burn_lash", "strike"])
	var tide_form = _make_form("base", ["Tide"], ["tide_strike", "tidal_setup", "strike"])
	var grove_form = _make_form("base", ["Overgrowth"], ["growth_strike", "root_bind", "strike"])
	var dusk_form = _make_form("base", ["Void"], ["void_strike", "grave_howl", "strike"])

	_add_breed("emberkin", false, ember_form, "scorch_strike")
	_add_breed("tideling", false, tide_form, "tide_strike")
	_add_breed("grovewisp", false, grove_form, "growth_strike")
	_add_breed("duskmaw", false, dusk_form, "void_strike")


func _add_status(status_name: String, duration: int, effect_type: String, consumed_on_hit: bool = false) -> void:
	var status = StatusDefScript.new()
	status.status_name = status_name
	status.duration = duration
	status.effect_type = effect_type
	status.consumed_on_hit = consumed_on_hit
	statuses[status_name] = status


func _add_move(
	move_id: String,
	move_name: String,
	type_name: String,
	power: int,
	status_name: String = "",
	status_chance: float = 0.0,
	is_signature: bool = false,
	signature_variant: String = "base",
	utility_only: bool = false
) -> void:
	var move = MoveDefScript.new()
	move.move_id = move_id
	move.move_name = move_name
	move.type = type_name
	move.power = power
	move.applies_status = statuses.get(status_name)
	move.status_chance = status_chance
	move.is_signature = is_signature
	move.signature_variant = signature_variant
	move.utility_only = utility_only
	moves[move_id] = move


func _make_form(form_id: String, types: Array[String], move_ids: Array[String]) -> Resource:
	var form = FormDefScript.new()
	form.form_id = form_id
	form.types = types
	form.per_level_growth = {"hp": 6, "power": 2, "armor": 2, "speed": 1}
	form.evolution_bonus = {"hp": 12, "power": 4, "armor": 3, "speed": 2}
	form.passive_default = "steady"
	for move_id in move_ids:
		if moves.has(move_id):
			form.move_pool.append(moves[move_id])
	return form


func _add_breed(breed_id: String, is_legendary: bool, form: Resource, signature_move_id: String) -> void:
	var breed = BreedDefScript.new()
	breed.breed_id = breed_id
	breed.is_legendary = is_legendary
	var forms: Array[Resource] = []
	forms.append(form)
	breed.forms = forms
	breed.signature_move = moves.get(signature_move_id)
	breeds[breed_id] = breed


func get_breed(breed_id: String) -> Resource:
	return breeds.get(breed_id)


func get_form(breed_id: String, form_id: String) -> Resource:
	var breed = get_breed(breed_id)
	if not breed:
		return null
	for form in breed.forms:
		if form.form_id == form_id:
			return form
	if breed.forms.size() > 0:
		return breed.forms[0]
	return null


func get_move(move_id: String) -> Resource:
	return moves.get(move_id)


func get_move_pool_for_keepsake(keepsake) -> Array:
	if keepsake and keepsake.form:
		return keepsake.form.move_pool
	return []


func create_keepsake(breed_id: String, level: int, nickname: String = ""):
	var breed = get_breed(breed_id)
	if not breed:
		return null
	var form = breed.forms[0] if breed.forms.size() > 0 else null
	var keepsake = KeepsakeScript.new()
	keepsake.initialize(breed, form, level, nickname)
	return keepsake


func starter_breed_ids() -> Array[String]:
	return ["emberkin", "tideling", "grovewisp"]


func recruit_pool_for_biome(_biome_id: String) -> Array[String]:
	return ["emberkin", "tideling", "grovewisp", "duskmaw"]
