extends Node3D

@onready var hud: Control = $CanvasLayer/UI_BattleHUD
@onready var scene_flow: CanvasLayer = $SceneFlow
@onready var debug_overlay: CanvasLayer = $WorldDebugOverlay

var node_type: String = "Combat"
var battle_context: Dictionary = {}
var token_map: Dictionary = {}
var result_payload: Dictionary = {}
var battle_started: bool = false


func _ready() -> void:
	battle_context = Dictionary(CampaignManager.get_meta("world_battle_context", {"node_type": "Combat", "source": "clearing"}))
	node_type = String(battle_context.get("node_type", "Combat"))
	_connect_hud()
	_connect_combat_signals()
	_setup_arena_tokens()
	var names: Array[String] = []
	var party: Array = CampaignManager.call("get_party")
	if not party.is_empty():
		for move in party[0].moves:
			names.append(move.move_name)
	hud.call("set_move_names", names)
	hud.call("set_status", "Select Move 1/2/3 to begin battle.")


func _connect_hud() -> void:
	hud.connect("item_used", _on_item_used)
	hud.connect("retreat_requested", _on_retreat_requested)
	hud.connect("swap_row_requested", _on_swap_row_requested)
	hud.connect("move_selected", _on_move_selected)


func _connect_combat_signals() -> void:
	if CombatManager.has_signal("turn_started"):
		CombatManager.connect("turn_started", _on_turn_started)
	if CombatManager.has_signal("move_executed"):
		CombatManager.connect("move_executed", _on_move_executed)
	if CombatManager.has_signal("status_applied"):
		CombatManager.connect("status_applied", _on_status_applied)
	if CombatManager.has_signal("unit_died"):
		CombatManager.connect("unit_died", _on_unit_died)


func _setup_arena_tokens() -> void:
	var party: Array = CampaignManager.call("get_party")
	var enemies: Array = []
	for i in party.size():
		var slot: Node3D = Node3D.new()
		slot.position = Vector3(-4 + i * 2, 0, 2 + i * 0.5)
		var mesh: MeshInstance3D = MeshInstance3D.new()
		mesh.mesh = CapsuleMesh.new()
		mesh.position.y = 1.0
		mesh.rotation_degrees.y = -25
		mesh.material_override = _mat_for_unit(Color(0.2 + i * 0.2, 0.8, 1.0))
		slot.add_child(mesh)
		$Arena/Allies.add_child(slot)
		token_map[party[i]] = slot
	for i in 3:
		var slot_e: Node3D = Node3D.new()
		slot_e.position = Vector3(3 + i * 1.8, 0, -2 - i * 0.3)
		var cube: MeshInstance3D = MeshInstance3D.new()
		cube.mesh = BoxMesh.new()
		cube.position.y = 0.8
		cube.material_override = _mat_for_unit(Color(1.0, 0.4 + i * 0.15, 0.25))
		slot_e.add_child(cube)
		$Arena/Enemies.add_child(slot_e)
		enemies.append(slot_e)
	hud.call("populate_inventory", InventoryManager.call("list_owned_items"))
	hud.call("populate_targets", party)
	hud.call("set_status", "Battle started: %s" % node_type)


func _mat_for_unit(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


func _start_battle() -> void:
	if battle_started:
		return
	battle_started = true
	var biome_mult: float = BiomeManager.call("enemy_multiplier", CampaignManager.current_biome)
	var enemy_count_override: int = int(battle_context.get("enemy_count_override", -1))
	result_payload = CombatManager.call("start_expedition_battle", CampaignManager.call("get_party"), node_type, biome_mult, enemy_count_override)
	hud.call("set_team_panels", CombatManager.allies, CombatManager.enemies)
	if CombatManager.call("has_pending_legendary_overflow"):
		CombatManager.call("resolve_pending_legendary_overflow", "Decline", -1, -1)
	CampaignManager.set_meta("world_battle_result", {"context": battle_context, "result": result_payload})
	var expedition_scene: PackedScene = load("res://scenes/ExpeditionWorld.tscn")
	scene_flow.call("transition_to", expedition_scene)


func _physics_process(_delta: float) -> void:
	var lines: Array[String] = [
		"Battle Node: %s" % node_type,
		"Biome: %s Lv %d" % [CampaignManager.current_biome, BiomeManager.call("get_biome_level", CampaignManager.current_biome)],
		"Resonance: %d" % ResonanceManager.resonance,
	]
	debug_overlay.call("set_lines", lines)


func _on_item_used(item_id: String, target_index: int) -> void:
	CombatManager.call("queue_item_use", item_id, target_index)
	hud.call("set_status", "Queued item: %s" % item_id)


func _on_retreat_requested() -> void:
	CampaignManager.call("retreat_expedition")
	var hub_scene: PackedScene = load("res://scenes/HubWorld.tscn")
	scene_flow.call("transition_to", hub_scene)


func _on_swap_row_requested() -> void:
	var party: Array = CampaignManager.call("get_party")
	if party.is_empty():
		return
	party[0].row = 1 - int(party[0].row)
	hud.call("set_status", "Swapped lead row.")


func _on_move_selected(_move_index: int) -> void:
	if battle_started:
		return
	CombatManager.call("set_player_move_preference", _move_index)
	hud.call("set_status", "Selected move slot %d. Resolving battle..." % (_move_index + 1))
	_start_battle()


func _on_turn_started(_unit) -> void:
	pass


func _on_move_executed(attacker, _move, _targets, _damage) -> void:
	if not token_map.has(attacker):
		return
	var token: Node3D = token_map[attacker]
	var start_pos: Vector3 = token.position
	var tween: Tween = create_tween()
	tween.tween_property(token, "position", start_pos + Vector3(0.4, 0, -0.25), 0.12)
	tween.tween_property(token, "position", start_pos, 0.12)


func _on_status_applied(_target, _status) -> void:
	pass


func _on_unit_died(unit) -> void:
	if not token_map.has(unit):
		return
	var token: Node3D = token_map[unit]
	var tween: Tween = create_tween()
	tween.tween_property(token, "rotation_degrees:x", 85.0, 0.2)
	tween.tween_property(token, "position:y", -0.4, 0.2)
