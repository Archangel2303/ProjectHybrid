extends Control

signal item_used(item_id: String, target_index: int)
signal retreat_requested
signal swap_row_requested
signal move_selected(move_index: int)

@onready var ally_list: ItemList = $Margin/VBox/Rows/Allies
@onready var enemy_list: ItemList = $Margin/VBox/Rows/Enemies
@onready var item_select: OptionButton = $Margin/VBox/ActionRow/ItemSelect
@onready var target_select: OptionButton = $Margin/VBox/ActionRow/TargetSelect
@onready var status_label: Label = $Margin/VBox/Status
@onready var move_1: Button = $Margin/VBox/MoveRow/Move1
@onready var move_2: Button = $Margin/VBox/MoveRow/Move2
@onready var move_3: Button = $Margin/VBox/MoveRow/Move3


func populate_inventory(items: Array) -> void:
	item_select.clear()
	for row in items:
		item_select.add_item("%s x%d" % [row.name, row.count])
		item_select.set_item_metadata(item_select.item_count - 1, row.item_id)


func populate_targets(party: Array) -> void:
	target_select.clear()
	for i in party.size():
		target_select.add_item("%d) %s" % [i, party[i].nickname])


func set_status(text: String) -> void:
	status_label.text = text


func set_team_panels(allies: Array, enemies: Array) -> void:
	ally_list.clear()
	enemy_list.clear()
	for unit in allies:
		ally_list.add_item("%s HP %d/%d | STB %d TRM %d BND %d" % [unit.nickname, unit.current_hp, unit.max_hp, unit.stability, unit.trauma, unit.bond])
	for unit in enemies:
		enemy_list.add_item("%s HP %d/%d" % [unit.nickname, unit.current_hp, unit.max_hp])


func set_move_names(names: Array[String]) -> void:
	var buttons: Array[Button] = [move_1, move_2, move_3]
	for i in buttons.size():
		if i < names.size():
			buttons[i].text = names[i]
			buttons[i].disabled = false
		else:
			buttons[i].text = "Move %d" % (i + 1)
			buttons[i].disabled = true


func _on_UseItem_pressed() -> void:
	if item_select.item_count == 0 or target_select.item_count == 0:
		return
	emit_signal("item_used", String(item_select.get_item_metadata(item_select.selected)), target_select.selected)


func _on_Retreat_pressed() -> void:
	emit_signal("retreat_requested")


func _on_SwapRow_pressed() -> void:
	emit_signal("swap_row_requested")


func _on_Move1_pressed() -> void:
	emit_signal("move_selected", 0)


func _on_Move2_pressed() -> void:
	emit_signal("move_selected", 1)


func _on_Move3_pressed() -> void:
	emit_signal("move_selected", 2)
