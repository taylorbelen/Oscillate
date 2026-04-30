extends Area2D

@export var auto_trigger: bool = true
@export var trigger_delay: float = 0.5

var _triggered: bool = false
var _player_in_range: bool = false

@onready var sprite: AnimatedSprite2D = $Sprite2D
@onready var bubble = get_node_or_null("/root/World/Player/DialogueBubble") # Fallback, will find dynamically

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if sprite:
		sprite.play("default")
	
	# Check if player is already in area after spawn
	if auto_trigger:
		await get_tree().process_frame
		_check_for_player_in_area()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and not _triggered:
		_player_in_range = true
		if auto_trigger:
			await get_tree().create_timer(trigger_delay).timeout
			if _player_in_range and not _triggered:
				_start_tutorial()

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false

func _check_for_player_in_area() -> void:
	var bodies = get_overlapping_bodies()
	for body in bodies:
		if body.is_in_group("player") and not _triggered:
			_player_in_range = true
			await get_tree().create_timer(trigger_delay).timeout
			if _player_in_range and not _triggered:
				_start_tutorial()
			break

func _start_tutorial() -> void:
	_triggered = true
	
	var player = get_tree().get_first_node_in_group("player")
	if not player:
		return
	
	# Block player input
	if "is_interacting" in player:
		player.is_interacting = true
	if "velocity" in player:
		player.velocity = Vector2.ZERO
	
	# Find dialogue bubble (on player or as autoload)
	var dialogue_bubble = player.get_node_or_null("DialogueBubble")
	if not dialogue_bubble:
		dialogue_bubble = get_tree().current_scene.find_child("DialogueBubble", true, false)
	
	if not dialogue_bubble:
		push_warning("TutorialSign: Could not find DialogueBubble")
		if "is_interacting" in player:
			player.is_interacting = false
		return
	
	var lines: Array[String] = [
		"Use [img=32]res://assets/gui/arrow_left.png[/img] [img=32]res://assets/gui/arrow_right.png[/img] to move.",
		"Press [img=32]res://assets/gui/c_key.png[/img] to jump.",
		"Hold [img=32]res://assets/gui/z_key.png[/img] near walls to grab and climb.",
		"Good luck out there."
	]
	
	await _show_dialogue_sequence(dialogue_bubble, lines, player)
	
	# Re-enable player
	if "is_interacting" in player:
		player.is_interacting = false

func _show_dialogue_sequence(bubble, lines: Array[String], player) -> void:
	for i in range(lines.size()):
		var has_more = i < lines.size() - 1
		bubble.display_text(lines[i], has_more)
		
		# Wait for player input to continue
		while true:
			await get_tree().process_frame
			if Input.is_action_just_pressed("grab") or Input.is_action_just_pressed("jump"):
				break
	
	bubble.clear()
