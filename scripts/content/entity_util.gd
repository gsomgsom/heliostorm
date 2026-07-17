class_name EntityUtil
extends RefCounted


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
