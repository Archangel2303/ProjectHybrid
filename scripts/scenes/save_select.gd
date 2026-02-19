extends Control

@onready var slot_list: ItemList = $Margin/VBox/SlotList
@onready var status_label: Label = $Margin/VBox/Status

var selected_slot: int = 1


func _ready() -> void:
	_refresh_slots()


func _refresh_slots() -> void:
	slot_list.clear()
	for slot_data in SaveManager.list_slots():
		var text: String = "Slot %d - Empty" % slot_data.slot
		if slot_data.exists:
			text = "Slot %d - Week %d | Roster %d | Resonance %d" % [
				slot_data.slot,
				slot_data.week,
				slot_data.roster_count,
				slot_data.resonance,
			]
		slot_list.add_item(text)
	if slot_list.item_count > 0:
		slot_list.select(selected_slot - 1)
	status_label.text = "Selected Slot: %d" % selected_slot


func _on_SlotList_item_selected(index: int) -> void:
	selected_slot = index + 1
	status_label.text = "Selected Slot: %d" % selected_slot


func _on_Select_pressed() -> void:
	SaveManager.set_selected_slot(selected_slot)
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")


func _on_Create_pressed() -> void:
	if SaveManager.slot_exists(selected_slot):
		status_label.text = "Slot %d already has data. Delete first or Select." % selected_slot
		return
	SaveManager.set_selected_slot(selected_slot)
	SaveManager.new_game()
	SaveManager.save_game(selected_slot)
	status_label.text = "Created slot %d." % selected_slot
	_refresh_slots()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")


func _on_Delete_pressed() -> void:
	if SaveManager.delete_save(selected_slot):
		status_label.text = "Deleted slot %d." % selected_slot
	else:
		status_label.text = "No save in slot %d." % selected_slot
	_refresh_slots()


func _on_Back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/Title.tscn")
