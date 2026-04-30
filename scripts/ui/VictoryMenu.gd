extends CanvasLayer

@onready var time_label: Label = $Root/MenuPanel/MarginContainer/VBox/TimeLabel
@onready var name_edit: LineEdit = $Root/MenuPanel/MarginContainer/VBox/NameEdit
@onready var save_button: Button = $Root/MenuPanel/MarginContainer/VBox/SaveButton
@onready var retry_button: Button = $Root/MenuPanel/MarginContainer/VBox/RetryButton
@onready var main_menu_button: Button = $Root/MenuPanel/MarginContainer/VBox/MainMenuButton
@onready var saved_label: Label = $Root/MenuPanel/MarginContainer/VBox/SavedLabel
@onready var leaderboard_list: Label = $Root/LeaderboardPanel/MarginContainer/VBox/LeaderboardList

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	saved_label.visible = false

	save_button.pressed.connect(_save_time)
	retry_button.pressed.connect(_retry)
	main_menu_button.pressed.connect(_go_main_menu)

func show_victory(seconds: float) -> void:
	visible = true
	if time_label:
		time_label.text = "Final Time: " + _format_time(seconds)
	name_edit.text = ""
	saved_label.visible = false
	_update_leaderboard()
	name_edit.grab_focus()

func _save_time() -> void:
	var player_name = name_edit.text.strip_edges()
	if player_name.is_empty():
		saved_label.text = "Enter a name to save."
		saved_label.visible = true
		return
	var path = "user://times.json"
	var data: Array = []
	if FileAccess.file_exists(path):
		var file_read = FileAccess.open(path, FileAccess.READ)
		if file_read:
			var parsed = JSON.parse_string(file_read.get_as_text())
			if typeof(parsed) == TYPE_ARRAY:
				data = parsed
	var now = Time.get_unix_time_from_system()
	var entry = {
		"name": player_name,
		"time_ms": _get_time_ms(),
		"time_text": time_label.text,
		"timestamp": now
	}
	data.append(entry)
	var file_write = FileAccess.open(path, FileAccess.WRITE)
	if file_write:
		file_write.store_string(JSON.stringify(data))
	saved_label.text = "Saved."
	saved_label.visible = true
	_set_leaderboard(data)

func _update_leaderboard() -> void:
	_set_leaderboard(_load_times())

func _set_leaderboard(data: Array) -> void:
	if data.is_empty():
		leaderboard_list.text = "No times yet."
		return
	data.sort_custom(func(a, b):
		return int(a.get("time_ms", 0)) < int(b.get("time_ms", 0))
	)
	var lines: Array[String] = []
	var limit = min(10, data.size())
	for i in range(limit):
		var entry = data[i]
		var name = str(entry.get("name", "???"))
		var time_text = str(entry.get("time_text", ""))
		lines.append(str(i + 1) + ". " + name + " - " + time_text.replace("Final Time: ", ""))
	leaderboard_list.text = "\n".join(lines)

func _load_times() -> Array:
	var path = "user://times.json"
	if not FileAccess.file_exists(path):
		return []
	var file_read = FileAccess.open(path, FileAccess.READ)
	if not file_read:
		return []
	var parsed = JSON.parse_string(file_read.get_as_text())
	if typeof(parsed) == TYPE_ARRAY:
		return parsed
	return []

func _get_time_ms() -> int:
	var text = time_label.text.replace("Final Time: ", "")
	var parts = text.split(":")
	if parts.size() != 2:
		return 0
	var min = int(parts[0])
	var sec_parts = parts[1].split(".")
	var sec = int(sec_parts[0]) if sec_parts.size() > 0 else 0
	var ms = int(sec_parts[1]) if sec_parts.size() > 1 else 0
	return (min * 60 + sec) * 1000 + ms

func _retry() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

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
