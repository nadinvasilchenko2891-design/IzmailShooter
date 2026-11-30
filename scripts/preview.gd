extends Control
## Рисует героя или кейс в меню.

var mode := "hero"
var body_color := Color.WHITE
var gun_color := Color(0.3, 0.3, 0.3)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.3
	if mode == "case":
		var rect := Rect2(c - Vector2(r * 1.5, r), Vector2(r * 3.0, r * 2.0))
		draw_rect(Rect2(rect.position + Vector2(5, 7), rect.size), Color(0, 0, 0, 0.3))
		draw_rect(rect, body_color)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x, r * 0.7)), body_color.lightened(0.2))
		draw_rect(rect, body_color.darkened(0.5), false, 3.0)
		draw_rect(Rect2(c - Vector2(r * 0.25, r * 0.05), Vector2(r * 0.5, r * 0.5)), Color(1.0, 0.85, 0.3))
		return
	draw_circle(c + Vector2(4, 6), r, Color(0, 0, 0, 0.3))
	draw_line(c + Vector2(r * 0.3, 0), c + Vector2(r * 1.75, 0), gun_color, r * 0.4)
	draw_circle(c, r, body_color)
	draw_arc(c, r, 0.0, TAU, 40, body_color.darkened(0.5), 3.0)
	draw_circle(c + Vector2(r * 0.35, 0), r * 0.25, body_color.darkened(0.3))
