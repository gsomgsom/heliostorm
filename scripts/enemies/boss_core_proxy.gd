extends Area2D
## Attached to boss core Area2D to receive apply_damage from projectiles.


func is_damageable() -> bool:
	var boss = get_meta("boss", null)
	return boss != null and boss.has_method("is_core_vulnerable") and boss.is_core_vulnerable()


func apply_damage(amount: float) -> bool:
	var boss = get_meta("boss", null)
	if boss and boss.has_method("apply_core_damage"):
		return bool(boss.apply_core_damage(amount))
	return false
