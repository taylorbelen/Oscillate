extends CharacterBody2D

# --- Constants (Tuned for Godot 4 snappy feel) ---
const ACCELERATION = 2500.0
const MAX_SPEED = 450.0 
const LIMIT_SPEED_Y = 1200.0
const JUMP_HEIGHT = -650.0
const MIN_JUMP_HEIGHT = -250.0
const MAX_COYOTE_TIME = 0.1 # Seconds
const JUMP_BUFFER_TIME = 0.15
const WALL_JUMP_AMOUNT = 400.0
const WALL_JUMP_TIME = 0.1
const WALL_SLIDE_FACTOR = 0.5
const GRAVITY = 1800.0
const DASH_SPEED = 900.0

@export var world_left_boundary_x: float = 0.0
@export var wall_climb_buffer: float = 4.0
@export var wall_climb_speed: float = 180.0
@export var stamina_max: float = 100.0
@export var stamina_drain_rate: float = 30.0
@export var stamina_regen_rate: float = 40.0

# --- State Variables ---
var axis = Vector2()
var coyoteTimer = 0.0
var jumpBufferTimer = 0.0
var dashTime = 0.0
var was_in_air = false

var spriteColor = "red"
var canJump = false
var isDashing = false
var hasDashed = false
var isGrabbing = false
var wallSliding = false
var base_rotatable_scale = Vector2.ONE
var base_rotatable_pos = Vector2.ZERO
var base_sprite_modulate = Color(1, 1, 1, 1)
var run_dust_timer = 0.0
var wall_dust_timer = 0.0
var stamina = 0.0
var stamina_bar_width = 0.0
var dash_enabled = false
var dash_trail: Node2D = null

const DASH_TRAIL_SCENE = preload("res://scenes/effects/DashTrail.tscn")

@onready var anim = $AnimationPlayer
@onready var rotatable = $Rotatable
@onready var sprite = $Rotatable/Sprite
@onready var collider = $CollisionShape2D
@onready var wall_ray = $Rotatable/RayCast2D
@onready var shake_camera = get_tree().current_scene.get_node_or_null("ShakeCamera2D")
@onready var dash_particles: GPUParticles2D = get_node_or_null("DashParticles")
@onready var run_dust_particles: GPUParticles2D = get_node_or_null("RunDustParticles")
@onready var wall_dust_particles: GPUParticles2D = get_node_or_null("WallDustParticles")
@onready var landing_dust_particles: GPUParticles2D = get_node_or_null("LandingDustParticles")
@onready var spawn_sprite = $SpawnSprite
@onready var stamina_bar = $StaminaUI/Bar
@onready var stamina_fill = $StaminaUI/Bar/Fill

var is_spawning = false
var is_dead = false
var is_interacting = false  # Set by external systems like NPCs to block input

func _ready():
	base_rotatable_scale = rotatable.scale
	base_rotatable_pos = rotatable.position
	respawn_point = global_position # Set initial respawn point
	dash_enabled = false
	
	# --- Platform & Physics Settings ---
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	floor_snap_length = 16.0
	floor_constant_speed = true
	platform_on_leave = PLATFORM_ON_LEAVE_ADD_VELOCITY
	platform_floor_layers = 4294967295 # Check all layers for platforms
	
	var mgr = get_tree().current_scene.get_node_or_null("RoomManager")
	if mgr:
		respawn_room_path = mgr.current_room_path
	if sprite:
		base_sprite_modulate = sprite.modulate
	
	# Initialize dash trail
	_setup_dash_trail()
	
	randomize()
	add_to_group("player")
	stamina = stamina_max
	stamina_bar_width = stamina_bar.size.x
	_update_stamina_ui()
	
	# 1. Initial Blackout Sequence
	if ScreenTransition:
		is_spawning = true
		if ScreenTransition.fade_on_next_scene:
			ScreenTransition.fade_on_next_scene = false
			await ScreenTransition.fade_from_black(0.5)
		ScreenTransition.color_rect.material.set_shader_parameter("circle_size", 2.0)
		await get_tree().process_frame
		var screen_center = get_global_transform_with_canvas().origin / get_viewport_rect().size
		await ScreenTransition.wipe_in(0.6, screen_center, 0.15)
		#await get_tree().create_timer(1.5).timeout
		await play_spawn_animation()
		await ScreenTransition.wipe_out(0.8, screen_center)
	else:
		play_spawn_animation()

func _physics_process(delta):
	# 1. Gravity Logic (Falls faster than it rises for weight)
	if !is_on_floor() and !isDashing and !isGrabbing:
		var current_gravity = GRAVITY
		if velocity.y > 0: current_gravity *= 1.5 # Heavy fall
		velocity.y = move_toward(velocity.y, LIMIT_SPEED_Y, current_gravity * delta)

	if is_dead:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if is_spawning:
		axis = Vector2.ZERO
		move_and_slide()
		return

	if is_interacting:
		axis = Vector2.ZERO
		move_and_slide()
		return

	getInputAxis()
	handle_dash(delta)
	handle_wall_slide(delta)
	_update_stamina(delta)
	
	if !isDashing:
		horizontal_movement(delta)
	
	handle_jump_logic(delta)
	
	handle_landing_effects()
	move_and_slide()
	update_animations(delta)
	_handle_run_dust(delta)

func horizontal_movement(delta):
	if axis.x != 0:
		velocity.x = move_toward(velocity.x, axis.x * MAX_SPEED, ACCELERATION * delta)
		rotatable.scale.x = sign(axis.x) * abs(rotatable.scale.x)
	else:
		velocity.x = move_toward(velocity.x, 0, ACCELERATION * delta)

func handle_jump_logic(delta):
	if is_on_floor():
		canJump = true
		coyoteTimer = MAX_COYOTE_TIME
		if hasDashed:
			hasDashed = false
			_flash_sprite(0.15, Color(2.0, 2.0, 2.0, 1))  # Bright white flash
	else:
		coyoteTimer -= delta
		if coyoteTimer <= 0: canJump = false

	if Input.is_action_just_pressed("jump"):
		jumpBufferTimer = JUMP_BUFFER_TIME
	
	jumpBufferTimer -= delta

	if jumpBufferTimer > 0 and canJump:
		execute_jump()

	# Variable Jump Height
	if Input.is_action_just_released("jump") and velocity.y < MIN_JUMP_HEIGHT:
		velocity.y = MIN_JUMP_HEIGHT

func execute_jump():
	velocity.y = JUMP_HEIGHT
	jumpBufferTimer = 0
	canJump = false
	
	if wallSliding:
		if rotatable.scale.x > 0:
			AudioManager.play_sfx("jump_wall_right")
		else:
			AudioManager.play_sfx("jump_wall_left")
	else:
		AudioManager.play_sfx_with_pitch("jump")
		
	# Stretch effect
	apply_squash_stretch(0.8, 1.2)
	_spawn_ground_dust(4)

func handle_landing_effects():
	if is_on_floor() and was_in_air:
		apply_squash_stretch(1.3, 0.7) # Squash effect
		
		# Randomized landing sound
		var is_on_platform = false
		var is_on_asphalt = false
		for i in get_slide_collision_count():
			var collision = get_slide_collision(i)
			if collision.get_collider().is_in_group("moving_platform"):
				is_on_platform = true
				break
			var collider = collision.get_collider()
			if collider and "collision_layer" in collider:
				if (collider.collision_layer & (1 << 1)) != 0:
					is_on_platform = true
					break
			if collider and collider.has_method("get_cell_tile_data") and collider.has_method("local_to_map"):
				var local_pos = collider.to_local(collision.get_position())
				var cell = collider.local_to_map(local_pos)
				var tile_data = collider.get_cell_tile_data(cell)
				if tile_data and tile_data.get_collision_polygons_count(1) > 0:
					is_on_asphalt = true
					break
				elif tile_data and tile_data.get_collision_polygons_count(2) > 0:
					is_on_platform = true
					break
				
		if is_on_platform:
			AudioManager.play_random_sfx(["land_platform_01", "land_platform_02", "land_platform_03", "land_platform_04", "land_platform_05"])
		elif is_on_asphalt:
			AudioManager.play_random_sfx(["land_00_asphalt_01", "land_00_asphalt_02", "land_00_asphalt_03", "land_00_asphalt_04", "land_00_asphalt_05"])
		else:
			AudioManager.play_random_sfx(["land_01", "land_02", "land_03", "land_04"])
			
		if shake_camera:
			shake_camera.add_screen_shake(0.15, Vector2.DOWN)
		_spawn_landing_dust(10)
	was_in_air = !is_on_floor()

func handle_dash(delta):
	if not dash_enabled:
		return
	if Input.is_action_just_pressed("dash") and !hasDashed:
		var dash_dir = _get_dash_direction()
		velocity = dash_dir * DASH_SPEED
		
		isDashing = true
		hasDashed = true
		dashTime = 0.2
		
		# Play directional dash sound
		if dash_dir.x < 0:
			AudioManager.play_sfx("dash_left")
		else:
			AudioManager.play_sfx("dash_right")
			
		apply_squash_stretch(1.5, 0.5) # Dash stretch
		_flash_sprite(0.12, Color(1.2, 1.2, 1.4, 1))
		if shake_camera:
			shake_camera.add_screen_shake(0.5, -dash_dir)
		_spawn_dash_particles()
		_start_dash_trail()

	if isDashing:
		dashTime -= delta
		if dashTime <= 0:
			isDashing = false
			velocity *= 0.5 # Braking friction after dash
			_stop_dash_trail()



func enable_dash() -> void:
	dash_enabled = true

func disable_dash() -> void:
	dash_enabled = false
	isDashing = false
	hasDashed = false
	_stop_dash_trail()

func _setup_dash_trail() -> void:
	if DASH_TRAIL_SCENE:
		dash_trail = DASH_TRAIL_SCENE.instantiate()
		get_parent().call_deferred("add_child", dash_trail)

func _start_dash_trail() -> void:
	if dash_trail and dash_trail.has_method("start_trail"):
		dash_trail.start_trail(self)

func _stop_dash_trail() -> void:
	if dash_trail and dash_trail.has_method("stop_trail"):
		dash_trail.stop_trail()

func handle_wall_slide(delta):
	# Only slide if we are touching a wall and in the air
	if wall_ray.is_colliding() and !is_on_floor():
		var hit_point = wall_ray.get_collision_point()
		if hit_point.x <= world_left_boundary_x + wall_climb_buffer:
			wallSliding = false
			isGrabbing = false
			return
		
		wallSliding = true # This triggers the animation state
		var wall_collider = wall_ray.get_collider()
		var wall_platform_vel = Vector2.ZERO
		var is_wall_moving_platform = false
		if wall_collider and wall_collider.is_in_group("moving_platform"):
			is_wall_moving_platform = true
			if wall_collider is AnimatableBody2D:
				wall_platform_vel = wall_collider.constant_linear_velocity
		
		var wants_grab = Input.is_action_pressed("grab") and stamina > 0.0
		if wants_grab:
			isGrabbing = true
			# Control vertical movement on the wall
			if abs(axis.y) > 0.1:
				velocity.y = axis.y * wall_climb_speed
				stamina = max(0.0, stamina - stamina_drain_rate * delta)
			else:
				velocity.y = wall_platform_vel.y if is_wall_moving_platform else 0.0
		else:
			isGrabbing = false
			if velocity.y > 0:
				velocity.y *= WALL_SLIDE_FACTOR
		
		# Wall Jump logic
		if Input.is_action_just_pressed("jump"):
			execute_jump()
			velocity.x = -rotatable.scale.x * WALL_JUMP_AMOUNT
			# execute_jump already handles the SFX logic for wall jump
			rotatable.scale.x *= -1
			wallSliding = false # Immediately exit wall state on jump
		_flash_sprite(0.1, Color(1.1, 1.1, 1.2, 1))
	else:
		wallSliding = false
		isGrabbing = false

func _update_stamina(delta: float) -> void:
	if !isGrabbing:
		var regen = stamina_regen_rate
		if is_on_floor():
			regen *= 1.5
		stamina = min(stamina_max, stamina + regen * delta)
	_update_stamina_ui()

func _update_stamina_ui() -> void:
	if stamina_bar_width <= 0.0:
		return
	var ratio = clamp(stamina / stamina_max, 0.0, 1.0)
	stamina_fill.size.x = stamina_bar_width * ratio

func update_animations(delta):
	# 1. Wall/Climb States (Highest Priority)
	if wallSliding:
		anim.speed_scale = 1.0
		if isGrabbing:
			if abs(axis.y) > 0.1:
				anim.play(spriteColor + "Climb")
				anim.speed_scale = 1.5 # Move arms faster when actually moving up/down
			else:
				anim.pause() # Static frame while holding onto the wall
		else:
			anim.play(spriteColor + "Wall Slide")
			
	# 2. Air States
	elif !is_on_floor():
		anim.speed_scale = 1.0
		var anim_name = "Jump" if velocity.y < 0 else "Fall"
		anim.play(spriteColor + anim_name)
		
	# 3. Ground States
	elif is_on_floor():
		if abs(velocity.x) > 10:
			# Dynamic run speed based on velocity
			anim.speed_scale = abs(velocity.x) / 300.0
			anim.play(spriteColor + "Run")
		else:
			anim.speed_scale = 1.0
			anim.play(spriteColor + "Idle")

func _handle_run_dust(delta: float) -> void:
	if is_on_floor() and abs(velocity.x) > 80 and !isDashing:
		run_dust_timer -= delta
		if run_dust_timer <= 0.0:
			run_dust_timer = 0.12
			_spawn_ground_dust(3, true)
	else:
		run_dust_timer = 0.0

	if wallSliding and wall_ray.is_colliding():
		wall_dust_timer -= delta
		if wall_dust_timer <= 0.0:
			wall_dust_timer = 0.12
			_spawn_wall_dust(2)
	else:
		wall_dust_timer = 0.0

# --- Visual Polish Helpers ---

func apply_squash_stretch(x: float, y: float):
	var tween = create_tween()
	var base_x = abs(base_rotatable_scale.x)
	var base_y = abs(base_rotatable_scale.y)
	var collider_height = 0.0
	if collider and collider.shape is RectangleShape2D:
		collider_height = collider.shape.size.y
	var squash_amount = max(0.0, 1.0 - y)
	var offset_y = (collider_height * base_y * squash_amount) * 0.5
	# Apply squash
	tween.tween_property(rotatable, "scale", Vector2(sign(rotatable.scale.x) * base_x * x, base_y * y), 0.1)
	tween.parallel().tween_property(rotatable, "position", base_rotatable_pos + Vector2(0, offset_y), 0.1)
	# Return to normal
	tween.tween_property(rotatable, "scale", Vector2(sign(rotatable.scale.x) * base_x, base_y), 0.1)
	tween.parallel().tween_property(rotatable, "position", base_rotatable_pos, 0.1)

func _spawn_ground_dust(count: int, directional: bool = false) -> void:
	var origin = _get_foot_position()
	var dir = Vector2.UP
	if directional and velocity.x != 0:
		dir = Vector2(-sign(velocity.x), -0.2).normalized()
	_emit_particles(run_dust_particles, origin, dir, count)

func _spawn_wall_dust(count: int) -> void:
	var origin = wall_ray.get_collision_point()
	var normal = wall_ray.get_collision_normal()
	if origin == Vector2.ZERO:
		origin = global_position
	if normal == Vector2.ZERO:
		normal = Vector2.RIGHT
	_emit_particles(wall_dust_particles, origin, normal, count)

func _spawn_landing_dust(count: int) -> void:
	var origin = _get_foot_position()
	_emit_particles(landing_dust_particles, origin, Vector2.UP, count)

func _emit_particles(particles: GPUParticles2D, origin: Vector2, direction: Vector2, count: int) -> void:
	if particles == null:
		return
	var material = particles.process_material
	if material is ParticleProcessMaterial:
		var dir = direction.normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.RIGHT
		material.direction = Vector3(dir.x, dir.y, 0)
	particles.amount = count
	particles.global_position = origin
	particles.restart()

func _get_foot_position() -> Vector2:
	var half_height = 0.0
	if collider and collider.shape is RectangleShape2D:
		half_height = collider.shape.size.y * 0.5 * global_scale.y
	return global_position + Vector2(0, half_height)

func _flash_sprite(duration: float, color: Color) -> void:
	if not sprite:
		return
	var tween = create_tween()
	sprite.modulate = color
	tween.tween_property(sprite, "modulate", base_sprite_modulate, duration)

func _spawn_dash_particles() -> void:
	if dash_particles == null:
		return
	var material = dash_particles.process_material
	if material is ParticleProcessMaterial:
		material.direction = Vector3(sign(-(rotatable.scale.x)), 0, 0)
	dash_particles.global_position = global_position
	dash_particles.restart()

func getInputAxis():
	axis = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

func _get_dash_direction() -> Vector2:
	var input_dir = axis
	if input_dir == Vector2.ZERO:
		return Vector2(sign(rotatable.scale.x), 0)
	var step = PI / 4.0
	var angle = input_dir.angle()
	var snapped = round(angle / step) * step
	return Vector2(cos(snapped), sin(snapped)).normalized()

# --- Respawn & Powerup Logic ---

var respawn_point = Vector2.ZERO
var respawn_room_path: NodePath

func update_respawn_point(pos: Vector2, room_path: NodePath = NodePath()) -> void:
	respawn_point = pos
	if not room_path.is_empty():
		respawn_room_path = room_path
	# Optional: Visual feedback for checkpoint activation

func die() -> void:
	if is_dead or is_spawning: return
	is_dead = true
	velocity = Vector2.ZERO
	_stop_dash_trail()
	isDashing = false
	hasDashed = false
	wallSliding = false
	isGrabbing = false
	await _death_sequence()

func die_with_lift(lift_amount: float = 64.0, lift_time: float = 0.12) -> void:
	if is_dead or is_spawning: return
	is_dead = true
	velocity = Vector2.ZERO
	_stop_dash_trail()
	isDashing = false
	hasDashed = false
	wallSliding = false
	isGrabbing = false
	var tween = create_tween()
	tween.tween_property(self, "global_position", global_position + Vector2(0, -lift_amount), lift_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tween.finished
	await _death_sequence()

func _death_sequence() -> void:
	# 1. Freeze player (already done with is_dead = true and velocity = 0)
	_stop_dash_trail()
	
	# 2. Play predeath sound + flash player
	AudioManager.play_sfx("predeath")
	_flash_sprite(0.3, Color(2.0, 0.5, 0.5, 1))  # Red-white flash
	if shake_camera:
		shake_camera.add_screen_shake(0.7)
	await get_tree().create_timer(0.3).timeout  # Wait for flash
	
	# 3. Hide player sprite
	sprite.visible = false
	
	# 4. Play death warp animation + death sound
	if anim.has_animation("death_warp"):
		anim.play("death_warp")
		AudioManager.play_sfx("death")
		await anim.animation_finished
	
	# 2. Vertical Wipe Down
	if ScreenTransition:
		await ScreenTransition.wipe_down(0.5)
	
	# 3. Short Delay during blackout
	await get_tree().create_timer(0.5).timeout
	
	# 4. Reposition Player & Room
	if respawn_point != Vector2.ZERO:
		global_position = respawn_point
		velocity = Vector2.ZERO
		isDashing = false
		wallSliding = false
		isGrabbing = false
		hasDashed = false
		sprite.modulate = base_sprite_modulate
		sprite.visible = false  # Show sprite again
		
		var mgr = get_tree().current_scene.get_node_or_null("RoomManager")
		if mgr and not respawn_room_path.is_empty():
			mgr.request_transition(respawn_room_path)

		if shake_camera:
			shake_camera.add_screen_shake(0.5)
		
		# 5. Vertical Wipe Up (Reveal)
		if ScreenTransition:
			await ScreenTransition.wipe_up(0.5)
		
		# 6. Short Delay after reveal before spawn
		await get_tree().create_timer(0.3).timeout
		
		is_dead = false
		# Play revive sound before spawn animation
		AudioManager.play_sfx("revive")
		await play_spawn_animation()
	else:
		get_tree().reload_current_scene()

func refill_dash() -> void:
	hasDashed = false
	spriteColor = "red" # Reset to normal color
	_flash_sprite(0.2, Color(0.5, 1.0, 0.5, 1.0)) # Green flash

func play_spawn_animation():
	is_spawning = true
	velocity = Vector2.ZERO
	
	# Start above and drop down
	var drop_height = 64.0
	var drop_duration = 0.3
	global_position.y -= drop_height
	
	# Play revive sound at the start of spawn (for initial spawn too)
	AudioManager.play_sfx("revive")
	
	if anim.has_animation("spawn_warp"):
		anim.play("spawn_warp")
		
		# Drop down with gravity-like ease
		var drop_tween = create_tween()
		drop_tween.tween_property(self, "global_position:y", global_position.y + drop_height, drop_duration)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		
		# Shake and squash on landing
		drop_tween.finished.connect(func():
			apply_squash_stretch(1.3, 0.7)
			AudioManager.play_random_sfx(["land_01", "land_02", "land_03", "land_04"])
		)
		
		await anim.animation_finished
	
	is_spawning = false
