extends Node3D

@export var interact_hint_text: String = "Press E to interact"

@onready var player: CharacterBody3D = $Player
@onready var followers: Node3D = $Followers
@onready var building_menu: Control = $CanvasLayer/UI_BuildingMenu
@onready var scene_flow: CanvasLayer = $SceneFlow
@onready var debug_overlay: CanvasLayer = $WorldDebugOverlay
@onready var interact_hint: Label = $CanvasLayer/InteractHint

var current_interactable: Node = null


func _ready() -> void:
	player.add_to_group("player")
	player.connect("interact_pressed", _on_player_interact_pressed)
	player.connect("interact_target_changed", _on_interact_target_changed)
	for area in get_tree().get_nodes_in_group("building_interactable"):
		area.connect("interaction_requested", _on_building_interaction_requested)
		area.connect("player_entered", _on_building_player_entered)
	if building_menu.has_signal("closed"):
		building_menu.connect("closed", _on_menu_closed)
	if building_menu.has_signal("expedition_started"):
		building_menu.connect("expedition_started", _on_expedition_started)
	followers.call("rebuild_from_party", CampaignManager.call("get_party"))
	interact_hint.visible = false


func _physics_process(delta: float) -> void:
	followers.call("update_positions", player.global_position, player.global_transform.basis, delta)
	_refresh_debug_overlay()


func _on_player_interact_pressed() -> void:
	if current_interactable and current_interactable.has_method("request_interaction"):
		current_interactable.call("request_interaction")


func _on_interact_target_changed(target: Node) -> void:
	current_interactable = null
	if target == null:
		interact_hint.visible = false
		return
	var parent: Node = target.get_parent()
	if target.is_in_group("building_interactable"):
		current_interactable = target
	elif parent and parent.is_in_group("building_interactable"):
		current_interactable = parent
	interact_hint.visible = current_interactable != null
	if interact_hint.visible:
		interact_hint.text = "%s (%s)" % [interact_hint_text, current_interactable.get("building_id")]


func _on_building_interaction_requested(building_id: String) -> void:
	player.call("set_movement_enabled", false)
	building_menu.call("open_for_building", building_id)


func _on_building_player_entered(building_id: String) -> void:
	if building_menu.visible:
		return
	_on_building_interaction_requested(building_id)


func _on_menu_closed() -> void:
	player.call("set_movement_enabled", true)
	player.global_position += player.global_transform.basis.z * 1.5
	SaveManager.call("save_game")


func _on_expedition_started() -> void:
	var next_scene: PackedScene = load("res://scenes/ExpeditionWorld.tscn")
	scene_flow.call("transition_to", next_scene)


func _refresh_debug_overlay() -> void:
	var expedition_state: Dictionary = CampaignManager.current_expedition
	var party_lines: Array[String] = []
	for unit in CampaignManager.call("get_party"):
		party_lines.append("%s HP %d/%d STB %d TRM %d" % [unit.nickname, unit.current_hp, unit.max_hp, unit.stability, unit.trauma])
	debug_overlay.call("set_lines", [
		"Biome: %s" % CampaignManager.current_biome,
		"Biome Level: %d" % BiomeManager.call("get_biome_level", CampaignManager.current_biome),
		"Week: %d" % CampaignManager.week_count,
		"Resonance: %d" % ResonanceManager.resonance,
		"Expedition Active: %s" % str(not expedition_state.is_empty()),
		"Party:",
		"  %s" % " | ".join(party_lines),
	])
