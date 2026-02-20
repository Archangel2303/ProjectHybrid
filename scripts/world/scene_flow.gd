extends CanvasLayer

signal transition_started
signal transition_finished

@export var fade_time: float = 0.2
@export var hub_world_scene: PackedScene
@export var expedition_world_scene: PackedScene
@export var battle_world_scene: PackedScene
@export var main_menu_scene: PackedScene
@export var ending_scene: PackedScene

@onready var fade_rect: ColorRect = $FadeRect

var _busy: bool = false


func _ready() -> void:
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE


func transition_to(target: PackedScene) -> void:
	if _busy or target == null:
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	_busy = true
	emit_signal("transition_started")
	var tween_out: Tween = create_tween()
	tween_out.tween_property(fade_rect, "color:a", 1.0, fade_time)
	await tween_out.finished
	tree.change_scene_to_packed(target)
	await tree.process_frame
	var new_flow = _find_scene_flow_in_scene(tree.current_scene)
	if new_flow:
		new_flow.finish_fade_in()
	_busy = false
	emit_signal("transition_finished")


func finish_fade_in() -> void:
	fade_rect.color.a = 1.0
	var tween_in: Tween = create_tween()
	tween_in.tween_property(fade_rect, "color:a", 0.0, fade_time)


func _find_scene_flow_in_scene(scene_root: Node) -> CanvasLayer:
	if scene_root == null:
		return null
	for child in scene_root.get_children():
		if child is CanvasLayer and child.has_method("finish_fade_in"):
			return child
	return null
