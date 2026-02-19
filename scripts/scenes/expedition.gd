extends Control

@onready var header: Label = $Margin/VBox/Header
@onready var node_list: ItemList = $Margin/VBox/NodeList
@onready var status_label: Label = $Margin/VBox/Status


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	var campaign: Node = get_node("/root/CampaignManager")
	var expedition_state: Dictionary = campaign.get("current_expedition")
	if expedition_state.is_empty():
		status_label.text = "No active expedition."
		return
	header.text = "Expedition: %s (Lv %d)" % [expedition_state.get("biome", "?"), expedition_state.get("biome_level", 1)]
	node_list.clear()
	var nodes: Array = expedition_state.get("nodes", [])
	var idx: int = int(expedition_state.get("index", 0))
	for i in nodes.size():
		var prefix: String = "->" if i == idx else "  "
		node_list.add_item("%s [%s] %s" % [prefix, nodes[i].type, nodes[i].label])
	status_label.text = "Run loot: Gold %d | Items %s" % [expedition_state.get("run_stash_gold", 0), str(expedition_state.get("run_stash_items", {}))]


func _on_ResolveNode_pressed() -> void:
	var campaign: Node = get_node("/root/CampaignManager")
	var node: Dictionary = campaign.call("get_current_expedition_node")
	if node.is_empty():
		status_label.text = "Expedition complete. Returning hub."
		get_tree().change_scene_to_file("res://scenes/Hub.tscn")
		return
	var node_type: String = String(node.get("type", "Combat"))
	if node_type == "Event":
		status_label.text = "Choose event option below."
		return
	campaign.set_meta("pending_node_type", node_type)
	get_tree().change_scene_to_file("res://scenes/Combat.tscn")


func _on_EventCompassion_pressed() -> void:
	var campaign: Node = get_node("/root/CampaignManager")
	var result: Dictionary = campaign.call("apply_event_choice", "Compassion")
	status_label.text = "Event resolved: %s" % result.get("moral", "Neutral")
	_if_finished_go_hub()
	_refresh()


func _on_EventNeutral_pressed() -> void:
	var campaign: Node = get_node("/root/CampaignManager")
	var result: Dictionary = campaign.call("apply_event_choice", "Neutral")
	status_label.text = "Event resolved: %s" % result.get("moral", "Neutral")
	_if_finished_go_hub()
	_refresh()


func _on_EventExploitative_pressed() -> void:
	var campaign: Node = get_node("/root/CampaignManager")
	var result: Dictionary = campaign.call("apply_event_choice", "Exploitative")
	status_label.text = "Event resolved: %s" % result.get("moral", "Neutral")
	_if_finished_go_hub()
	_refresh()


func _if_finished_go_hub() -> void:
	var campaign: Node = get_node("/root/CampaignManager")
	if campaign.call("current_expedition_completed"):
		campaign.call("complete_expedition", false)
		get_tree().change_scene_to_file("res://scenes/Hub.tscn")


func _on_Retreat_pressed() -> void:
	get_node("/root/CampaignManager").call("retreat_expedition")
	get_tree().change_scene_to_file("res://scenes/Hub.tscn")
