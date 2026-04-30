extends Node2D
class_name DashTrail

# Trail settings
@export var max_points: int = 24
@export var point_distance: float = 6.0
@export var trail_width: float = 14.0
@export var fade_speed: float = 6.0
@export var trail_color: Color = Color(0.3, 0.8, 1.0, 1.0)

# Zap settings
@export var zap_enabled: bool = true
@export var zap_interval: float = 0.025
@export var zap_length_min: float = 6.0
@export var zap_length_max: float = 14.0
@export var zap_segments: int = 3
@export var zap_color: Color = Color(0.6, 0.95, 1.0, 1.0)
@export var zap_linger_time: float = 0.4
@export var zap_flicker_speed: float = 0.04

var is_active: bool = false
var trail_points: PackedVector2Array = PackedVector2Array()
var last_point: Vector2 = Vector2.ZERO
var target: Node2D = null
var zap_timer: float = 0.0
var current_alpha: float = 1.0
var lingering_zaps: Array = []

@onready var trail_line: Line2D = $TrailLine
@onready var glow_line: Line2D = $GlowLine
@onready var zap_container: Node2D = $ZapContainer
@onready var zap_particles: GPUParticles2D = $ZapParticles

func _ready() -> void:
	_setup_trail_line()
	_setup_glow_line()
	_setup_zap_particles()

func _setup_trail_line() -> void:
	if not trail_line:
		return
	
	# Smooth width curve - gradual taper from start to end
	var width_curve = Curve.new()
	width_curve.add_point(Vector2(0.0, 0.85), 0, -0.3)  # Start slightly smaller
	width_curve.add_point(Vector2(0.2, 0.7), -0.2, -0.3)
	width_curve.add_point(Vector2(0.5, 0.45), -0.3, -0.3)
	width_curve.add_point(Vector2(0.8, 0.15), -0.2, -0.2)
	width_curve.add_point(Vector2(1.0, 0.0), -0.1, 0)  # Taper to nothing
	trail_line.width_curve = width_curve
	trail_line.width = trail_width
	
	# Gradient - fades to transparency
	var gradient = Gradient.new()
	gradient.set_color(0, trail_color)
	gradient.set_color(1, Color(trail_color.r, trail_color.g, trail_color.b, 0.0))
	trail_line.gradient = gradient
	
	# Additive blending material
	var mat = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	trail_line.material = mat
	
	trail_line.joint_mode = Line2D.LINE_JOINT_ROUND
	trail_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail_line.end_cap_mode = Line2D.LINE_CAP_ROUND

func _setup_glow_line() -> void:
	if not glow_line:
		return
	
	# Smooth glow curve matching main trail
	var width_curve = Curve.new()
	width_curve.add_point(Vector2(0.0, 0.8), 0, -0.2)
	width_curve.add_point(Vector2(0.3, 0.5), -0.2, -0.3)
	width_curve.add_point(Vector2(0.7, 0.2), -0.2, -0.2)
	width_curve.add_point(Vector2(1.0, 0.0), -0.1, 0)
	glow_line.width_curve = width_curve
	glow_line.width = trail_width * 2.0
	
	var glow_color = Color(trail_color.r, trail_color.g, trail_color.b, 0.35)
	var gradient = Gradient.new()
	gradient.set_color(0, glow_color)
	gradient.set_color(1, Color(glow_color.r, glow_color.g, glow_color.b, 0.0))
	glow_line.gradient = gradient
	
	var mat = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_line.material = mat
	
	glow_line.joint_mode = Line2D.LINE_JOINT_ROUND
	glow_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	glow_line.end_cap_mode = Line2D.LINE_CAP_ROUND

func _setup_zap_particles() -> void:
	if not zap_particles:
		return
	
	var mat = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	zap_particles.material = mat

func _process(delta: float) -> void:
	if is_active and target:
		_update_active_trail(delta)
	elif trail_points.size() > 0:
		_fade_out_trail(delta)

func _update_active_trail(delta: float) -> void:
	var current_pos = target.global_position
	
	# Add new point if moved enough distance
	if last_point == Vector2.ZERO or current_pos.distance_to(last_point) >= point_distance:
		trail_points.insert(0, current_pos)
		last_point = current_pos
		
		# Limit points
		if trail_points.size() > max_points:
			trail_points.resize(max_points)
	
	# Update first point to current position for smooth following
	if trail_points.size() > 0:
		trail_points[0] = current_pos
	
	_update_line_points()
	
	# Spawn zaps
	if zap_enabled:
		zap_timer -= delta
		if zap_timer <= 0:
			zap_timer = zap_interval
			_spawn_zap()

func _fade_out_trail(delta: float) -> void:
	current_alpha -= fade_speed * delta
	
	if current_alpha <= 0:
		trail_points.clear()
		current_alpha = 1.0
		_update_line_points()
		return
	
	# Remove points from end gradually
	if trail_points.size() > 0:
		var points_to_remove = ceili(delta * fade_speed * 3)
		for i in range(points_to_remove):
			if trail_points.size() > 0:
				trail_points.remove_at(trail_points.size() - 1)
	
	_update_line_points()
	
	# Update alpha on lines
	if trail_line:
		trail_line.modulate.a = current_alpha
	if glow_line:
		glow_line.modulate.a = current_alpha * 0.5

func _update_line_points() -> void:
	if trail_line:
		trail_line.clear_points()
		for point in trail_points:
			trail_line.add_point(to_local(point))
	
	if glow_line:
		glow_line.clear_points()
		for point in trail_points:
			glow_line.add_point(to_local(point))

func _spawn_zap() -> void:
	if trail_points.size() < 2:
		return
	
	# Pick random point along trail
	var idx = randi() % (trail_points.size() - 1)
	var start_pos = trail_points[idx]
	
	_create_zap_at_position(start_pos, false)

func _spawn_lingering_zap() -> void:
	if trail_points.size() < 2:
		return
	
	# Pick random point along trail for lingering zap
	var idx = randi() % trail_points.size()
	var start_pos = trail_points[idx]
	
	_create_zap_at_position(start_pos, true)

func _create_zap_at_position(start_pos: Vector2, is_lingering: bool) -> void:
	# Create jagged lightning zap
	var zap_line = Line2D.new()
	zap_container.add_child(zap_line)
	
	# Zap visual setup - thinner lines
	var base_width = 1.2 if is_lingering else 1.5
	zap_line.width = base_width
	zap_line.default_color = zap_color
	
	var mat = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	zap_line.material = mat
	
	# Generate jagged path
	var zap_length = randf_range(zap_length_min, zap_length_max)
	if is_lingering:
		zap_length *= 1.3  # Lingering zaps are slightly longer
	
	var angle = randf() * TAU
	var current = to_local(start_pos)
	zap_line.add_point(current)
	
	var segment_length = zap_length / zap_segments
	for i in range(zap_segments):
		# Add randomness to angle for jagged effect
		angle += randf_range(-PI / 2.5, PI / 2.5)
		current += Vector2(cos(angle), sin(angle)) * segment_length
		zap_line.add_point(current)
	
	# Emit spark particles at zap end
	if zap_particles:
		zap_particles.global_position = to_global(current)
		zap_particles.restart()
	
	if is_lingering:
		# Animated flickering zap
		_animate_lingering_zap(zap_line, start_pos)
	else:
		# Quick fade for active zaps
		var tween = create_tween()
		tween.tween_property(zap_line, "modulate:a", 0.0, 0.12).set_ease(Tween.EASE_IN)
		tween.tween_callback(zap_line.queue_free)

func _animate_lingering_zap(zap_line: Line2D, origin_pos: Vector2) -> void:
	lingering_zaps.append(zap_line)
	
	var elapsed = 0.0
	var flicker_timer = 0.0
	
	# Create a tween for the overall fade
	var fade_tween = create_tween()
	fade_tween.tween_property(zap_line, "modulate:a", 0.0, zap_linger_time).set_ease(Tween.EASE_IN)
	fade_tween.tween_callback(func():
		if is_instance_valid(zap_line):
			lingering_zaps.erase(zap_line)
			zap_line.queue_free()
	)
	
	# Animate the zap path - regenerate points periodically for "crackling" effect
	while elapsed < zap_linger_time and is_instance_valid(zap_line):
		flicker_timer += get_process_delta_time()
		elapsed += get_process_delta_time()
		
		if flicker_timer >= zap_flicker_speed:
			flicker_timer = 0.0
			_regenerate_zap_path(zap_line, origin_pos)
		
		await get_tree().process_frame

func _regenerate_zap_path(zap_line: Line2D, origin_pos: Vector2) -> void:
	if not is_instance_valid(zap_line):
		return
	
	zap_line.clear_points()
	
	var zap_length = randf_range(zap_length_min, zap_length_max) * 1.3
	var angle = randf() * TAU
	var current = to_local(origin_pos)
	zap_line.add_point(current)
	
	var segment_length = zap_length / zap_segments
	for i in range(zap_segments):
		angle += randf_range(-PI / 2.5, PI / 2.5)
		current += Vector2(cos(angle), sin(angle)) * segment_length
		zap_line.add_point(current)

func start_trail(target_node: Node2D) -> void:
	target = target_node
	is_active = true
	trail_points.clear()
	last_point = Vector2.ZERO
	current_alpha = 1.0
	zap_timer = 0.0
	lingering_zaps.clear()
	
	if trail_line:
		trail_line.modulate.a = 1.0
	if glow_line:
		glow_line.modulate.a = 1.0

func stop_trail() -> void:
	is_active = false
	
	# Spawn lingering zaps along the trail path
	if zap_enabled and trail_points.size() >= 2:
		var num_lingering = randi_range(2, 3)
		for i in range(num_lingering):
			_spawn_lingering_zap()
