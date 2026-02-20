extends CharacterBody3D

signal interact_pressed
signal interact_target_changed(target: Node)

@export var move_speed: float = 6.0
@export var accel: float = 10.0
@export var gravity_force: float = 18.0
@export var can_move: bool = true
@export var mouse_sensitivity: float = 0.12

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D

var _current_target: Node = null


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation_degrees.y -= event.relative.x * mouse_sensitivity
		camera_pivot.rotation_degrees.x = clampf(camera_pivot.rotation_degrees.x - event.relative.y * mouse_sensitivity, -35.0, 45.0)
	if event.is_action_pressed("interact"):
		emit_signal("interact_pressed")


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity_force * delta
	else:
		velocity.y = 0.0

	var input_vec: Vector2 = _movement_input_vector()
	var desired: Vector3 = Vector3.ZERO
	if can_move:
		var move_basis: Basis = global_transform.basis
		desired = (move_basis.z * input_vec.y + move_basis.x * input_vec.x)
		desired.y = 0.0
		desired = desired.normalized() * move_speed
	velocity.x = move_toward(velocity.x, desired.x, accel * delta)
	velocity.z = move_toward(velocity.z, desired.z, accel * delta)
	move_and_slide()
	_update_interact_target()


func set_movement_enabled(enabled: bool) -> void:
	can_move = enabled
	if not enabled:
		velocity.x = 0.0
		velocity.z = 0.0


func _update_interact_target() -> void:
	if camera == null:
		return
	var from: Vector3 = camera.global_position
	var to: Vector3 = from + (-camera.global_transform.basis.z * 4.0)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	var result: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var next_target: Node = null
	if not result.is_empty():
		var collider: Object = result.get("collider", null)
		if collider is Node:
			next_target = collider as Node
	if next_target != _current_target:
		_current_target = next_target
		emit_signal("interact_target_changed", _current_target)


func _movement_input_vector() -> Vector2:
	if InputMap.has_action("ui_left") and InputMap.has_action("ui_right") and InputMap.has_action("ui_up") and InputMap.has_action("ui_down"):
		return Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var x: float = 0.0
	var y: float = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		y += 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		y -= 1.0
	return Vector2(x, y).normalized()


func current_interact_target() -> Node:
	return _current_target
