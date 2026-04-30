extends Area2D

func _ready():
	# Animation is handled by the sprite
	if $Sprite2D.has_method("play"):
		$Sprite2D.play("default")
