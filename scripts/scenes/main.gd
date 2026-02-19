extends Control

@onready var starter_container: VBoxContainer = $Margin/VBox/StarterButtons
@onready var info_label: Label = $Margin/VBox/Info


func _ready() -> void:
	var save_manager: Node = get_node("/root/SaveManager")
	var campaign_manager: Node = get_node("/root/CampaignManager")
	var loaded: bool = save_manager.call("load_game")
	if loaded and campaign_manager.get("roster").size() > 0:
		go_hub()
		return
	info_label.text = "New Campaign: choose starter"
	_build_starter_buttons()


func _build_starter_buttons() -> void:
	for child in starter_container.get_children():
		child.queue_free()
	var content_registry: Node = get_node("/root/ContentRegistry")
	for starter_id in content_registry.call("starter_breed_ids"):
		var button := Button.new()
		button.text = starter_id.capitalize()
		button.pressed.connect(_on_pick_starter.bind(starter_id))
		starter_container.add_child(button)


func _on_pick_starter(starter_id: String) -> void:
	var save_manager: Node = get_node("/root/SaveManager")
	var campaign_manager: Node = get_node("/root/CampaignManager")
	save_manager.call("new_game")
	campaign_manager.call("start_new_campaign", starter_id)
	save_manager.call("save_game")
	go_hub()


func go_hub() -> void:
	get_tree().change_scene_to_file("res://scenes/Hub.tscn")
