extends Area2D

@export var lift_amount: float = 96.0
@export var lift_time: float = 0.12

func _ready():
	body_entered.connect(_on_body_entered)

func _on_body_entered(body):
	if body.is_in_group("player"):
		if body.has_method("die_with_lift"):
			body.die_with_lift(lift_amount, lift_time)
		elif body.has_method("die"):
			body.die()
