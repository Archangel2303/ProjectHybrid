extends Control

@onready var status_label: Label = $Margin/VBox/Status
@onready var settings_panel: VBoxContainer = $Margin/VBox/SettingsPanel
@onready var fullscreen_toggle: CheckBox = $Margin/VBox/SettingsPanel/Fullscreen
@onready var volume_slider: HSlider = $Margin/VBox/SettingsPanel/Volume
@onready var collection_panel: VBoxContainer = $Margin/VBox/CollectionPanel
@onready var collection_list: ItemList = $Margin/VBox/CollectionPanel/CollectionList


func _ready() -> void:
	settings_panel.visible = false
	collection_panel.visible = false
	fullscreen_toggle.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	var db: float = AudioServer.get_bus_volume_db(0)
	volume_slider.value = 0.5 if db <= -40.0 else clampf(db_to_linear(db), 0.0, 1.0)
	status_label.text = "Slot %d selected." % SaveManager.selected_slot


func _on_Continue_pressed() -> void:
	if not SaveManager.slot_exists(SaveManager.selected_slot):
		status_label.text = "No save in slot %d." % SaveManager.selected_slot
		return
	if not SaveManager.load_game(SaveManager.selected_slot):
		status_label.text = "Failed to load slot %d." % SaveManager.selected_slot
		return
	if CampaignManager.roster.size() == 0:
		status_label.text = "Slot has no active campaign. Choose New Game."
		return
	get_tree().change_scene_to_file("res://scenes/HubWorld.tscn")


func _on_NewGame_pressed() -> void:
	SaveManager.new_game()
	get_tree().change_scene_to_file("res://scenes/NewGame.tscn")


func _on_Settings_pressed() -> void:
	settings_panel.visible = not settings_panel.visible
	collection_panel.visible = false


func _on_Collection_pressed() -> void:
	collection_panel.visible = not collection_panel.visible
	settings_panel.visible = false
	if collection_panel.visible:
		_refresh_collection()


func _refresh_collection() -> void:
	collection_list.clear()
	var entries: Array[String] = SaveManager.get_collection_for_slot(SaveManager.selected_slot)
	if entries.is_empty():
		collection_list.add_item("No entries yet.")
		return
	for breed_id in entries:
		collection_list.add_item(breed_id.capitalize())


func _on_Quit_pressed() -> void:
	get_tree().quit()


func _on_BackToSaves_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/SaveSelect.tscn")


func _on_Fullscreen_toggled(toggled_on: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if toggled_on else DisplayServer.WINDOW_MODE_WINDOWED)


func _on_Volume_value_changed(value: float) -> void:
	var db: float = linear_to_db(clampf(value, 0.001, 1.0))
	AudioServer.set_bus_volume_db(0, db)
