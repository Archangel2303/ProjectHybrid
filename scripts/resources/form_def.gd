extends Resource
class_name FormDef

@export var form_id: String = ""
@export var types: Array[String] = []
@export var per_level_growth: Dictionary = {
	"hp": 0,
	"power": 0,
	"armor": 0,
	"speed": 0,
}
@export var evolution_bonus: Dictionary = {
	"hp": 0,
	"power": 0,
	"armor": 0,
	"speed": 0,
}
@export var move_pool: Array[Resource] = []
@export var passive_default: String = ""
@export var next_form: Resource
