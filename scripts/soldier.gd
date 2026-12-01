extends RefCounted
## Рисует человека (вид сверху): ноги, форма, бронежилет, руки, оружие, голова.
## Фигура смотрит вправо (+X), поворот задаётся углом.

const SKIN := Color(0.87, 0.7, 0.56)
const BOOT := Color(0.18, 0.14, 0.1)

## style:
##   uniform  — цвет формы
##   vest     — цвет бронежилета / разгрузки
##   gun      — цвет оружия
##   weapon   — "rifle", "sniper", "shotgun", "mg"
##   head     — "helmet", "balaclava", "beret"
##   camo     — рисовать камуфляжные пятна


static func draw(ci: CanvasItem, pos: Vector2, angle: float, scale: float, walk: float, style: Dictionary, flash: bool = false) -> void:
	var uniform: Color = style.get("uniform", Color(0.4, 0.45, 0.3))
	var vest: Color = style.get("vest", Color(0.25, 0.28, 0.2))
	var gun: Color = style.get("gun", Color(0.15, 0.15, 0.16))
	var weapon: String = style.get("weapon", "rifle")
	var head: String = style.get("head", "helmet")
	var camo: bool = style.get("camo", true)
	if flash:
		uniform = uniform.lerp(Color.WHITE, 0.7)
		vest = vest.lerp(Color.WHITE, 0.7)

	# Тень
	ci.draw_set_transform(pos + Vector2(4, 6) * scale, angle, Vector2(scale, scale))
	_ellipse(ci, Vector2(0, 0), 13, 19, Color(0, 0, 0, 0.28))

	ci.draw_set_transform(pos, angle, Vector2(scale, scale))

	# Ноги (шагают)
	var step := sin(walk) * 7.0
	ci.draw_rect(Rect2(-4 + step, -10, 13, 7), uniform.darkened(0.25))
	ci.draw_rect(Rect2(-4 - step, 3, 13, 7), uniform.darkened(0.25))
	ci.draw_rect(Rect2(6 + step, -10, 6, 7), BOOT)
	ci.draw_rect(Rect2(6 - step, 3, 6, 7), BOOT)

	# Плечи и туловище в форме
	_ellipse(ci, Vector2(0, 0), 9, 17, uniform)
	if camo:
		var dark := uniform.darkened(0.3)
		var light := uniform.lightened(0.15)
		ci.draw_circle(Vector2(-3, -12), 3.0, dark)
		ci.draw_circle(Vector2(2, 13), 3.0, light)
		ci.draw_circle(Vector2(-5, 9), 2.5, dark)
		ci.draw_circle(Vector2(3, -14), 2.0, light)

	# Бронежилет с подсумками
	ci.draw_rect(Rect2(-8, -10, 15, 20), vest)
	ci.draw_rect(Rect2(-8, -10, 15, 20), vest.darkened(0.4), false, 1.5)
	for y in [-8.0, -2.5, 3.0]:
		ci.draw_rect(Rect2(5, y, 4, 5), vest.lightened(0.15))
		ci.draw_rect(Rect2(5, y, 4, 5), vest.darkened(0.4), false, 1.0)
	ci.draw_line(Vector2(-6, -10), Vector2(-6, 10), vest.darkened(0.3), 2.0)

	# Оружие
	_draw_weapon(ci, weapon, gun)

	# Руки: правая держит рукоять, левая — цевьё
	var sleeve := uniform.darkened(0.1)
	var fore_x := 22.0
	if weapon == "shotgun":
		fore_x = 19.0
	elif weapon == "sniper":
		fore_x = 24.0
	ci.draw_line(Vector2(0, 13), Vector2(11, 7), sleeve, 6.0)
	ci.draw_line(Vector2(0, -13), Vector2(fore_x - 4, 2), sleeve, 6.0)
	ci.draw_circle(Vector2(12, 6.5), 3.2, SKIN)
	ci.draw_circle(Vector2(fore_x - 2, 4.5), 3.2, SKIN)

	# Голова
	match head:
		"helmet":
			ci.draw_circle(Vector2(1, 0), 8.5, style.get("helmet", Color(0.3, 0.34, 0.24)))
			ci.draw_arc(Vector2(1, 0), 8.5, 0.0, TAU, 24, Color(0, 0, 0, 0.45), 1.5)
			ci.draw_line(Vector2(-6, 0), Vector2(7, 0), Color(0, 0, 0, 0.25), 2.0)
			ci.draw_rect(Rect2(7, -3, 2.5, 6), Color(0.1, 0.1, 0.1))
		"balaclava":
			ci.draw_circle(Vector2(1, 0), 8.0, Color(0.08, 0.08, 0.09))
			ci.draw_rect(Rect2(6, -4, 3, 8), SKIN)
			ci.draw_rect(Rect2(7.5, -3, 1.5, 2), Color(0.1, 0.1, 0.1))
			ci.draw_rect(Rect2(7.5, 1, 1.5, 2), Color(0.1, 0.1, 0.1))
		"beret":
			ci.draw_circle(Vector2(1, 0), 8.0, Color(0.08, 0.08, 0.09))
			ci.draw_circle(Vector2(-1, -1), 7.0, Color(0.65, 0.1, 0.1))
			ci.draw_rect(Rect2(6, -4, 3, 8), SKIN)

	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_weapon(ci: CanvasItem, weapon: String, gun: Color) -> void:
	var y := 5.0
	var dark := gun.darkened(0.45)
	match weapon:
		"sniper":
			ci.draw_rect(Rect2(-2, y - 2.5, 10, 5), gun.darkened(0.1))
			ci.draw_rect(Rect2(8, y - 2, 20, 4), gun)
			ci.draw_line(Vector2(28, y), Vector2(50, y), dark, 2.2)
			ci.draw_rect(Rect2(12, y - 4, 12, 3), Color(0.08, 0.08, 0.08))
			ci.draw_circle(Vector2(24, y - 2.5), 2.0, Color(0.3, 0.6, 0.9))
		"shotgun":
			ci.draw_rect(Rect2(-2, y - 2.5, 9, 5), gun.darkened(0.1))
			ci.draw_rect(Rect2(7, y - 2.5, 15, 5), gun)
			ci.draw_rect(Rect2(17, y - 3, 6, 6), dark)
			ci.draw_line(Vector2(22, y), Vector2(34, y), dark, 4.0)
		"mg":
			ci.draw_rect(Rect2(-2, y - 3, 10, 6), gun.darkened(0.1))
			ci.draw_rect(Rect2(8, y - 3, 20, 6), gun)
			ci.draw_rect(Rect2(10, y + 3, 9, 6), dark)
			ci.draw_line(Vector2(28, y), Vector2(44, y), dark, 3.0)
		_:
			ci.draw_rect(Rect2(-2, y - 2, 9, 4), gun.darkened(0.1))
			ci.draw_rect(Rect2(7, y - 2.5, 18, 5), gun)
			ci.draw_rect(Rect2(13, y + 2.5, 4, 5), dark)
			ci.draw_line(Vector2(25, y), Vector2(38, y), dark, 2.5)


static func _ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, color)
