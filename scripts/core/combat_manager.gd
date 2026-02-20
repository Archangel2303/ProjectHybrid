extends Node

signal battle_finished(victory: bool)
signal battle_resolved(result: Dictionary)
signal turn_started(unit)
signal move_executed(attacker, move, targets, damage)
signal status_applied(target, status)
signal unit_died(unit)
signal battle_end(result: Dictionary)

const MoveDefScript = preload("res://scripts/resources/move_def.gd")
const FormDefScript = preload("res://scripts/resources/form_def.gd")
const BreedDefScript = preload("res://scripts/resources/breed_def.gd")
const KeepsakeScript = preload("res://scripts/entities/keepsake_instance.gd")

var allies: Array = []
var enemies: Array = []
var turn_queue: Array = []
var player_roster: Array = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var combat_paused: bool = false
var pending_item_action: Dictionary = {}
var current_node_type: String = "Combat"
var pending_legendary_overflow: Dictionary = {}
var player_move_preference_index: int = -1

@export var auto_attempt_capture_on_legendary_defeat: bool = true
@export_enum("Soothe", "Restrain", "Overwhelm") var debug_capture_method: String = "Restrain"
@export_enum("Release", "Feed", "Decline") var debug_legendary_overflow_choice: String = "Decline"
@export var debug_release_roster_index: int = 0
@export var debug_feed_party_index: int = 0
@export var debug_spawn_legendary_enemy: bool = true
@export var use_ui_legendary_overflow_prompt: bool = true

@export var signature_idyllic_power_mult: float = 0.90
@export var signature_idyllic_status_mult: float = 1.25
@export var signature_savage_power_mult: float = 1.25
@export var signature_savage_status_mult: float = 0.90


func _ready() -> void:
	rng.randomize()


func start_debug_battle() -> void:
	_setup_debug_battle()
	var victory: bool = _run_battle_loop()
	battle_finished.emit(victory)
	battle_resolved.emit({"victory": victory, "node_type": "Debug"})


func queue_item_use(item_id: String, target_index: int) -> void:
	pending_item_action = {
		"item_id": item_id,
		"target_index": target_index,
	}


func set_player_move_preference(move_index: int) -> void:
	player_move_preference_index = move_index


func clear_player_move_preference() -> void:
	player_move_preference_index = -1


func start_expedition_battle(party: Array, node_type: String, biome_multiplier: float, enemy_count_override: int = -1) -> Dictionary:
	pending_legendary_overflow.clear()
	_setup_expedition_battle(party, node_type, biome_multiplier, enemy_count_override)
	var victory: bool = _run_battle_loop()
	clear_player_move_preference()
	var defeated_allies: int = 0
	for ally in allies:
		if not ally.is_alive():
			defeated_allies += 1
	var result: Dictionary = {
		"victory": victory,
		"node_type": node_type,
		"defeated_allies": defeated_allies,
		"allies_alive": _team_has_alive(allies),
	}
	battle_finished.emit(victory)
	battle_resolved.emit(result)
	return result


func _setup_expedition_battle(party: Array, node_type: String, biome_multiplier: float, enemy_count_override: int = -1) -> void:
	set_meta("turn_manager", get_node("/root/TurnManager"))
	set_meta("status_system", get_node("/root/StatusSystem"))
	current_node_type = node_type
	allies = party
	player_roster = get_node("/root/CampaignManager").get("roster")
	enemies.clear()
	turn_queue.clear()

	var content_registry: Node = get_node("/root/ContentRegistry")
	var base_pool: Array[String] = content_registry.call("recruit_pool_for_biome", get_node("/root/CampaignManager").get("current_biome"))
	var enemy_count: int = 1 if node_type == "Legendary" else 3
	if enemy_count_override >= 1 and node_type != "Legendary":
		enemy_count = enemy_count_override
	for i in enemy_count:
		var breed_id: String = base_pool[rng.randi_range(0, base_pool.size() - 1)]
		var enemy = content_registry.call("create_keepsake", breed_id, 0, "%s Enemy %d" % [node_type, i + 1])
		enemy.row = i % 2
		_apply_enemy_scaling(enemy, node_type, biome_multiplier)
		enemies.append(enemy)
	if node_type == "Legendary" and enemies.size() > 0:
		enemies[0].breed.is_legendary = true


func _setup_debug_battle() -> void:
	var turn_manager: Node = get_node("/root/TurnManager")
	var status_system: Node = get_node("/root/StatusSystem")
	set_meta("turn_manager", turn_manager)
	set_meta("status_system", status_system)
	allies.clear()
	enemies.clear()

	var strike = MoveDefScript.new()
	strike.move_name = "Strike"
	strike.type = "True"
	strike.power = 50

	var burn_lash = MoveDefScript.new()
	burn_lash.move_name = "Burn Lash"
	burn_lash.type = "Scorch"
	burn_lash.power = 40
	burn_lash.applies_status = status_system.call("get_status", "Scorched")
	burn_lash.status_chance = 0.50

	var tidal_setup = MoveDefScript.new()
	tidal_setup.move_name = "Tidal Setup"
	tidal_setup.type = "Tide"
	tidal_setup.power = 0
	tidal_setup.applies_status = status_system.call("get_status", "Soaked")
	tidal_setup.status_chance = 1.0
	tidal_setup.utility_only = true

	var dummy_form = FormDefScript.new()
	dummy_form.form_id = "dummy_form"
	dummy_form.types = ["Tide"]
	dummy_form.per_level_growth = {"hp": 6, "power": 2, "armor": 2, "speed": 1}
	dummy_form.evolution_bonus = {"hp": 15, "power": 4, "armor": 4, "speed": 2}
	dummy_form.move_pool = [strike, burn_lash, tidal_setup]
	dummy_form.passive_default = "steady"

	var dummy_breed = BreedDefScript.new()
	dummy_breed.is_legendary = false
	dummy_breed.signature_move = strike
	dummy_breed.forms = [dummy_form]

	for i in 3:
		var ally = KeepsakeScript.new()
		ally.initialize(dummy_breed, dummy_form, 0, "Ally %d" % (i + 1))
		ally.row = i % 2
		allies.append(ally)
	player_roster = allies.duplicate()

	for i in 3:
		var enemy = KeepsakeScript.new()
		enemy.initialize(dummy_breed, dummy_form, 0, "Enemy %d" % (i + 1))
		enemy.row = i % 2
		if debug_spawn_legendary_enemy and i == 2:
			enemy.breed.is_legendary = true
			strike.is_signature = true
			enemy.form.form_id = "base"
		enemies.append(enemy)

	print("[Combat] Debug battle initialized: 3v3.")


func _run_battle_loop() -> bool:
	var round_index: int = 1
	var turn_safety: int = 0
	while _team_has_alive(allies) and _team_has_alive(enemies):
		if turn_queue.is_empty():
			turn_queue = get_meta("turn_manager").call("build_queue", allies, enemies)
			print("[Combat] Round %d queue rebuilt." % round_index)
			round_index += 1
		if turn_queue.is_empty():
			break

		var actor = turn_queue.pop_front()
		if not actor.is_alive():
			continue

		emit_signal("turn_started", actor)

		if not actor.can_act(rng):
			print("[Combat] %s failed action due to status." % actor.nickname)
			actor.tick_status_end_turn()
			continue

		if allies.has(actor) and _consume_pending_item_action(actor):
			actor.tick_status_end_turn()
			continue

		var autonomy_turn: bool = actor.consume_autonomy_turn()
		var target_pool: Array = []
		if autonomy_turn:
			target_pool = _autonomy_target_pool(actor)
			print("[Combat] %s entered Break autonomy turn." % actor.nickname)
		else:
			target_pool = enemies if allies.has(actor) else allies
		var target = _pick_target(target_pool)
		if not target:
			break

		var move = _pick_move(actor)
		var exec_move = _mutate_signature_move(actor, move)
		if exec_move.power > 0:
			var result: Dictionary = get_node("/root/DamageSystem").call("resolve_damage", actor, target, exec_move)
			print("[Combat] %s used %s on %s for %d damage." % [actor.nickname, exec_move.move_name, target.nickname, result.damage])
			emit_signal("move_executed", actor, exec_move, [target], int(result.damage))
		else:
			print("[Combat] %s used %s (utility)." % [actor.nickname, exec_move.move_name])
			emit_signal("move_executed", actor, exec_move, [target], 0)

		if exec_move.applies_status:
			var applied: bool = get_meta("status_system").call("apply_move_status", target, exec_move, rng)
			if applied:
				print("[Combat] %s afflicted %s with %s." % [actor.nickname, target.nickname, exec_move.applies_status.status_name])
				emit_signal("status_applied", target, exec_move.applies_status)

		if not target.is_alive():
			print("[Combat] %s was defeated." % target.nickname)
			emit_signal("unit_died", target)
			if enemies.has(target) and target.breed and target.breed.is_legendary:
				_handle_legendary_defeat_capture(target)

		actor.tick_status_end_turn()
		turn_safety += 1
		if turn_safety > 200:
			push_warning("[Combat] Battle safety break triggered.")
			break

	var victory: bool = _team_has_alive(allies) and not _team_has_alive(enemies)
	_grant_end_battle_xp(victory)
	print("[Combat] Battle complete. Victory: %s" % str(victory))
	emit_signal("battle_end", {"victory": victory, "node_type": current_node_type})
	return victory


func _consume_pending_item_action(actor) -> bool:
	if pending_item_action.is_empty():
		return false
	var target_index: int = int(pending_item_action.get("target_index", -1))
	if target_index < 0 or target_index >= allies.size():
		pending_item_action.clear()
		return false
	var target = allies[target_index]
	if not target or not target.is_alive():
		pending_item_action.clear()
		return false
	var item_id: String = String(pending_item_action.get("item_id", ""))
	var used: bool = get_node("/root/InventoryManager").call("apply_item_to_target", item_id, target)
	if used:
		print("[Combat] %s used item %s on %s." % [actor.nickname, item_id, target.nickname])
	pending_item_action.clear()
	return used


func _apply_enemy_scaling(enemy, node_type: String, biome_multiplier: float) -> void:
	if not enemy:
		return
	var mult: float = biome_multiplier
	if node_type == "Elite":
		mult *= 1.20
	if node_type == "Legendary" or node_type == "HeartPhase":
		mult *= 1.35
		enemy.breed.is_legendary = true
		if enemy.moves.size() > 0:
			enemy.moves[0].is_signature = true
	enemy.max_hp = int(round(enemy.max_hp * mult))
	enemy.power = int(round(enemy.power * mult))
	enemy.armor = int(round(enemy.armor * mult))
	enemy.speed = int(round(enemy.speed * mult))
	enemy.current_hp = enemy.max_hp


func _pick_move(actor):
	if actor.moves.is_empty():
		var fallback = MoveDefScript.new()
		fallback.move_name = "Fallback"
		fallback.type = "True"
		fallback.power = 10
		return fallback
	if allies.has(actor) and player_move_preference_index >= 0 and player_move_preference_index < actor.moves.size():
		return actor.moves[player_move_preference_index]
	return actor.moves[rng.randi_range(0, actor.moves.size() - 1)]


func _mutate_signature_move(actor, move):
	if not move.is_signature:
		return move
	if not actor.breed or not actor.breed.is_legendary:
		return move

	var form_id: String = "base"
	if actor.form and actor.form.form_id != "":
		form_id = actor.form.form_id

	var mutated = MoveDefScript.new()
	mutated.move_name = move.move_name
	mutated.type = move.type
	mutated.power = move.power
	mutated.applies_status = move.applies_status
	mutated.status_chance = move.status_chance
	mutated.is_signature = move.is_signature
	mutated.signature_variant = move.signature_variant
	mutated.utility_only = move.utility_only

	if form_id == "idyllic":
		mutated.power = int(round(mutated.power * signature_idyllic_power_mult))
		mutated.status_chance = clampf(mutated.status_chance * signature_idyllic_status_mult, 0.0, 1.0)
	elif form_id == "savage":
		mutated.power = int(round(mutated.power * signature_savage_power_mult))
		mutated.status_chance = clampf(mutated.status_chance * signature_savage_status_mult, 0.0, 1.0)

	return mutated


func _autonomy_target_pool(actor) -> Array:
	var pool: Array = []
	for unit in allies:
		if unit != actor and unit.is_alive():
			pool.append(unit)
	for unit in enemies:
		if unit != actor and unit.is_alive():
			pool.append(unit)
	return pool


func _pick_target(target_pool: Array):
	var alive: Array = []
	for unit in target_pool:
		if unit.is_alive():
			alive.append(unit)
	if alive.is_empty():
		return null
	return alive[rng.randi_range(0, alive.size() - 1)]


func _team_has_alive(team: Array) -> bool:
	for unit in team:
		if unit.is_alive():
			return true
	return false


func _grant_end_battle_xp(victory: bool) -> void:
	if not victory:
		return
	var reward: int = 20
	for enemy in enemies:
		if enemy.breed and enemy.breed.is_legendary:
			reward = max(reward, 50)
	for ally in allies:
		if ally.is_alive():
			ally.gain_xp(reward, rng)


func _handle_legendary_defeat_capture(target) -> void:
	var biome_manager: Node = get_node("/root/BiomeManager")
	biome_manager.call("set_legendary_defeated", get_node("/root/CampaignManager").get("current_biome"), true)

	if not auto_attempt_capture_on_legendary_defeat:
		return

	var capture_result: Dictionary = get_node("/root/CaptureSystem").call(
		"attempt_capture",
		target,
		debug_capture_method,
		rng,
		player_roster.size(),
		debug_legendary_overflow_choice
	)

	if capture_result.get("captured", false):
		target.set_capture_method_flags(debug_capture_method)
		player_roster.append(target)
		biome_manager.call("set_legendary_captured", get_node("/root/CampaignManager").get("current_biome"), true)
		print("[Combat] Legendary captured.")
		return

	if capture_result.get("requires_overflow_prompt", false):
		if use_ui_legendary_overflow_prompt:
			pending_legendary_overflow = {
				"target": target,
				"capture_method": debug_capture_method,
				"biome": get_node("/root/CampaignManager").get("current_biome"),
			}
			print("[Combat] Legendary capture overflow prompt queued for UI.")
			return
		_resolve_legendary_overflow_internal(
			target,
			debug_capture_method,
			debug_legendary_overflow_choice,
			debug_release_roster_index,
			debug_feed_party_index
		)


func has_pending_legendary_overflow() -> bool:
	return not pending_legendary_overflow.is_empty()


func get_pending_legendary_overflow() -> Dictionary:
	if pending_legendary_overflow.is_empty():
		return {}
	var alive_allies: Array = []
	for i in allies.size():
		if allies[i].is_alive():
			alive_allies.append(i)
	return {
		"has_pending": true,
		"roster_size": player_roster.size(),
		"alive_party_indices": alive_allies,
	}


func resolve_pending_legendary_overflow(choice: String, release_roster_index: int = -1, feed_party_index: int = -1) -> Dictionary:
	if pending_legendary_overflow.is_empty():
		return {"ok": false, "reason": "no_pending"}
	var target = pending_legendary_overflow.get("target")
	var capture_method: String = String(pending_legendary_overflow.get("capture_method", "Restrain"))
	_resolve_legendary_overflow_internal(target, capture_method, choice, release_roster_index, feed_party_index)
	pending_legendary_overflow.clear()
	return {"ok": true}


func _resolve_legendary_overflow_internal(target, capture_method: String, choice: String, release_roster_index: int, feed_party_index: int) -> void:
	var biome_manager: Node = get_node("/root/BiomeManager")
	var biome_name: String = get_node("/root/CampaignManager").get("current_biome")
	var overflow: Dictionary = get_node("/root/CaptureSystem").call("resolve_legendary_overflow", choice)

	if choice == "Release" and player_roster.size() > 0:
		var roster_idx: int = clampi(release_roster_index if release_roster_index >= 0 else debug_release_roster_index, 0, player_roster.size() - 1)
		player_roster.remove_at(roster_idx)
	if choice == "Feed":
		var alive_allies: Array = []
		for ally in allies:
			if ally.is_alive():
				alive_allies.append(ally)
		if alive_allies.size() > 0:
			var ally_idx: int = clampi(feed_party_index if feed_party_index >= 0 else debug_feed_party_index, 0, alive_allies.size() - 1)
			alive_allies[ally_idx].take_direct_damage(alive_allies[ally_idx].current_hp)

	_add_resonance(int(overflow.get("resonance_delta", 0)))
	if overflow.get("capture_finalized", false):
		target.set_capture_method_flags(capture_method)
		player_roster.append(target)
		biome_manager.call("set_legendary_captured", biome_name, true)
	if overflow.get("legendary_escaped", false):
		biome_manager.call("set_legendary_escaped", biome_name, true)


func _add_resonance(delta: int) -> void:
	if delta == 0:
		return
	var resonance_manager: Node = get_node("/root/ResonanceManager")
	var current: int = int(resonance_manager.get("resonance"))
	resonance_manager.set("resonance", current + delta)
