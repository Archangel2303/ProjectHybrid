extends Control

@onready var ending_label: Label = $Margin/VBox/Ending
@onready var summary: RichTextLabel = $Margin/VBox/Summary


func _ready() -> void:
	var resonance_manager: Node = get_node("/root/ResonanceManager")
	var campaign_manager: Node = get_node("/root/CampaignManager")
	ending_label.text = "Ending: %s" % resonance_manager.call("ending_state")
	summary.text = "Resonance: %d\nDeaths: %d\nSacrifices: %d\nBosses: %d" % [
		resonance_manager.get("resonance"),
		campaign_manager.get("campaign_totals").get("deaths", 0),
		campaign_manager.get("campaign_totals").get("sacrifices", 0),
		campaign_manager.get("campaign_flags").get("bosses_defeated_count", 0),
	]


func _on_BackToMain_pressed() -> void:
	get_node("/root/SaveManager").call("save_game")
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
