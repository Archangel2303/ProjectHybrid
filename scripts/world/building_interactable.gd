extends Area3D

signal player_entered(building_id: String)
signal player_exited(building_id: String)
signal interaction_requested(building_id: String)

@export var building_id: String = "Infirmary"

@onready var label_3d: Label3D = $Label3D


func _ready() -> void:
	if label_3d:
		label_3d.text = building_id
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func request_interaction() -> void:
	emit_signal("interaction_requested", building_id)


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		emit_signal("player_entered", building_id)


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		emit_signal("player_exited", building_id)
