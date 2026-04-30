@tool
extends RichTextEffect
class_name VibrateEffect

# Syntax: [vibrate speed=10.0 magnitude=2.0][/vibrate]
var bbcode = "vibrate"

func _process_custom_fx(char_fx: CharFXTransform) -> bool:
	var speed = char_fx.env.get("speed", 15.0)
	var mag = char_fx.env.get("magnitude", 1.5)
	
	var offset = Vector2(
		sin(char_fx.elapsed_time * speed + char_fx.relative_index) * mag,
		cos(char_fx.elapsed_time * (speed * 1.1) + char_fx.relative_index) * mag
	)
	
	char_fx.offset += offset
	return true
