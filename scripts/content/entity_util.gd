class_name EntityUtil
extends RefCounted


## Enemy/boss bullets speed up with level difficulty (capped to stay dodgeable).
static func difficulty_proj_speed_mult(difficulty: float) -> float:
	return clampf(0.8 + 0.2 * difficulty, 0.9, 1.35)


## Attack cooldown divisor: higher difficulty shoots faster, gentle below 1.0.
static func difficulty_attack_rate(difficulty: float) -> float:
	return clampf(difficulty * 0.5 + 0.5, 0.85, 2.0)


static func ensure_circle_collision(node: CollisionObject2D, radius: float) -> CollisionShape2D:
	var cs := node.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null:
		cs = CollisionShape2D.new()
		cs.name = "CollisionShape2D"
		node.add_child(cs)
	var shape := CircleShape2D.new()
	shape.radius = radius
	cs.shape = shape
	return cs
