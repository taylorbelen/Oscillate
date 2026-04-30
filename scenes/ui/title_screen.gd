extends Control

@onready var title_texture = $TextureRect
@onready var buttons = $VBoxContainer.get_children()
@onready var lights = $BackgroundLights.get_children()

var button_tweens = {}
var pulse_time = 0.0
var light_pulse_offsets = []

func _ready():
	AudioManager.play_bgm("mainmenu")
	setup_button_effects()
	setup_lights()
	start_animations()

func _process(delta):
	pulse_time += delta
	
	# Sync with music beat (approximate 120 BPM = 0.5s per beat)
	var beat_pulse = abs(sin(pulse_time * 4.0)) * 0.15 + 0.85
	if title_texture and title_texture.material:
		title_texture.material.set_shader_parameter("glow_intensity", beat_pulse * 1.5)
	
	# Animate lights
	animate_lights(delta)

func setup_lights():
	# Randomize pulse offsets for each light
	for i in range(lights.size()):
		light_pulse_offsets.append(randf() * TAU)

func animate_lights(delta):
	for i in range(lights.size()):
		if lights[i] is PointLight2D:
			var pulse = sin(pulse_time * 2.0 + light_pulse_offsets[i]) * 0.3 + 0.7
			lights[i].energy = pulse

func setup_button_effects():
	for button in buttons:
		if button is Button:
			# Set pivot to center of button
			button.pivot_offset = button.size / 2
			button.mouse_entered.connect(_on_button_hover.bind(button))
			button.mouse_exited.connect(_on_button_unhover.bind(button))
			# Set initial modulate
			button.modulate = Color(1, 1, 1, 0.7)

func start_animations():
	# Fade in buttons
	for i in range(buttons.size()):
		if buttons[i] is Button:
			buttons[i].modulate.a = 0
			var tween = create_tween()
			tween.set_ease(Tween.EASE_OUT)
			tween.set_trans(Tween.TRANS_CUBIC)
			tween.tween_property(buttons[i], "modulate:a", 0.7, 0.6).set_delay(0.5 + i * 0.15)

func _on_button_hover(button: Button):
	# Cancel existing tween if any
	if button in button_tweens and button_tweens[button]:
		button_tweens[button].kill()
	
	# Create hover animation
	var tween = create_tween()
	tween.set_parallel(true)
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(button, "modulate", Color(0.3, 0.8, 1.0, 1.0), 0.2)
	tween.tween_property(button, "scale", Vector2(1.05, 1.05), 0.2)
	button_tweens[button] = tween

func _on_button_unhover(button: Button):
	# Cancel existing tween if any
	if button in button_tweens and button_tweens[button]:
		button_tweens[button].kill()
	
	# Create unhover animation
	var tween = create_tween()
	tween.set_parallel(true)
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(button, "modulate", Color(1, 1, 1, 0.7), 0.2)
	tween.tween_property(button, "scale", Vector2(1.0, 1.0), 0.2)
	button_tweens[button] = tween

func _on_button_pressed() -> void:
	if ScreenTransition:
		ScreenTransition.fade_on_next_scene = true
		await ScreenTransition.fade_to_black(0.5)
	get_tree().change_scene_to_file("res://scenes/world/world.tscn")

func _on_button_3_pressed() -> void:
	get_tree().quit()
