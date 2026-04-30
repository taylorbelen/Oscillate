extends Area2D

@export var target_room_path: NodePath
@export var switch_threshold: float = 0.0
@export var require_crossing: bool = false

var _player_inside := false
var _player_ref: CharacterBody2D

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_exited.is_connected(_on_body_exited):
		body_exited.connect(_on_body_exited)
	monitoring = true
	monitorable = true
	collision_layer = 0
	collision_mask = 0xFFFFFFFF
	set_physics_process(true)

func _on_body_entered(body: Node) -> void:
	if body == null or body.name != "Player":
		return
	_player_inside = true
	_player_ref = body as CharacterBody2D
	_try_request_transition()

func _on_body_exited(body: Node) -> void:
	if body == null or body.name != "Player":
		return
	_player_inside = false
	_player_ref = null

func _physics_process(_delta: float) -> void:
	if not _player_inside:
		var bodies = get_overlapping_bodies()
		for body in bodies:
			if body != null and body.name == "Player":
				_player_inside = true
				_player_ref = body as CharacterBody2D
				break
		if not _player_inside:
			return
	_try_request_transition()

func _try_request_transition() -> void:
	var current_scene = get_tree().current_scene
	if current_scene == null:
		return

	var manager = current_scene.get_node_or_null("RoomManager")
	if manager == null:
		return

	if _player_ref == null:
		return

	var target_room = get_node_or_null(target_room_path)
	if target_room == null:
		return

	if not require_crossing:
		var absolute_path = target_room.get_path()
		manager.request_transition(absolute_path)
		return

	var player_x = _player_ref.global_position.x
	var door_x = global_position.x
	var target_is_right = target_room.global_position.x > door_x
	if target_is_right:
		if player_x <= door_x + switch_threshold:
			return
	else:
		if player_x >= door_x - switch_threshold:
			return

	manager.request_transition(target_room.get_path())
