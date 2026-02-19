extends RefCounted
class_name EnemyInstance

var keepsake: RefCounted
var is_elite: bool = false
var is_legendary: bool = false


func _init(p_keepsake: RefCounted = null, p_is_elite: bool = false, p_is_legendary: bool = false) -> void:
	keepsake = p_keepsake
	is_elite = p_is_elite
	is_legendary = p_is_legendary


func xp_reward() -> int:
	if is_legendary:
		return 50
	if is_elite:
		return 35
	return 20
