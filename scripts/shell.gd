extends Node2D
## Танковый снаряд / ракета РПГ: летит, на попадании или в конце пути взрывается (урон по площади).

var battle
var velocity := Vector2.ZERO
var damage := 160.0
var radius := 110.0
var max_dist := 1000.0
var origin := Vector2.INF
var travelled := 0.0


func _physics_process(delta: float) -> void:
	var from := global_position
	if origin != Vector2.INF:
		from = origin
		origin = Vector2.INF
	var to := global_position + velocity * delta
	var q := PhysicsRayQueryParameters2D.create(from, to, 1 | 4)
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var col = hit.get("collider")
		if col != null and col.is_in_group("vehicles"):
			pass  # свой танк не взрываем
		else:
			var hp: Vector2 = hit["position"]
			_explode(hp - velocity.normalized() * 6.0)
			return
	travelled += global_position.distance_to(to)
	global_position = to
	if travelled > max_dist:
		_explode(global_position)
	queue_redraw()


func _explode(at: Vector2) -> void:
	battle.explode(at, radius, damage)
	queue_free()


func _draw() -> void:
	var back := -velocity.normalized()
	draw_line(back * 40.0, Vector2.ZERO, Color(1.0, 0.8, 0.4, 0.45), 6.0)
	draw_line(back * 18.0, Vector2.ZERO, Color(1.0, 1.0, 0.8, 0.9), 3.0)
	draw_circle(Vector2.ZERO, 5.0, Color(1.0, 0.75, 0.3))
