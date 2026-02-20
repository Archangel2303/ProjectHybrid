extends Control

signal retreat_pressed

@onready var biome_label: Label = $Margin/VBox/Header/Biome
@onready var progress_label: Label = $Margin/VBox/Header/Progress
@onready var objective_label: Label = $Margin/VBox/Header/Objective
@onready var party_label: Label = $Margin/VBox/Party
@onready var message_label: Label = $Margin/VBox/Message


func set_header(biome_name: String, biome_level: int, clearing_index: int, clearing_total: int) -> void:
	biome_label.text = "Biome: %s (Lv %d)" % [biome_name, biome_level]
	progress_label.text = "Clearing %d/%d" % [clearing_index, clearing_total]


func set_objective(text: String) -> void:
	objective_label.text = text


func set_party_summary(summary_text: String) -> void:
	party_label.text = summary_text


func set_message(text: String) -> void:
	message_label.text = text


func _on_Retreat_pressed() -> void:
	emit_signal("retreat_pressed")
