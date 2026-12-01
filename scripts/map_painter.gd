extends Node2D
## Рисует часть реальной карты (один «кусок»). Рисуется один раз внутри SubViewport,
## дальше игра показывает готовую картинку — это быстро даже на слабых телефонах.

const CAR_COLORS := [Color(0.82, 0.2, 0.2), Color(0.93, 0.93, 0.93), Color(0.2, 0.3, 0.62), Color(0.14, 0.14, 0.15), Color(0.85, 0.75, 0.2), Color(0.55, 0.57, 0.6)]

var cmds: Array = []
var area := Rect2()
var ground := Color(0.6, 0.6, 0.58)
var speckle := false


func _draw() -> void:
	draw_rect(area.grow(4.0), ground)
	if speckle:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(area.position.x * 7.0 + area.position.y * 13.0)
		for i in int(area.size.x * area.size.y / 900.0):
			var p := area.position + Vector2(rng.randf() * area.size.x, rng.randf() * area.size.y)
			draw_circle(p, rng.randf_range(1.5, 4.0), ground.darkened(rng.randf_range(0.04, 0.1)) if rng.randf() < 0.6 else ground.lightened(0.05))
	var font := ThemeDB.fallback_font
	for c in cmds:
		var t: String = c["t"]
		match t:
			"poly":
				draw_colored_polygon(c["p"], c["c"])
			"line":
				var pts: PackedVector2Array = c["p"]
				var w: float = c["w"]
				var col: Color = c["c"]
				draw_polyline(pts, col, w)
				for p in pts:
					draw_circle(p, w * 0.5, col)
			"outline":
				draw_polyline(c["p"], c["c"], c["w"])
			"dash":
				var pts2: PackedVector2Array = c["p"]
				var on := true
				for i in range(pts2.size() - 1):
					var a: Vector2 = pts2[i]
					var b: Vector2 = pts2[i + 1]
					var seg := b - a
					var L := seg.length()
					if L < 0.1:
						continue
					var dir := seg / L
					var d := 0.0
					while d < L:
						var e := minf(d + 21.0, L)
						if on:
							draw_line(a + dir * d, a + dir * e, c["c"], c["w"])
						on = not on
						d = e
			"circle":
				draw_circle(c["pos"], c["r"], c["c"])
			"tree":
				var tp: Vector2 = c["pos"]
				var r: float = c["r"]
				var tc: Color = c["c"]
				draw_circle(tp + Vector2(r * 0.35, r * 0.45), r, Color(0, 0, 0, 0.25))
				draw_circle(tp, r, tc.darkened(0.25))
				draw_circle(tp + Vector2(-r * 0.2, -r * 0.2), r * 0.72, tc)
				draw_circle(tp + Vector2(r * 0.25, r * 0.15), r * 0.45, tc.lightened(0.08))
				draw_circle(tp + Vector2(-r * 0.35, -r * 0.35), r * 0.28, tc.lightened(0.2))
				if c.get("snow", false):
					draw_circle(tp + Vector2(-r * 0.3, -r * 0.25), r * 0.3, Color(0.95, 0.97, 1.0))
					draw_circle(tp + Vector2(r * 0.3, r * 0.2), r * 0.2, Color(0.95, 0.97, 1.0))
			"car":
				_draw_car(c["pos"], c["a"], CAR_COLORS[int(c["c"]) % CAR_COLORS.size()], c["px"])
			"fountain":
				var fp: Vector2 = c["pos"]
				var fr: float = c["r"]
				draw_circle(fp + Vector2(4, 6), fr, Color(0, 0, 0, 0.2))
				draw_circle(fp, fr, Color(0.7, 0.7, 0.68))
				draw_circle(fp, fr * 0.82, Color(0.3, 0.55, 0.75))
				draw_arc(fp, fr * 0.5, 0.0, TAU, 32, Color(0.65, 0.85, 1.0, 0.8), 3.0)
				draw_circle(fp, fr * 0.15, Color(0.85, 0.93, 1.0))
			"monument":
				var mp: Vector2 = c["pos"]
				var ms: float = c["r"]
				draw_line(mp, mp + Vector2(ms * 2.5, ms * 1.8), Color(0, 0, 0, 0.22), ms * 0.9)
				draw_rect(Rect2(mp - Vector2(ms, ms), Vector2(ms * 2, ms * 2)), Color(0.55, 0.55, 0.57))
				draw_rect(Rect2(mp - Vector2(ms * 0.7, ms * 0.7), Vector2(ms * 1.4, ms * 1.4)), Color(0.68, 0.68, 0.7))
				draw_circle(mp, ms * 0.45, Color(0.5, 0.4, 0.2))
				draw_circle(mp + Vector2(-2, -2), ms * 0.2, Color(0.75, 0.62, 0.3))
			"ship":
				_draw_ship(c)
			"text":
				var tpos: Vector2 = c["pos"]
				var size: int = c["size"]
				var s: String = c["s"]
				var wpx := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
				draw_string_outline(font, tpos - Vector2(wpx / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.55))
				draw_string(font, tpos - Vector2(wpx / 2.0, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c["c"])


func _draw_car(pos: Vector2, ang: float, col: Color, px: float) -> void:
	var L := 4.6 * px
	var B := 1.9 * px
	draw_set_transform(pos + Vector2(4, 6), ang, Vector2.ONE)
	draw_rect(Rect2(-L / 2, -B / 2, L, B), Color(0, 0, 0, 0.3))
	draw_set_transform(pos, ang, Vector2.ONE)
	draw_rect(Rect2(-L / 2, -B / 2, L, B), col.darkened(0.3))
	draw_rect(Rect2(-L / 2 + 2, -B / 2 + 2, L - 4, B - 4), col)
	draw_rect(Rect2(-L * 0.18, -B / 2 + 3, L * 0.36, B - 6), col.lightened(0.12))
	draw_rect(Rect2(L * 0.14, -B / 2 + 3, L * 0.12, B - 6), Color(0.2, 0.28, 0.38))
	draw_rect(Rect2(-L * 0.32, -B / 2 + 3, L * 0.1, B - 6), Color(0.2, 0.28, 0.38))
	draw_rect(Rect2(L / 2 - 3, -B / 2 + 2, 3, 4), Color(1.0, 0.95, 0.6))
	draw_rect(Rect2(L / 2 - 3, B / 2 - 6, 3, 4), Color(1.0, 0.95, 0.6))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_ship(c: Dictionary) -> void:
	var L: float = c["len"]
	var B: float = c["w"]
	var col: Color = c["c"]
	draw_set_transform(c["pos"], c["a"], Vector2.ONE)
	var hull := PackedVector2Array([Vector2(-L / 2, -B / 2), Vector2(L / 2 - B, -B / 2), Vector2(L / 2, 0), Vector2(L / 2 - B, B / 2), Vector2(-L / 2, B / 2)])
	var sh := PackedVector2Array()
	for p in hull:
		sh.append(p + Vector2(10, 12))
	draw_colored_polygon(sh, Color(0, 0, 0, 0.3))
	draw_colored_polygon(hull, col)
	var deck := PackedVector2Array([Vector2(-L / 2 + 12, -B / 2 + 12), Vector2(L / 2 - B - 4, -B / 2 + 12), Vector2(L / 2 - 20, 0), Vector2(L / 2 - B - 4, B / 2 - 12), Vector2(-L / 2 + 12, B / 2 - 12)])
	draw_colored_polygon(deck, Color(0.42, 0.47, 0.5))
	var bridge := Rect2(-L / 2 + 30, -B / 2 + 22, L * 0.14, B - 44)
	draw_rect(bridge, Color(0.93, 0.93, 0.9))
	draw_rect(Rect2(bridge.end.x - 18, bridge.position.y + 6, 10, bridge.size.y - 12), Color(0.2, 0.3, 0.42))
	draw_rect(Rect2(bridge.position + Vector2(bridge.size.x * 0.3, bridge.size.y * 0.3), Vector2(bridge.size.y * 0.4, bridge.size.y * 0.4)), Color(0.15, 0.15, 0.15))
	var cols := [Color(0.2, 0.4, 0.7), Color(0.8, 0.55, 0.15), Color(0.25, 0.55, 0.35), Color(0.7, 0.25, 0.2)]
	var x := -L / 2 + 30 + L * 0.14 + 20
	var k := 0
	var rows := int((B - 40) / 44.0)
	while x < L / 2 - B - 30:
		for r in rows:
			var cr := Rect2(x, -B / 2 + 20 + r * 44, 100, 38)
			draw_rect(cr, cols[(k + r) % cols.size()])
			draw_rect(cr, Color(0, 0, 0, 0.35), false, 2.0)
		x += 110.0
		k += 1
	var outline := hull.duplicate()
	outline.append(hull[0])
	draw_polyline(outline, col.darkened(0.45), 4.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var font := ThemeDB.fallback_font
	var nm: String = c.get("name", "")
	if nm != "":
		draw_string_outline(font, c["pos"] + Vector2(-40, 8), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 5, Color(0, 0, 0, 0.6))
		draw_string(font, c["pos"] + Vector2(-40, 8), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
