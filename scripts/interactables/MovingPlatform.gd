@tool
extends AnimatableBody2D

enum MoveMode { ONCE, LOOP, PING_PONG }

@export_group("Visuals")
@export var show_path: bool = true:
	set(v):
		show_path = v
		_update_visuals()
@export var path_color: Color = Color(1, 1, 1, 0.2):
	set(c):
		path_color = c
		_update_visuals()

@export_group("Movement")
@export var target_position: Vector2 = Vector2(100, 0):
	set(v):
		target_position = v
		queue_redraw()
		_update_visuals()
@export var speed: float = 50.0 # Pixels per second
@export var pause_time: float = 1.0
@export var move_mode: MoveMode = MoveMode.PING_PONG
@export var trans_type: Tween.TransitionType = Tween.TRANS_SINE
@export var ease_type: Tween.EaseType = Tween.EASE_IN_OUT

@export_group("Slam Effects")
@export var slam_particles_enabled: bool = false
@export var slam_threshold: float = 5.0 # Distance to wall to trigger slam
@export var slam_particle_scene: PackedScene

var start_pos: Vector2
var _initial_global_transform: Transform2D
var _tween: Tween

func _ready() -> void:
	add_to_group("moving_platform")
	if Engine.is_editor_hint():
		_update_visuals()
		return
	
	_update_visuals()
	# Enable sync so the player sticks to the platform properly
	sync_to_physics = true
	start_pos = position
	_initial_global_transform = global_transform
	_start_tween()

func _update_visuals() -> void:
	if not is_inside_tree(): return
	
	# Path Line (Visual Helper)
	var line = get_node_or_null("VisualPath")
	if show_path:
		if not line:
			line = Line2D.new()
			line.name = "VisualPath"
			line.width = 2.0
			line.z_index = -1
			line.top_level = true 
			add_child(line)
			line.owner = get_tree().edited_scene_root if Engine.is_editor_hint() else null
		
		# Anchor the line to the starting transform. 
		# In editor, use current. In game, use the stored initial transform.
		if Engine.is_editor_hint():
			line.global_transform = global_transform
		else:
			# Fallback to current if _initial_global_transform isn't set yet (e.g. called from setters before _ready)
			line.global_transform = _initial_global_transform if _initial_global_transform != Transform2D() else global_transform
		
		line.points = PackedVector2Array([Vector2.ZERO, target_position])
		line.default_color = path_color
		
		if not Engine.is_editor_hint():
			line.visible = true
	elif line:
		line.queue_free()

var _current_target: Vector2
var _at_start: bool = true
var _timer: float = 0.0

func _start_tween() -> void:
	_current_target = target_position
	_at_start = true
	_timer = 0.0

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): 
		_update_visuals()
		return
	
	if _timer > 0:
		_timer -= delta
		constant_linear_velocity = Vector2.ZERO
		return
	
	var goal = (start_pos + _current_target if not _at_start else start_pos)
	var last_global_pos = global_position
	position = position.move_toward(goal, speed * delta)
	
	if delta > 0:
		# EXPLICIT GLOBAL VELOCITY: This is critical for adhesion when 
		# the platform is inside a scaled parent (like Room1 scale=2).
		constant_linear_velocity = (global_position - last_global_pos) / delta
	else:
		constant_linear_velocity = Vector2.ZERO
	
	var dist = position.distance_to(goal)
	
	if dist < 0.1:
		position = goal
		constant_linear_velocity = Vector2.ZERO # Stop carrying when reached
		if slam_particles_enabled:
			_on_reached_target()
		
		if move_mode == MoveMode.PING_PONG:
			_at_start = !_at_start
			_timer = pause_time
		elif move_mode == MoveMode.LOOP:
			position = start_pos
			_timer = pause_time
		else: # ONCE
			set_physics_process(false)

func _on_reached_target() -> void:
	if not slam_particle_scene: return
	var p = slam_particle_scene.instantiate()
	get_parent().add_child(p)
	p.global_position = global_position
	if p.has_method("restart"): p.restart()
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)
