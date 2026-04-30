@tool
extends RichTextEffect
class_name DropFadeEffect

# Syntax: [dropfade delay=0.1 speed=2.0 freq=5.0 height=10.0]Text[/dropfade]
var bbcode = "dropfade"

func _process_custom_fx(char_fx: CharFXTransform) -> bool:
	var delay = char_fx.env.get("delay", 0.02)
	var speed = char_fx.env.get("speed", 3.0)
	var height = char_fx.env.get("height", 15.0)
	
	# Calculate a time value for this specific character based on its index
	var char_time = char_fx.elapsed_time * speed - (char_fx.relative_index * delay)
	
	# Clamp time to [0, 1] range for the animation
	var t = clamp(char_time, 0.0, 1.0)
	
	# Animate Alpha (Color.a)
	char_fx.color.a *= t
	
	# Animate Position (Offset)
	# Drop down from top (negative y offset to 0)
	var offset_y = lerp(-height, 0.0, t)
	char_fx.offset.y += offset_y
	
	return true
