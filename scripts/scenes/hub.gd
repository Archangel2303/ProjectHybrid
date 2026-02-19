extends Control

@onready var summary_label: Label = $Margin/VBox/Summary
@onready var roster_list: ItemList = $Margin/VBox/Columns/RosterColumn/RosterList
@onready var details_label: RichTextLabel = $Margin/VBox/Columns/DetailsColumn/Details
@onready var party_label: Label = $Margin/VBox/Columns/DetailsColumn/Party
@onready var building_select: OptionButton = $Margin/VBox/Columns/DetailsColumn/BuildingRow/BuildingSelect
@onready var biome_select: OptionButton = $Margin/VBox/Footer/BiomeSelect
@onready var trapper_list: ItemList = $Margin/VBox/Columns/SystemsColumn/TrapperList
@onready var quiet_list: ItemList = $Margin/VBox/Columns/SystemsColumn/QuietList
@onready var move_pool_list: ItemList = $Margin/VBox/Columns/SystemsColumn/MovePool
@onready var equipped_list: ItemList = $Margin/VBox/Columns/SystemsColumn/EquippedMoves
@onready var shop_select: OptionButton = $Margin/VBox/Columns/SystemsColumn/ShopRow/ShopSelect
@onready var recruit_prompt_row: HBoxContainer = $Margin/VBox/Columns/SystemsColumn/RecruitPromptRow
@onready var recruit_release_select: OptionButton = $Margin/VBox/Columns/SystemsColumn/RecruitPromptRow/ReleaseSelect

var selected_roster_index: int = -1
var pending_recruit_offer_index: int = -1


func _campaign() -> Node:
	return get_node("/root/CampaignManager")


func _inventory() -> Node:
	return get_node("/root/InventoryManager")


func _resonance() -> Node:
	return get_node("/root/ResonanceManager")


func _biome() -> Node:
	return get_node("/root/BiomeManager")


func _content() -> Node:
	return get_node("/root/ContentRegistry")


func _save() -> Node:
	return get_node("/root/SaveManager")


func _ready() -> void:
	for building_name in ["Infirmary", "Comfort Hall", "Pressure Room", "Stability Clinic"]:
		building_select.add_item(building_name)
	for biome in _biome().get("biome_states").keys():
		biome_select.add_item(biome)
	for item_id in _inventory().get("item_defs").keys():
		var def: Dictionary = _inventory().get("item_defs")[item_id]
		shop_select.add_item("%s (%dg)" % [def.name, def.price])
		shop_select.set_item_metadata(shop_select.item_count - 1, item_id)
	recruit_prompt_row.visible = false
	_refresh_all()


func _refresh_all() -> void:
	var campaign: Node = _campaign()
	summary_label.text = "Week %d | Gold %d | Resonance %d | Roster %d" % [
		campaign.get("week_count"),
		_inventory().get("gold"),
		_resonance().get("resonance"),
		campaign.get("roster").size(),
	]
	roster_list.clear()
	for i in campaign.get("roster").size():
		var k = campaign.get("roster")[i]
		roster_list.add_item("%d) %s [%s/%s]" % [i, k.nickname, k.breed.breed_id, k.form.form_id])

	trapper_list.clear()
	for i in campaign.get("trapper_offers").size():
		var k = campaign.get("trapper_offers")[i]
		trapper_list.add_item("%d) %s (%s)" % [i, k.nickname, k.breed.breed_id])

	quiet_list.clear()
	for entry in campaign.get("dead_archive"):
		quiet_list.add_item("W%d %s - %s" % [entry.week, entry.name, entry.cause])

	party_label.text = "Party Indices: %s" % [str(campaign.get("active_party_indices"))]
	_refresh_recruit_prompt_options()
	_refresh_moves_ui()


func _refresh_recruit_prompt_options() -> void:
	recruit_release_select.clear()
	var roster: Array = _campaign().get("roster")
	for i in roster.size():
		recruit_release_select.add_item("%d) %s" % [i, roster[i].nickname])
		recruit_release_select.set_item_metadata(recruit_release_select.item_count - 1, i)


func _refresh_moves_ui() -> void:
	move_pool_list.clear()
	equipped_list.clear()
	var campaign: Node = _campaign()
	if selected_roster_index < 0 or selected_roster_index >= campaign.get("roster").size():
		return
	var unit = campaign.get("roster")[selected_roster_index]
	for move in _content().call("get_move_pool_for_keepsake", unit):
		move_pool_list.add_item("%s (%s)" % [move.move_name, move.move_id])
	for move in unit.moves:
		equipped_list.add_item("%s (%s)" % [move.move_name, move.move_id])


func _on_RosterList_item_selected(index: int) -> void:
	selected_roster_index = index
	var k = _campaign().get("roster")[index]
	var move_ids: Array[String] = []
	for move in k.moves:
		move_ids.append(move.move_id)
	details_label.text = "Name: %s\nBreed: %s\nForm: %s\nTypes: %s\nHP %d/%d Pwr %d Arm %d Spd %d\nStability %d Trauma %d Bond %d\nMoves: %s" % [
		k.nickname,
		k.breed.breed_id,
		k.form.form_id,
		str(k.form.types),
		k.current_hp,
		k.max_hp,
		k.power,
		k.armor,
		k.speed,
		k.stability,
		k.trauma,
		k.bond,
		str(move_ids),
	]
	_refresh_moves_ui()


func _on_AddParty_pressed() -> void:
	if selected_roster_index >= 0:
		_campaign().call("add_party_member", selected_roster_index)
	_refresh_all()


func _on_RemoveParty_pressed() -> void:
	if selected_roster_index >= 0:
		_campaign().call("remove_party_member", selected_roster_index)
	_refresh_all()


func _on_AssignBuilding_pressed() -> void:
	if selected_roster_index >= 0:
		_campaign().call("assign_to_building", building_select.get_item_text(building_select.selected), selected_roster_index)
	_refresh_all()


func _on_Release_pressed() -> void:
	if selected_roster_index >= 0:
		_campaign().call("release_roster_member", selected_roster_index)
		selected_roster_index = -1
	_refresh_all()


func _on_Embark_pressed() -> void:
	if not _campaign().call("can_embark"):
		summary_label.text = "Need exactly 3 party members to embark."
		return
	var biome_name: String = biome_select.get_item_text(biome_select.selected)
	var start: Dictionary = _campaign().call("start_expedition_run", biome_name)
	if not start.get("ok", false):
		summary_label.text = "Embark failed: %s" % start.get("reason", "unknown")
		return
	get_tree().change_scene_to_file("res://scenes/Expedition.tscn")


func _on_Heart_pressed() -> void:
	if not _campaign().get("campaign_flags").get("heart_unlocked", false):
		summary_label.text = "Heart not unlocked (need 5 cleared biomes)."
		return
	_campaign().call("start_heart_of_turning")
	get_tree().change_scene_to_file("res://scenes/Expedition.tscn")


func _on_Recruit_pressed() -> void:
	var selected: PackedInt32Array = trapper_list.get_selected_items()
	if selected.is_empty():
		return
	var result: Dictionary = _campaign().call("recruit_from_trapper", selected[0], -1)
	if not result.get("ok", false):
		if result.get("reason", "") == "roster_full":
			pending_recruit_offer_index = selected[0]
			recruit_prompt_row.visible = true
			summary_label.text = "Roster full: choose release target, then confirm recruit."
		else:
			summary_label.text = "Recruit failed: %s" % result.get("reason", "unknown")
			pending_recruit_offer_index = -1
	else:
		pending_recruit_offer_index = -1
		recruit_prompt_row.visible = false
	_refresh_all()


func _on_ConfirmRecruitRelease_pressed() -> void:
	if pending_recruit_offer_index < 0:
		return
	if recruit_release_select.item_count <= 0:
		return
	var release_idx: int = int(recruit_release_select.get_item_metadata(recruit_release_select.selected))
	var result: Dictionary = _campaign().call("recruit_from_trapper", pending_recruit_offer_index, release_idx)
	if result.get("ok", false):
		summary_label.text = "Recruit complete after release."
		recruit_prompt_row.visible = false
		pending_recruit_offer_index = -1
	else:
		summary_label.text = "Recruit failed: %s" % result.get("reason", "unknown")
	_refresh_all()


func _on_CancelRecruitRelease_pressed() -> void:
	recruit_prompt_row.visible = false
	pending_recruit_offer_index = -1
	summary_label.text = "Recruit canceled."


func _on_RefreshTrapper_pressed() -> void:
	_campaign().call("refresh_trapper_inventory")
	_refresh_all()


func _on_EquipMove_pressed() -> void:
	if selected_roster_index < 0:
		return
	var selected: PackedInt32Array = move_pool_list.get_selected_items()
	if selected.is_empty():
		return
	var unit = _campaign().get("roster")[selected_roster_index]
	var pool: Array = _content().call("get_move_pool_for_keepsake", unit)
	var move = pool[selected[0]]
	if unit.moves.size() >= 3:
		summary_label.text = "Max 3 equipped. Unequip first."
		return
	if unit.moves.has(move):
		return
	unit.moves.append(move)
	_refresh_moves_ui()


func _on_UnequipMove_pressed() -> void:
	if selected_roster_index < 0:
		return
	var selected: PackedInt32Array = equipped_list.get_selected_items()
	if selected.is_empty():
		return
	var unit = _campaign().get("roster")[selected_roster_index]
	unit.moves.remove_at(selected[0])
	_refresh_moves_ui()


func _on_Save_pressed() -> void:
	_save().call("save_game")
	summary_label.text = "Saved."


func _on_BuyItem_pressed() -> void:
	if shop_select.item_count <= 0:
		return
	var item_id: String = String(shop_select.get_item_metadata(shop_select.selected))
	var def: Dictionary = _inventory().get("item_defs")[item_id]
	if _inventory().call("spend_gold", int(def.price)):
		_inventory().call("add_item", item_id, 1)
		summary_label.text = "Bought %s" % def.name
	else:
		summary_label.text = "Not enough gold."
	_refresh_all()


func _on_BackMain_pressed() -> void:
	_save().call("save_game")
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
