extends Control
class_name CombatUI

@export var show_debug_log: bool = true


func bind_combat_state(_allies: Array, _enemies: Array) -> void:
	if show_debug_log:
		print("[UI] Combat UI bound to combat state.")
