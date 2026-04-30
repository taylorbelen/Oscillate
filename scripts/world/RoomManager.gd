extends Node

@export var player_path: NodePath
@export var camera_path: NodePath
@export var current_room_path: NodePath
@export var room_size: Vector2 = Vector2(640, 360)
@export var debug_teleport_enabled: bool = true

var _transitioning: bool = false
var _saved_smoothing: bool = true
var _saved_drag_h: bool = true
var _saved_drag_v: bool = true
var _active_tween: Tween
var _room2_intro_done: bool = false
var _room10_victory_done: bool = false

func _ready() -> void:
	var camera = get_node_or_null(camera_path)
	if camera:
		camera.target_node = NodePath()
		if current_room_path != NodePath():
			var room = get_node_or_null(current_room_path)
			if room:
				_apply_room_limits(camera, room)
				camera.global_position = _get_room_anchor_position(room)

func _input(event: InputEvent) -> void:
	if not debug_teleport_enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var index = _key_to_room_index(event.keycode)
		if index >= 0:
			_debug_teleport_to_room(index)

func _key_to_room_index(keycode: int) -> int:
	match keycode:
		KEY_1:
			return 0
		KEY_2:
			return 1
		KEY_3:
			return 2
		KEY_4:
			return 3
		KEY_5:
			return 4
		KEY_6:
			return 5
		KEY_7:
			return 6
		KEY_8:
			return 7
		KEY_9:
			return 8
		KEY_0:
			return 9
		_:
			return -1

func _debug_teleport_to_room(index: int) -> void:
	var rooms = get_node_or_null("../Rooms")
	if rooms == null:
		return
	var room_list: Array[Node2D] = []
	for child in rooms.get_children():
		if child is Node2D:
			room_list.append(child)
	if index < 0 or index >= room_list.size():
		return
	var room = room_list[index]
	var player = get_node_or_null(player_path)
	var camera = get_node_or_null(camera_path)
	if player == null or camera == null:
		return
	var checkpoint = room.find_child("Checkpoint*", true, false)
	var target_pos = checkpoint.global_position if checkpoint else _get_room_anchor_position(room)
	if player.has_method("update_respawn_point"):
		player.update_respawn_point(target_pos, room.get_path())
	player.global_position = target_pos
	if "velocity" in player:
		player.velocity = Vector2.ZERO
	current_room_path = room.get_path()
	_apply_room_limits(camera, room)
	camera.global_position = _get_room_anchor_position(room)
	if room.name == "Room 10" and not _room10_victory_done:
		_room10_victory_done = true
		call_deferred("_complete_run")

func request_transition(target_room_path: NodePath) -> void:
	print("RoomManager.request_transition -> ", target_room_path)
	if _transitioning:
		if _active_tween:
			_active_tween.kill()
		_transitioning = false

	var camera = get_node_or_null(camera_path)
	var target_room = get_node_or_null(target_room_path)
	if not camera or not target_room:
		print("Transition failed. camera:", camera, " target_room:", target_room)
		return

	if target_room.name == "Room 6":
		AudioManager.play_bgm("three")
	if target_room.name == "Room 2" and not _room2_intro_done:
		_room2_intro_done = true
		call_deferred("_start_room2_intro", target_room)
	if target_room.name == "Room 10" and not _room10_victory_done:
		_room10_victory_done = true
		call_deferred("_complete_run")

	var target_position = _get_room_anchor_position(target_room)
	
	# Auto-update player respawn to the checkpoint in the new room immediately
	_update_player_respawn(target_room, target_room_path)

	_transitioning = true
	_saved_smoothing = camera.position_smoothing_enabled
	_saved_drag_h = camera.drag_horizontal_enabled
	_saved_drag_v = camera.drag_vertical_enabled
	camera.position_smoothing_enabled = false
	camera.drag_horizontal_enabled = false
	camera.drag_vertical_enabled = false
	_set_open_limits(camera)
	camera.target_node = NodePath()
	if camera is ShakeCamera2D:
		camera.is_focus_overridden = false

	_active_tween = create_tween()
	_active_tween.tween_property(camera, "global_position", target_position, 0.8) \
		.set_trans(Tween.TRANS_QUART) \
		.set_ease(Tween.EASE_OUT)

	_active_tween.finished.connect(func():
		_apply_room_limits(camera, target_room)
		current_room_path = target_room_path
		camera.position_smoothing_enabled = _saved_smoothing
		camera.drag_horizontal_enabled = _saved_drag_h
		camera.drag_vertical_enabled = _saved_drag_v
		_active_tween = null
		_transitioning = false
		print("Transition finished -> ", target_room_path)
		if target_room.name == "Room 2" and not _room2_intro_done:
			_room2_intro_done = true
			call_deferred("_start_room2_intro", target_room)
	)

func _start_room2_intro(room: Node2D) -> void:
	var npc = room.get_node_or_null("NPC")
	if npc == null:
		return
	var player = get_node_or_null(player_path)
	if player and player.has_method("disable_dash"):
		player.disable_dash()
	var lines: Array[String] = [
		"Hold it. This corridor eats the unwary.",
		"You are not cleared for the gap ahead without a burst step.",
		"Press [img=32]res://assets/gui/x_key.png[/img] to dash through short hazards and open space.",
		"Use [img=32]res://assets/gui/arrow_left.png[/img] [img=32]res://assets/gui/arrow_right.png[/img] to change your dash direction.",
		"You can also dash diagonally with [img=32]res://assets/gui/arrow_up.png[/img] [img=32]res://assets/gui/arrow_down.png[/img] held.",
		"Time it with your jump if the ledge is tight.",
		"Just helping out a fellow robot in this place.",
		"Go on. I will keep the lights on."
	]
	npc.start_forced_dialogue(lines, true)
	
	
	
	
	
	if npc.has_signal("dialogue_finished"):
		npc.dialogue_finished.connect(func():
			if player and player.has_method("enable_dash"):
				player.enable_dash()
		, CONNECT_ONE_SHOT)

func get_current_room_anchor() -> Vector2:
	var room = get_node_or_null(current_room_path)
	if room:
		return _get_room_anchor_position(room)
	return Vector2.ZERO

func _update_player_respawn(room: Node2D, room_path: NodePath) -> void:
	var player = get_node_or_null(player_path)
	if not player or not player.has_method("update_respawn_point"):
		return
		
	# Look for a Checkpoint node in the room
	var checkpoint = room.find_child("Checkpoint*", true, false)
	if checkpoint:
		player.update_respawn_point(checkpoint.global_position, room_path)
	else:
		# Fallback to CameraAnchor or room center
		var fallback_pos = _get_room_anchor_position(room)
		player.update_respawn_point(fallback_pos, room_path)

func _apply_room_limits(camera: Camera2D, room: Node2D) -> void:
	var size = room_size * room.global_scale
	var top_left = room.global_position
	var bottom_right = top_left + size
	camera.limit_left = top_left.x
	camera.limit_top = top_left.y
	camera.limit_right = bottom_right.x
	camera.limit_bottom = bottom_right.y

func _complete_run() -> void:
	var world = get_tree().current_scene
	if world and world.has_method("complete_run"):
		world.complete_run()

func _get_room_anchor_position(room: Node2D) -> Vector2:
	var anchor = room.get_node_or_null("CameraAnchor")
	if anchor:
		return anchor.global_position
	var size = room_size * room.global_scale
	return room.global_position + (size * 0.5)

func _set_open_limits(camera: Camera2D) -> void:
	var padding = 100000.0
	camera.limit_left = -padding
	camera.limit_top = -padding
	camera.limit_right = padding
	camera.limit_bottom = padding
