extends Node3D

@onready var title_label: Label = $CanvasLayer/Margin/VBox/Title
@onready var item_select: OptionButton = $CanvasLayer/Margin/VBox/ItemRow/ItemSelect
@onready var target_select: OptionButton = $CanvasLayer/Margin/VBox/ItemRow/TargetSelect
@onready var status_label: Label = $CanvasLayer/Margin/VBox/Status
@onready var overflow_row: HBoxContainer = $CanvasLayer/Margin/VBox/OverflowRow
@onready var overflow_choice: OptionButton = $CanvasLayer/Margin/VBox/OverflowRow/OverflowChoice
@onready var overflow_roster: OptionButton = $CanvasLayer/Margin/VBox/OverflowRow/OverflowRoster
@onready var overflow_party: OptionButton = $CanvasLayer/Margin/VBox/OverflowRow/OverflowParty

var node_type: String = "Combat"
var pending_result: Dictionary = {}
var battle_started: bool = false

@export var auto_run_on_entry: bool = true


func _ready() -> void:
	var campaign: Node = get_node("/root/CampaignManager")
	node_type = String(campaign.get_meta("pending_node_type", "Combat"))
	title_label.text = "Combat Node: %s" % node_type
	_setup_overflow_prompt()
	_refresh_item_ui()
	_refresh_targets()
	if auto_run_on_entry:
		call_deferred("_auto_start_battle")


func _auto_start_battle() -> void:
	if battle_started:
		return
	_on_RunBattle_pressed()


func _setup_overflow_prompt() -> void:
	overflow_choice.clear()
	for choice in ["Release", "Feed", "Decline"]:
		overflow_choice.add_item(choice)
	overflow_row.visible = false


func _refresh_item_ui() -> void:
	item_select.clear()
	for row in get_node("/root/InventoryManager").call("list_owned_items"):
		item_select.add_item("%s x%d" % [row.name, row.count])
		item_select.set_item_metadata(item_select.item_count - 1, row.item_id)


func _refresh_targets() -> void:
	target_select.clear()
	var party: Array = get_node("/root/CampaignManager").call("get_party")
	for i in party.size():
		target_select.add_item("%d) %s" % [i, party[i].nickname])


func _on_UseItem_pressed() -> void:
	if item_select.item_count == 0 or target_select.item_count == 0:
		return
	var item_id: String = String(item_select.get_item_metadata(item_select.selected))
	get_node("/root/CombatManager").call("queue_item_use", item_id, target_select.selected)
	status_label.text = "Queued item %s for next ally turn." % item_id


func _on_RunBattle_pressed() -> void:
	if battle_started:
		return
	battle_started = true
	var campaign: Node = get_node("/root/CampaignManager")
	var combat_manager: Node = get_node("/root/CombatManager")
	var biome_multiplier: float = get_node("/root/BiomeManager").call("enemy_multiplier", campaign.get("current_biome"))
	var result: Dictionary = combat_manager.call("start_expedition_battle", campaign.call("get_party"), node_type, biome_multiplier)
	pending_result = result
	if combat_manager.call("has_pending_legendary_overflow"):
		_show_overflow_prompt()
		status_label.text = "Legendary capture needs decision: Release / Feed / Decline"
		battle_started = false
		return
	_apply_post_battle_flow(result)


func _show_overflow_prompt() -> void:
	overflow_row.visible = true
	overflow_roster.clear()
	overflow_party.clear()
	var campaign: Node = get_node("/root/CampaignManager")
	for i in campaign.get("roster").size():
		var unit = campaign.get("roster")[i]
		overflow_roster.add_item("%d) %s" % [i, unit.nickname])
		overflow_roster.set_item_metadata(overflow_roster.item_count - 1, i)
	var party: Array = campaign.call("get_party")
	for i in party.size():
		overflow_party.add_item("%d) %s" % [i, party[i].nickname])
		overflow_party.set_item_metadata(overflow_party.item_count - 1, i)


func _on_ConfirmOverflow_pressed() -> void:
	if not overflow_row.visible:
		return
	var combat_manager: Node = get_node("/root/CombatManager")
	var choice: String = overflow_choice.get_item_text(overflow_choice.selected)
	var release_idx: int = -1
	var feed_idx: int = -1
	if overflow_roster.item_count > 0:
		release_idx = int(overflow_roster.get_item_metadata(overflow_roster.selected))
	if overflow_party.item_count > 0:
		feed_idx = int(overflow_party.get_item_metadata(overflow_party.selected))
	combat_manager.call("resolve_pending_legendary_overflow", choice, release_idx, feed_idx)
	overflow_row.visible = false
	_apply_post_battle_flow(pending_result)


func _on_CancelOverflow_pressed() -> void:
	if not overflow_row.visible:
		return
	get_node("/root/CombatManager").call("resolve_pending_legendary_overflow", "Decline", -1, -1)
	overflow_row.visible = false
	_apply_post_battle_flow(pending_result)


func _apply_post_battle_flow(result: Dictionary) -> void:
	var campaign: Node = get_node("/root/CampaignManager")
	var flow: Dictionary = campaign.call("apply_node_combat_result", bool(result.get("victory", false)), node_type)
	if node_type == "HeartPhase" and bool(result.get("victory", false)):
		var phase_result: Dictionary = campaign.call("on_heart_phase_defeated")
		if bool(phase_result.get("encounter_complete", false)):
			campaign.call("resolve_campaign_end", [])
			get_tree().change_scene_to_file("res://scenes/Ending.tscn")
			return
	if bool(flow.get("return_hub", false)):
		get_tree().change_scene_to_file("res://scenes/Hub.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/Expedition.tscn")
