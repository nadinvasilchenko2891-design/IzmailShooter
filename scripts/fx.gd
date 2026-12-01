extends Node2D
## Расходящаяся ударная волна (для суперспособностей).

var max_radius := 200.0
var color := Color.WHITE
var duration := 0.5
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	if t >= duration:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := clampf(t / duration, 0.0, 1.0)
	var r := max_radius * (0.25 + 0.75 * k)
	draw_circle(Vector2.ZERO, r, Color(color, 0.25 * (1.0 - k)))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(color, 0.9 * (1.0 - k)), 10.0)
	draw_arc(Vector2.ZERO, r * 0.8, 0.0, TAU, 64, Color(1, 1, 1, 0.6 * (1.0 - k)), 4.0)
