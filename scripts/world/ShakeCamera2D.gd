extends Camera2D
class_name ShakeCamera2D

@export var decay: float = 2.0  # Faster decay for snappiness
@export var max_offset: Vector2 = Vector2(25, 20) # Increased range
@export var max_roll: float = 0.05
@export var target_node: NodePath

var zoom_target: float = 1.0
var focus_override_pos: Vector2 = Vector2.ZERO
var is_focus_overridden: bool = false

var trauma: float = 0.0  
var trauma_power: float = 2.0
var recoil_vector: Vector2 = Vector2.ZERO # Directional kick

@onready var noise = FastNoiseLite.new()
var noise_y: float = 0

func _ready():
	noise.seed = randi()
	noise.frequency = 0.5
	make_current()

func add_screen_shake(amount: float, direction: Vector2 = Vector2.ZERO):
	trauma = min(trauma + amount, 1.0)
	if direction != Vector2.ZERO:
		# Kick the camera in the opposite direction of the impact (recoil)
		recoil_vector = direction.normalized() * amount * 1.5

func _process(delta: float):
	# Zoom smoothing
	zoom = zoom.lerp(Vector2.ONE * zoom_target, 5.0 * delta)

	if is_focus_overridden:
		global_position = global_position.lerp(focus_override_pos, 5.0 * delta)
	elif target_node:
		var target = get_node_or_null(target_node)
		if target:
			# Smooth follow for parallax effect
			global_position = global_position.lerp(target.global_position, 8.0 * delta)

	if trauma > 0:
		trauma = max(trauma - decay * delta, 0)
		shake()
	
	# Decay recoil independently
	recoil_vector = recoil_vector.move_toward(Vector2.ZERO, 3.0 * delta)
	
	if trauma == 0 and recoil_vector == Vector2.ZERO:
		offset = offset.lerp(Vector2.ZERO, 0.1)
		rotation = lerp(rotation, 0.0, 0.1)

func shake():
	var amount = pow(trauma, trauma_power)
	noise_y += 10.0
	
	rotation = max_roll * amount * noise.get_noise_2d(0, noise_y)
	
	# Combine noise shake with directional recoil
	var noise_x = max_offset.x * amount * noise.get_noise_2d(100, noise_y)
	var noise_y_val = max_offset.y * amount * noise.get_noise_2d(200, noise_y)
	
	offset.x = noise_x + (recoil_vector.x * max_offset.x)
	offset.y = noise_y_val + (recoil_vector.y * max_offset.y)
