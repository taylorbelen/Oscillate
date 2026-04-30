extends Node2D

var run_time_seconds = 0.0
@onready var pause_menu = $PauseMenu
@onready var victory_menu = $VictoryMenu
var run_completed = false

func _ready():
    # Optional: Start background music
    AudioManager.play_bgm("two")
    run_time_seconds = 0.0
    run_completed = false
    if pause_menu:
        pause_menu.set_time(run_time_seconds)

func _process(delta: float) -> void:
    if get_tree().paused or run_completed:
        return
    run_time_seconds += delta
    if pause_menu:
        pause_menu.set_time(run_time_seconds)

func complete_run() -> void:
    if run_completed:
        return
    run_completed = true
    if pause_menu and pause_menu.has_method("set_enabled"):
        pause_menu.set_enabled(false)
    if victory_menu:
        victory_menu.show_victory(run_time_seconds)
    get_tree().paused = true