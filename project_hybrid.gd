extends Node3D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	print("[ProjectHybrid] Starting debug combat bootstrap...")
	var combat_manager: Node = get_node("/root/CombatManager")
	combat_manager.call("start_debug_battle")


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	pass
