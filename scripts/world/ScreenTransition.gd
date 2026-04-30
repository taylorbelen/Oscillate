extends CanvasLayer

@onready var color_rect = $ColorRect

var skip_next_spawn_wipe = false
var fade_on_next_scene = false

func _ready():
	# Ensure the transition starts in a state that doesn't block the view 
	# unless we explicitly want a blackout at start.
	update_ratio()
	color_rect.material.set_shader_parameter("circle_size", 2.0)
	color_rect.material.set_shader_parameter("fade_alpha", 0.0)
	get_viewport().size_changed.connect(update_ratio)

func update_ratio():
	var size = get_viewport().get_visible_rect().size
	color_rect.material.set_shader_parameter("screen_ratio", size.x / size.y)

func wipe_in(duration: float = 0.5, center: Vector2 = Vector2(0.5, 0.5), target_size: float = 0.0):
	update_ratio()
	color_rect.material.set_shader_parameter("wipe_type", 0)
	color_rect.material.set_shader_parameter("center", center)
	color_rect.material.set_shader_parameter("fade_alpha", 1.0)
	var tween = create_tween()
	tween.tween_property(color_rect.material, "shader_parameter/circle_size", target_size, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween.finished

func wipe_out(duration: float = 0.5, center: Vector2 = Vector2(0.5, 0.5)):
	update_ratio()
	color_rect.material.set_shader_parameter("wipe_type", 0)
	color_rect.material.set_shader_parameter("center", center)
	color_rect.material.set_shader_parameter("fade_alpha", 1.0)
	var tween = create_tween()
	tween.tween_property(color_rect.material, "shader_parameter/circle_size", 2.0, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween.finished

func wipe_down(duration: float = 0.5):
	color_rect.material.set_shader_parameter("wipe_type", 1)
	color_rect.material.set_shader_parameter("vertical_progress", 0.0)
	color_rect.material.set_shader_parameter("fade_alpha", 1.0)
	var tween = create_tween()
	tween.tween_property(color_rect.material, "shader_parameter/vertical_progress", 1.0, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween.finished

func wipe_up(duration: float = 0.5):
	color_rect.material.set_shader_parameter("wipe_type", 1)
	color_rect.material.set_shader_parameter("fade_alpha", 1.0)
	var tween = create_tween()
	tween.tween_property(color_rect.material, "shader_parameter/vertical_progress", 0.0, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween.finished

func fade_to_black(duration: float = 0.5):
	color_rect.material.set_shader_parameter("wipe_type", 1)
	color_rect.material.set_shader_parameter("vertical_progress", 1.0)
	var tween = create_tween()
	tween.tween_property(color_rect.material, "shader_parameter/fade_alpha", 1.0, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween.finished

func fade_from_black(duration: float = 0.5):
	color_rect.material.set_shader_parameter("wipe_type", 1)
	color_rect.material.set_shader_parameter("vertical_progress", 1.0)
	var tween = create_tween()
	tween.tween_property(color_rect.material, "shader_parameter/fade_alpha", 0.0, duration)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tween.finished
