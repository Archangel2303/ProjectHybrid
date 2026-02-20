extends Control

@onready var starter_container: VBoxContainer = $Margin/VBox/StarterButtons
@onready var info_label: Label = $Margin/VBox/Info


func _ready() -> void:
	info_label.text = "Choose starter for slot %d" % SaveManager.selected_slot
	_build_starter_buttons()


func _build_starter_buttons() -> void:
	for child in starter_container.get_children():
		child.queue_free()
	for starter_id in ContentRegistry.starter_breed_ids():
		var button := Button.new()
		button.text = starter_id.capitalize()
		button.pressed.connect(_on_pick_starter.bind(starter_id))
		starter_container.add_child(button)


func _on_pick_starter(starter_id: String) -> void:
	SaveManager.new_game()
	CampaignManager.start_new_campaign(starter_id)
	SaveManager.save_game()
	get_tree().change_scene_to_file("res://scenes/HubWorld.tscn")


func _on_Back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
