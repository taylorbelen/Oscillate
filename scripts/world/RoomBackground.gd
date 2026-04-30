extends Node2D

## Per-room background controller
## Manages parallax layers local to each room

func _ready() -> void:
	# Ensure parallax layers follow camera properly
	for child in get_children():
		if child is Parallax2D:
			child.follow_viewport = true
			child.ignore_camera_scroll = false
