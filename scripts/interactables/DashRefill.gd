extends Area2D

@export var respawn_time: float = 3.0
@export var bob_amplitude: float = 4.0
@export var bob_speed: float = 2.2
@export var jitter_amplitude: float = 0.8
@export var jitter_speed: float = 18.0
@onready var sprite = $Sprite2D
@onready var outlineSprite = $OutlineSprite2D
@onready var collider = $CollisionShape2D

var is_active = true
var base_sprite_pos = Vector2.ZERO
var bob_time = 0.0
var jitter_time = 0.0
var jitter_offset = 0.0
var rng = RandomNumberGenerator.new()

func _ready():
	body_entered.connect(_on_body_entered)
	if sprite:
		base_sprite_pos = sprite.position
	rng.randomize()

func _process(delta):
	if not sprite:
		return
	bob_time += delta * bob_speed
	jitter_time += delta * jitter_speed
	if jitter_time >= 1.0:
		jitter_time = 0.0
		jitter_offset = rng.randf_range(-jitter_amplitude, jitter_amplitude)
	var bob = sin(bob_time) * bob_amplitude
	sprite.position = base_sprite_pos + Vector2(0.0, bob + jitter_offset)

func _on_body_entered(body):
	if is_active and body.is_in_group("player") and body.has_method("refill_dash"):
		AudioManager.play_random_sfx([
			"refill_01",
			"refill_02",
			"refill_03",
			"refill_04",
			"refill_05",
			"refill_06",
			"refill_07"
		], 6.0)
		body.refill_dash()
		_deactivate()

func _deactivate():
	is_active = false
	sprite.visible = false
	outlineSprite.visible = true
	collider.set_deferred("disabled", true)
	
	await get_tree().create_timer(respawn_time).timeout
	
	_activate()

func _activate():
	is_active = true
	sprite.visible = true
	outlineSprite.visible = false
	collider.set_deferred("disabled", false)
	
	# Optional: Spawn effect or animation
	var tween = create_tween()
	sprite.scale = Vector2.ZERO
	tween.tween_property(sprite, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
