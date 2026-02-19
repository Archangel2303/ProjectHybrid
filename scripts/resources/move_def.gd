extends Resource
class_name MoveDef

@export var move_id: String = ""
@export var move_name: String = ""
@export var type: String = "True"
@export var power: int = 0
@export var applies_status: Resource
@export var status_chance: float = 0.0
@export var is_signature: bool = false
@export var signature_variant: String = "base"
@export var utility_only: bool = false
