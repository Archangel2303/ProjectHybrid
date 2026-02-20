extends Control

signal closed
signal expedition_started

@export var expedition_world_scene: PackedScene

@onready var title_label: Label = $Panel/V/Title
@onready var status_label: Label = $Panel/V/Status
@onready var roster_list: ItemList = $Panel/V/Tabs/Party/Roster
@onready var building_select: OptionButton = $Panel/V/Tabs/Party/BuildingSelect
@onready var trapper_list: ItemList = $Panel/V/Tabs/Trapper/Offers
@onready var release_select: OptionButton = $Panel/V/Tabs/Trapper/ReleaseSelect
@onready var move_pool: ItemList = $Panel/V/Tabs/Training/MovePool
@onready var equipped_moves: ItemList = $Panel/V/Tabs/Training/EquippedMoves
@onready var shop_select: OptionButton = $Panel/V/Tabs/Shop/ShopSelect
@onready var biome_select: OptionButton = $Panel/V/Tabs/Expedition/BiomeSelect
@onready var quiet_list: ItemList = $Panel/V/Tabs/Quiet/QuietList

var current_building_id: String = ""
var selected_roster_index: int = -1


func _ready() -> void:
	for building_name in ["Infirmary", "Comfort Hall", "Pressure Room", "Stability Clinic"]:
		building_select.add_item(building_name)
	for biome_name in BiomeManager.biome_states.keys():
		biome_select.add_item(biome_name)
	for item_id in InventoryManager.item_defs.keys():
		var def: Dictionary = InventoryManager.item_defs[item_id]
		shop_select.add_item("%s (%dg)" % [def.name, def.price])
		shop_select.set_item_metadata(shop_select.item_count - 1, item_id)
	hide()


func open_for_building(building_id: String) -> void:
	show()
	current_building_id = building_id
	title_label.text = "%s" % building_id
	_refresh_all()


func _refresh_all() -> void:
	roster_list.clear()
	for i in CampaignManager.roster.size():
		var k = CampaignManager.roster[i]
		roster_list.add_item("%d) %s HP %d/%d STB %d TRM %d" % [i, k.nickname, k.current_hp, k.max_hp, k.stability, k.trauma])
	trapper_list.clear()
	for i in CampaignManager.trapper_offers.size():
		var offer = CampaignManager.trapper_offers[i]
		trapper_list.add_item("%d) %s (%s)" % [i, offer.nickname, offer.breed.breed_id])
	release_select.clear()
	for i in CampaignManager.roster.size():
		release_select.add_item("%d) %s" % [i, CampaignManager.roster[i].nickname])
		release_select.set_item_metadata(release_select.item_count - 1, i)
	quiet_list.clear()
	for entry in CampaignManager.dead_archive:
		quiet_list.add_item("W%d %s - %s" % [entry.week, entry.name, entry.cause])
	move_pool.clear()
	equipped_moves.clear()
	if selected_roster_index >= 0 and selected_roster_index < CampaignManager.roster.size():
		var unit = CampaignManager.roster[selected_roster_index]
		for move in ContentRegistry.call("get_move_pool_for_keepsake", unit):
			move_pool.add_item("%s" % move.move_name)
		for move in unit.moves:
			equipped_moves.add_item("%s" % move.move_name)


func _on_Roster_item_selected(index: int) -> void:
	selected_roster_index = index
	_refresh_all()


func _on_Assign_pressed() -> void:
	if selected_roster_index < 0:
		return
	var ok: bool = CampaignManager.call("assign_to_building", building_select.get_item_text(building_select.selected), selected_roster_index)
	status_label.text = "Assigned." if ok else "Assignment failed."


func _on_AddParty_pressed() -> void:
	if selected_roster_index < 0:
		return
	CampaignManager.call("add_party_member", selected_roster_index)
	_refresh_all()


func _on_RemoveParty_pressed() -> void:
	if selected_roster_index < 0:
		return
	CampaignManager.call("remove_party_member", selected_roster_index)
	_refresh_all()


func _on_Recruit_pressed() -> void:
	var selected: PackedInt32Array = trapper_list.get_selected_items()
	if selected.is_empty():
		return
	var release_idx: int = -1
	if CampaignManager.roster.size() >= CampaignManager.roster_cap and release_select.item_count > 0:
		release_idx = int(release_select.get_item_metadata(release_select.selected))
	var result: Dictionary = CampaignManager.call("recruit_from_trapper", selected[0], release_idx)
	status_label.text = "Recruit failed: %s" % result.get("reason", "unknown") if not result.get("ok", false) else "Recruit complete."
	_refresh_all()


func _on_RefreshTrapper_pressed() -> void:
	CampaignManager.call("refresh_trapper_inventory")
	_refresh_all()


func _on_Equip_pressed() -> void:
	if selected_roster_index < 0:
		return
	var selected: PackedInt32Array = move_pool.get_selected_items()
	if selected.is_empty():
		return
	var unit = CampaignManager.roster[selected_roster_index]
	var pool: Array = ContentRegistry.call("get_move_pool_for_keepsake", unit)
	if selected[0] >= 0 and selected[0] < pool.size() and unit.moves.size() < 3 and not unit.moves.has(pool[selected[0]]):
		unit.moves.append(pool[selected[0]])
	_refresh_all()


func _on_Unequip_pressed() -> void:
	if selected_roster_index < 0:
		return
	var selected: PackedInt32Array = equipped_moves.get_selected_items()
	if selected.is_empty():
		return
	CampaignManager.roster[selected_roster_index].moves.remove_at(selected[0])
	_refresh_all()


func _on_BuyItem_pressed() -> void:
	if shop_select.item_count <= 0:
		return
	var item_id: String = String(shop_select.get_item_metadata(shop_select.selected))
	var def: Dictionary = InventoryManager.item_defs[item_id]
	if InventoryManager.call("spend_gold", int(def.price)):
		InventoryManager.call("add_item", item_id, 1)
		status_label.text = "Bought %s" % def.name
	else:
		status_label.text = "Not enough gold."


func _on_HealParty_pressed() -> void:
	for unit in CampaignManager.get_party():
		unit.heal_full()
	status_label.text = "Party healed."
	_refresh_all()


func _on_Embark_pressed() -> void:
	if biome_select.item_count <= 0:
		return
	if not CampaignManager.call("can_embark"):
		status_label.text = "Need 3 active party members."
		return
	var biome_name: String = biome_select.get_item_text(biome_select.selected)
	var start: Dictionary = CampaignManager.call("start_expedition_run", biome_name)
	if not start.get("ok", false):
		status_label.text = "Embark failed."
		return
	emit_signal("expedition_started")


func _on_Close_pressed() -> void:
	hide()
	emit_signal("closed")
