extends CanvasLayer

@onready var panel: PanelContainer = $Margin/Panel
@onready var text_label: RichTextLabel = $Margin/Panel/Text

var visible_state: bool = true


func _ready() -> void:
	set_overlay_visible(false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_overlay"):
		set_overlay_visible(not visible_state)


func set_overlay_visible(visible_flag: bool) -> void:
	visible_state = visible_flag
	panel.visible = visible_flag


func set_lines(lines: Array) -> void:
	text_label.text = "\n".join(lines)
