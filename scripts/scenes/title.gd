extends Control


func _ready() -> void:
	$Margin/VBox/TouchButton.grab_focus()


func _on_TouchButton_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/SaveSelect.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		get_tree().change_scene_to_file("res://scenes/SaveSelect.tscn")
	elif event is InputEventScreenTouch and event.pressed:
		get_tree().change_scene_to_file("res://scenes/SaveSelect.tscn")
