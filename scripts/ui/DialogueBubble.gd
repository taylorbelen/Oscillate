extends CanvasLayer

@onready var label = $Control/Background/MarginContainer/Label
@onready var background: NinePatchRect = $Control/Background
@onready var indicator = $Control/Background/NextIndicator

var _indicator_base_pos: Vector2
var _wipe_tween: Tween
var _image_fade_tween: Tween

func _ready() -> void:
	visible = false
	if indicator:
		_indicator_base_pos = indicator.position
		_start_indicator_bob()
	background.scale.y = 0
	label.self_modulate.a = 1.0

func _start_indicator_bob() -> void:
	var tween = create_tween().set_loops()
	tween.tween_property(indicator, "position:y", _indicator_base_pos.y + 10, 1)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(indicator, "position:y", _indicator_base_pos.y, 1)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func display_text(text: String, has_more: bool = false) -> void:
	if not visible:
		label.text = "[dropfade]" + text + "[/dropfade]"
		visible = true
		_play_wipe(true)
		_animate_images_fade()
	else:
		# Quick wipe out and back in for line transitions
		await _play_wipe(false)
		label.text = "[dropfade]" + text + "[/dropfade]"
		_play_wipe(true)
		_animate_images_fade()
		
	if indicator:
		indicator.visible = has_more

func _animate_images_fade() -> void:
	if _image_fade_tween:
		_image_fade_tween.kill()
	
	label.self_modulate.a = 0.0
	_image_fade_tween = create_tween()
	_image_fade_tween.tween_property(label, "self_modulate:a", 1.0, 0.5)\
		.set_trans(Tween.TRANS_CUBIC)\
		.set_ease(Tween.EASE_OUT)

func _play_wipe(opening: bool) -> void:
	if _wipe_tween:
		_wipe_tween.kill()
	
	background.pivot_offset = background.size / 2
	
	_wipe_tween = create_tween()
	var target_scale = 1.0 if opening else 0.0
	var speed = 0.25 if opening else 0.15 # Faster closing
	
	_wipe_tween.tween_property(background, "scale:y", target_scale, speed)\
		.set_trans(Tween.TRANS_QUART)\
		.set_ease(Tween.EASE_OUT)
		
	await _wipe_tween.finished

func clear() -> void:
	if _wipe_tween:
		_wipe_tween.kill()
	if _image_fade_tween:
		_image_fade_tween.kill()
	
	label.text = ""
	label.self_modulate.a = 1.0
	visible = false
	background.scale.y = 0 # Reset for next time
	if indicator:
		indicator.visible = false
