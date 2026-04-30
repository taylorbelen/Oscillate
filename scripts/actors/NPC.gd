extends Area2D

signal dialogue_finished

enum InteractionMode { GRAB_KEY, AUTOMATIC }

@export_multiline var dialogue_lines: Array[String] = ["Hello there!", "Safe travels!"]
@export_multiline var dialogue_lines_repeat: Array[String] = []
@export var interact_action: String = "grab"
@export var interaction_mode: InteractionMode = InteractionMode.GRAB_KEY
@export var player_talk_offset: Vector2 = Vector2(-60, 0) # Local offset for player position during talk
@export var initial_dialogue_delay: float = 0.5
@export var walk_to_npc_duration: float = 1.2

var player_in_range: bool = false
var current_line_index: int = -1
var _is_dialogue_active: bool = false
var _auto_trigger_timer: float = 0.0
var _auto_triggered: bool = false # Tracks if we already auto-triggered for this entry
const AUTO_TRIGGER_DELAY: float = 0.4 # Time to stay grounded before auto-trigger

@onready var bubble = $DialogueBubble
@onready var prompt = $InteractPrompt
var _camera: ShakeCamera2D

func _ready() -> void:
	$Sprite2D.play("default")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	bubble.clear()
	if prompt:
		prompt.visible = false
		prompt.text = "[center]Press [img=32]res://assets/gui/z_key.png[/img] to talk[/center]"
	# Find camera in the world
	_camera = get_viewport().get_camera_2d() as ShakeCamera2D

func _get_key_name(action: String) -> String:
	if not InputMap.has_action(action):
		return action.to_upper()
		
	var events = InputMap.action_get_events(action)
	for event in events:
		if event is InputEventKey:
			var code = event.keycode
			if code == 0:
				code = event.physical_keycode
			
			if code != 0:
				return OS.get_keycode_string(code).to_upper()
				
	return action.to_upper()

func _process(delta: float) -> void:
	if interaction_mode == InteractionMode.AUTOMATIC and player_in_range and not _is_dialogue_active and not _auto_triggered:
		var player = get_tree().get_first_node_in_group("player")
		if player and player.is_on_floor():
			_auto_trigger_timer += delta
			if _auto_trigger_timer >= AUTO_TRIGGER_DELAY:
				_auto_triggered = true
				_advance_dialogue()
		else:
			_auto_trigger_timer = 0.0

var _is_waiting: bool = false
var _force_reposition = false
var _reposition_after_first_line = false
var _reposition_done = false
var _focus_after_first_line = false

func _input(event: InputEvent) -> void:
	if player_in_range and event.is_action_pressed(interact_action) and not _is_waiting:
		get_viewport().set_input_as_handled()
		
		# Immediately block player input to prevent dash
		var player = get_tree().get_first_node_in_group("player")
		if player and "is_interacting" in player:
			player.is_interacting = true
		
		# Advance dialogue if already active
		if _is_dialogue_active:
			_advance_dialogue()
		# Or start it if in Dash Key mode
		elif interaction_mode == InteractionMode.GRAB_KEY:
			_advance_dialogue()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = true
		_auto_trigger_timer = 0.0 # Reset timer on entry
		if prompt and interaction_mode == InteractionMode.GRAB_KEY:
			prompt.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		_auto_triggered = false # Reset so it can trigger on next entry
		if prompt:
			prompt.visible = false
		_reset_dialogue()

func _advance_dialogue() -> void:
	if current_line_index == -1:
		_is_waiting = true
		_is_dialogue_active = true
		if prompt: prompt.visible = false
		
		_toggle_player_movement(false)
		if not _focus_after_first_line:
			_start_camera_focus()
		await get_tree().create_timer(initial_dialogue_delay).timeout
		
		if _reposition_after_first_line:
			current_line_index = 0
			var has_more_first = dialogue_lines.size() > 1
			bubble.display_text(dialogue_lines[current_line_index], has_more_first)
			_is_waiting = false
			return
		
		# Auto-move player if overlapping
		await _handle_player_repositioning(_force_reposition)
		await get_tree().create_timer(0.6).timeout
		_is_waiting = false

	current_line_index += 1
	if _focus_after_first_line and current_line_index == 1:
		_start_camera_focus()
	if _reposition_after_first_line and not _reposition_done and current_line_index > 0:
		await _handle_player_repositioning(true)
		_reposition_done = true
	if current_line_index < dialogue_lines.size():
		var has_more = current_line_index < dialogue_lines.size() - 1
		bubble.display_text(dialogue_lines[current_line_index], has_more)
	else:
		_reset_dialogue()

func _toggle_player_movement(can_move: bool) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player:
		# Use the is_interacting flag to block input
		if "is_interacting" in player:
			player.is_interacting = !can_move
		
		# Force velocity to zero to stop sliding
		if not can_move:
			if "velocity" in player:
				player.velocity = Vector2.ZERO
			# Force Idle animation
			var anim = player.get_node_or_null("AnimationPlayer")
			if anim:
				var sprite_color = "red" 
				if "spriteColor" in player:
					sprite_color = player.spriteColor
				anim.play(sprite_color + "Idle")

func _handle_player_repositioning(force: bool = false) -> void:
	var player = get_tree().get_first_node_in_group("player")
	if not player: return
	
	var min_distance = 60.0 # Distance threshold to trigger movement
	var target_pos = global_position + (player_talk_offset * global_scale)
	var diff = player.global_position.x - global_position.x
	
	# If forced, always walk to target; otherwise only when too close.
	if force or abs(diff) < min_distance:
		var anim = player.get_node_or_null("AnimationPlayer")
		var sprite_color = "red"
		if "spriteColor" in player: sprite_color = player.spriteColor
		
		# Move towards target
		if anim: anim.play(sprite_color + "Run")
		if "rotatable" in player:
			player.rotatable.scale.x = sign(target_pos.x - player.global_position.x)
			
		# Smoothly move player to target
		var tween = create_tween()
		await tween.tween_property(player, "global_position:x", target_pos.x, walk_to_npc_duration)\
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).finished
			
		# After moving, face the NPC
		if "rotatable" in player:
			player.rotatable.scale.x = sign(global_position.x - player.global_position.x)
		if anim:
			var idle_color = "red"
			if "spriteColor" in player:
				idle_color = player.spriteColor
			anim.play(idle_color + "Idle")

func start_forced_dialogue(lines: Array[String], force_reposition: bool = true) -> void:
	if _is_dialogue_active:
		return
	dialogue_lines = lines
	interaction_mode = InteractionMode.AUTOMATIC
	player_in_range = true
	_auto_triggered = true
	_force_reposition = force_reposition
	_reposition_after_first_line = force_reposition
	_reposition_done = false
	_focus_after_first_line = true
	_advance_dialogue()

func _draw() -> void:
	if Engine.is_editor_hint():
		# Visual marker for the talk position
		draw_circle(player_talk_offset, 5.0, Color(0.2, 1.0, 0.2, 0.5))
		draw_line(Vector2.ZERO, player_talk_offset, Color(0.2, 1.0, 0.2, 0.3), 1.0)

func _start_camera_focus() -> void:
	var player = get_tree().get_first_node_in_group("player")
	if player and _camera:
		var midpoint = (player.global_position + global_position) / 2
		_camera.focus_override_pos = midpoint
		_camera.is_focus_overridden = true
		_camera.zoom_target = 1.4 # Zoom in 1.6x

func _reset_dialogue() -> void:
	var was_auto = (interaction_mode == InteractionMode.AUTOMATIC)
	
	current_line_index = -1
	_is_waiting = false
	_is_dialogue_active = false
	bubble.clear()
	
	# Transition camera back to room anchor first
	var mgr = get_tree().current_scene.get_node_or_null("RoomManager")
	if _camera and mgr:
		_camera.focus_override_pos = mgr.get_current_room_anchor()
		_camera.zoom_target = 1.0 # Back to normal zoom
		await get_tree().create_timer(0.5).timeout
		_camera.is_focus_overridden = false
	
	# Wait a tiny bit before re-enabling player to prevent input leakage (dashing)
	await get_tree().create_timer(0.1).timeout
	_toggle_player_movement(true)
	
	# If it was automatic, switch to Dash Key mode for subsequent interactions
	if was_auto:
		interaction_mode = InteractionMode.GRAB_KEY
		if not dialogue_lines_repeat.is_empty():
			dialogue_lines = dialogue_lines_repeat
		if player_in_range and prompt:
			prompt.visible = true
			prompt.text = "[center]Press [img=32]res://assets/gui/z_key.png[/img] to talk[/center]"

	_force_reposition = false
	_reposition_after_first_line = false
	_reposition_done = false
	_focus_after_first_line = false
	emit_signal("dialogue_finished")
