extends CanvasLayer

@onready var time_label: Label = $Root/TimeLabel
@onready var menu_panel: Panel = $Root/MenuPanel
@onready var options_panel: Panel = $Root/OptionsPanel
@onready var resume_button: Button = $Root/MenuPanel/MarginContainer/VBox/ResumeButton
@onready var retry_button: Button = $Root/MenuPanel/MarginContainer/VBox/RetryButton
@onready var options_button: Button = $Root/MenuPanel/MarginContainer/VBox/OptionsButton
@onready var main_menu_button: Button = $Root/MenuPanel/MarginContainer/VBox/MainMenuButton
@onready var options_back_button: Button = $Root/OptionsPanel/MarginContainer/VBox/BackButton
var enabled = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	options_panel.visible = false
	menu_panel.visible = true

	resume_button.pressed.connect(_resume)
	retry_button.pressed.connect(_retry)
	options_button.pressed.connect(_show_options)
	main_menu_button.pressed.connect(_go_main_menu)
	options_back_button.pressed.connect(_hide_options)

func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			toggle_pause()
			get_viewport().set_input_as_handled()

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled:
		visible = false
		options_panel.visible = false
		menu_panel.visible = true

func set_time(seconds: float) -> void:
	if time_label:
		time_label.text = "Time: " + _format_time(seconds)

func toggle_pause() -> void:
	if get_tree().paused:
		_resume()
	else:
		_pause()

func _pause() -> void:
	get_tree().paused = true
	visible = true
	menu_panel.visible = true
	options_panel.visible = false

func _resume() -> void:
	get_tree().paused = false
	visible = false

func _retry() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _show_options() -> void:
	menu_panel.visible = false
	options_panel.visible = true

func _hide_options() -> void:
	options_panel.visible = false
	menu_panel.visible = true

func _go_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/TitleScreen.tscn")

func _format_time(seconds: float) -> String:
	var total_ms = int(floor(seconds * 1000.0))
	var ms = total_ms % 1000
	var total_sec = total_ms / 1000
	var sec = total_sec % 60
	var min = total_sec / 60
	return "%02d:%02d.%03d" % [min, sec, ms]
