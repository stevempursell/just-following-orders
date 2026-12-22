class_name ProductArt
extends Control
## Procedural "product photography". Each product has art {kind, color, color2, label};
## the backdrop is styled per retailer so even thumbnails carry store identity.

var art: Dictionary = {}
var retailer := "everythingnow"
var badge := "" # e.g. "-87%" starburst for Bargain Basement

func setup(p: Dictionary, min_size: Vector2 = Vector2(150, 150)) -> ProductArt:
	art = p.get("art", {})
	retailer = p.get("retailer", "everythingnow")
	custom_minimum_size = min_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if retailer == "bargain":
		var h := absi(hash(p.get("id", ""))) % 6
		badge = ["-87%", "-92%", "-64%", "-79%", "SALE", "-95%"][h]
	queue_redraw()
	return self

func _c(key: String, def: Color) -> Color:
	var v = art.get(key, "")
	if v is String and v.begins_with("#"):
		return Color(v)
	return def

func P(x: float, y: float) -> Vector2:
	var s := minf(size.x, size.y)
	var off := (size - Vector2(s, s)) / 2.0
	return off + Vector2(x, y) * s

func S(v: float) -> float:
	return v * minf(size.x, size.y)

func R(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(P(x, y), Vector2(S(w), S(h)))

func _draw() -> void:
	_backdrop()
	var c := _c("color", Color("#8899AA"))
	var c2 := _c("color2", c.darkened(0.35))
	# soft shadow
	_ellipse(P(0.5, 0.86), S(0.32), S(0.05), Color(0, 0, 0, 0.12))
	match String(art.get("kind", "generic")):
		"screen": _screen(c, c2)
		"duck": _duck(c, c2)
		"dino": _dino(c, c2)
		"plush": _plush(c, c2)
		"freezer": _freezer(c, c2)
		"lock": _lock(c, c2)
		"phone": _phone(c, c2)
		"ticket": _ticket(c, c2)
		"glasses": _glasses(c, c2)
		"monocle": _monocle(c, c2)
		"plant": _plant(c, c2)
		"sensor": _sensor(c, c2)
		"camera": _camera(c, c2)
		"candle": _candle(c, c2)
		"sheet": _sheet(c, c2)
		"bag": _bag(c, c2)
		"mug": _mug(c, c2)
		"trophy": _trophy(c, c2)
		"ice": _ice(c, c2)
		"hourglass": _hourglass(c, c2)
		"trellis": _trellis(c, c2)
		"earmuff": _earmuff(c, c2)
		"device": _device(c, c2)
		"notebook": _notebook(c, c2)
		"tube": _tube(c, c2)
		"crate", "snack": _crate(c, c2)
		"bottle": _bottle(c, c2)
		"jug": _jug(c, c2)
		"box": _box(c, c2)
		"band": _band(c, c2)
		"clock": _clock(c, c2)
		"lamp": _lamp(c, c2)
		"paw": _paw(c, c2)
		"clip": _clip(c, c2)
		"eyes": _eyes(c, c2)
		"fog": _fog(c, c2)
		"mask": _mask(c, c2)
		"dummy": _dummy(c, c2)
		"cutout": _cutout(c, c2)
		"slippers": _slippers(c, c2)
		"pool": _pool(c, c2)
		"bubbles": _bubbles(c, c2)
		"heater": _heater(c, c2)
		"binoculars": _binoculars(c, c2)
		"rug": _rug(c, c2)
		"sign": _sign(c, c2)
		"sprinkler": _sprinkler(c, c2)
		"pads": _pads(c, c2)
		"monitor": _monitor(c, c2)
		"chair": _chair(c, c2)
		"poster": _poster(c, c2)
		"frame": _frame(c, c2)
		"zen": _zen(c, c2)
		"nameplate": _nameplate(c, c2)
		"keyboard": _keyboard(c, c2)
		"figure": _figure(c, c2)
		var kind:
			if ArtShapes.KINDS.has(kind):
				ArtShapes.draw(self, kind, c, c2)
			else:
				_box(c, c2)
	var label := String(art.get("label", ""))
	if label != "":
		var f := UI.font("display")
		var fs := int(S(0.075))
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var r := Rect2(P(0.5, 0.06) - Vector2(w / 2 + S(0.03), 0), Vector2(w + S(0.06), S(0.11)))
		draw_rect(r, Color(1, 1, 1, 0.85))
		draw_string(f, r.position + Vector2(S(0.03), S(0.085)), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#222222"))
	if badge != "":
		_starburst(P(0.84, 0.16), S(0.14), Color("#E8261C"), badge)

func _backdrop() -> void:
	var r := Rect2(Vector2.ZERO, size)
	match retailer:
		"properly":
			draw_rect(r, Color("#EFE7DC"))
			draw_rect(Rect2(0, size.y * 0.72, size.x, size.y * 0.28), Color("#E6DCCD"))
		"bargain":
			draw_rect(r, Color("#FFFFFF"))
			# harsh flash photo vignette
			draw_rect(Rect2(0, size.y * 0.8, size.x, size.y * 0.2), Color("#F0F0F0"))
		"industrial":
			draw_rect(r, Color("#E3E6E9"))
			var step := maxf(10.0, size.x / 12.0)
			var x := 0.0
			while x < size.x:
				draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0, 0, 0, 0.05), 1.0)
				x += step
			var y := 0.0
			while y < size.y:
				draw_line(Vector2(0, y), Vector2(size.x, y), Color(0, 0, 0, 0.05), 1.0)
				y += step
		"perks":
			draw_rect(r, Color("#E9E4D8"))
			draw_rect(Rect2(0, size.y * 0.74, size.x, size.y * 0.26), Color("#D8CFBD"))
		"none":
			pass
		"whaat":
			draw_rect(r, Color("#2A0F4A"))
			draw_rect(Rect2(0, size.y * 0.76, size.x, size.y * 0.24), Color("#3B1766"))
		_:
			draw_rect(r, Color("#FFFFFF"))

func _ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, col)

func _poly(points: Array, col: Color) -> void:
	var pts := PackedVector2Array()
	for p in points:
		pts.append(P(p[0], p[1]))
	draw_colored_polygon(pts, col)

func _rrect(r: Rect2, col: Color, radius: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	draw_style_box(sb, r)

func _starburst(center: Vector2, rad: float, col: Color, text: String) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		var rr := rad if i % 2 == 0 else rad * 0.78
		pts.append(center + Vector2(cos(a), sin(a)) * rr)
	draw_colored_polygon(pts, col)
	var f := UI.font("bargain")
	var fs := int(rad * 0.5)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, center + Vector2(-w / 2, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#FFF200"))

# ------------------------------------------------------------- kinds

func _box(c: Color, c2: Color) -> void:
	_poly([[0.22, 0.38], [0.62, 0.38], [0.62, 0.84], [0.22, 0.84]], c)
	_poly([[0.62, 0.38], [0.78, 0.28], [0.78, 0.74], [0.62, 0.84]], c2)
	_poly([[0.22, 0.38], [0.38, 0.28], [0.78, 0.28], [0.62, 0.38]], c.lightened(0.25))
	draw_rect(R(0.3, 0.5, 0.24, 0.12), Color(1, 1, 1, 0.75))

func _screen(c: Color, c2: Color) -> void:
	# rolled privacy screen + unrolled panel
	draw_rect(R(0.12, 0.22, 0.56, 0.6), c)
	for i in 8:
		draw_line(P(0.12, 0.26 + i * 0.07), P(0.68, 0.26 + i * 0.07), Color(c2, 0.35), 2)
	for i in 8:
		draw_line(P(0.16 + i * 0.07, 0.22), P(0.16 + i * 0.07, 0.82), Color(c2, 0.25), 2)
	draw_rect(R(0.68, 0.22, 0.14, 0.6), c2)
	_ellipse(P(0.75, 0.22), S(0.07), S(0.03), c.lightened(0.2))
	for x in [0.12, 0.68]:
		draw_rect(R(x - 0.015, 0.18, 0.03, 0.68), Color("#6B6B6B"))

func _duck(c: Color, c2: Color) -> void:
	_ellipse(P(0.48, 0.62), S(0.3), S(0.2), c)
	draw_circle(P(0.62, 0.38), S(0.15), c)
	_poly([[0.74, 0.38], [0.9, 0.41], [0.74, 0.46]], Color("#F08A24"))
	draw_circle(P(0.66, 0.34), S(0.025), Color("#1A1A1A"))
	_poly([[0.2, 0.55], [0.1, 0.42], [0.28, 0.5]], c)
	_ellipse(P(0.42, 0.6), S(0.12), S(0.07), c.darkened(0.08))

func _dino(c: Color, c2: Color) -> void:
	_ellipse(P(0.45, 0.58), S(0.22), S(0.15), c)
	_poly([[0.25, 0.58], [0.05, 0.72], [0.3, 0.66]], c)
	_poly([[0.58, 0.5], [0.66, 0.26], [0.74, 0.3], [0.66, 0.55]], c)
	_ellipse(P(0.74, 0.27), S(0.1), S(0.07), c)
	draw_circle(P(0.77, 0.24), S(0.015), Color("#111111"))
	for x in [0.36, 0.52]:
		draw_rect(R(x, 0.68, 0.06, 0.16), c2)
	for i in 4:
		_poly([[0.3 + i * 0.08, 0.46], [0.34 + i * 0.08, 0.37], [0.38 + i * 0.08, 0.46]], c2)

func _plush(c: Color, c2: Color) -> void:
	_ellipse(P(0.48, 0.6), S(0.26), S(0.2), c)
	for i in 5:
		_poly([[0.28 + i * 0.09, 0.46], [0.32 + i * 0.09, 0.32 + (0.03 if i % 2 == 0 else 0.0)], [0.36 + i * 0.09, 0.46]], c2)
	draw_circle(P(0.74, 0.56), S(0.1), c)
	draw_circle(P(0.77, 0.53), S(0.018), Color("#111111"))
	_ellipse(P(0.48, 0.66), S(0.08), S(0.06), Color(1, 1, 1, 0.5))
	draw_circle(P(0.48, 0.66), S(0.025), Color("#E2574C"))

func _freezer(c: Color, c2: Color) -> void:
	_rrect(R(0.12, 0.42, 0.76, 0.4), c, S(0.03))
	_rrect(R(0.1, 0.34, 0.8, 0.1), c.darkened(0.06), S(0.02))
	draw_rect(R(0.42, 0.44, 0.16, 0.03), c2)
	draw_rect(R(0.18, 0.74, 0.12, 0.04), Color(0, 0, 0, 0.15))

func _lock(c: Color, c2: Color) -> void:
	draw_arc(P(0.5, 0.42), S(0.14), PI, TAU, 24, c2, S(0.05))
	draw_line(P(0.36, 0.42), P(0.36, 0.5), c2, S(0.05))
	draw_line(P(0.64, 0.42), P(0.64, 0.5), c2, S(0.05))
	_rrect(R(0.28, 0.48, 0.44, 0.34), c, S(0.04))
	draw_circle(P(0.5, 0.62), S(0.035), Color(0, 0, 0, 0.6))
	draw_rect(R(0.49, 0.63, 0.02, 0.08), Color(0, 0, 0, 0.6))

func _phone(c: Color, c2: Color) -> void:
	_rrect(R(0.33, 0.16, 0.34, 0.68), c, S(0.05))
	_rrect(R(0.36, 0.22, 0.28, 0.46), c2, S(0.02))
	draw_circle(P(0.5, 0.76), S(0.03), c.lightened(0.3))

func _ticket(c: Color, c2: Color) -> void:
	_rrect(R(0.12, 0.32, 0.76, 0.36), c, S(0.03))
	for i in 8:
		draw_circle(P(0.66, 0.35 + i * 0.044), S(0.008), Color.WHITE)
	draw_rect(R(0.18, 0.4, 0.38, 0.04), c2)
	draw_rect(R(0.18, 0.48, 0.28, 0.03), Color(c2, 0.6))
	draw_rect(R(0.18, 0.56, 0.32, 0.03), Color(c2, 0.6))
	for i in 9:
		draw_rect(R(0.71 + i * 0.015, 0.4, 0.008 if i % 2 == 0 else 0.004, 0.2), c2)

func _glasses(c: Color, c2: Color) -> void:
	var cat := String(art.get("label", "")) != "OWL"
	if cat:
		for x in [0.3, 0.68]:
			_poly([[x - 0.15, 0.44], [x + 0.13, 0.4], [x + 0.12, 0.58], [x - 0.12, 0.6]], c)
			_poly([[x - 0.11, 0.46], [x + 0.09, 0.44], [x + 0.08, 0.55], [x - 0.09, 0.56]], Color(0.85, 0.92, 1, 0.9))
	else:
		for x in [0.31, 0.69]:
			draw_circle(P(x, 0.5), S(0.16), c)
			draw_circle(P(x, 0.5), S(0.12), Color(0.85, 0.92, 1, 0.9))
	draw_line(P(0.44, 0.46), P(0.56, 0.46), c2, S(0.025))

func _monocle(c: Color, c2: Color) -> void:
	# a single round lens on a gold chain
	draw_circle(P(0.42, 0.44), S(0.17), c)
	draw_circle(P(0.42, 0.44), S(0.13), Color(0.85, 0.92, 1, 0.9))
	var prev := P(0.55, 0.55)
	for i in 9:
		var t := float(i + 1) / 9.0
		var p := P(0.55 + t * 0.2, 0.55 + sin(t * PI) * 0.22 + t * 0.05)
		draw_line(prev, p, c2, S(0.018))
		prev = p

func _plant(c: Color, c2: Color) -> void:
	_poly([[0.32, 0.56], [0.68, 0.56], [0.62, 0.84], [0.38, 0.84]], c2)
	for a in [-0.9, -0.3, 0.3, 0.9]:
		var tip := P(0.5 + sin(a) * 0.25, 0.5 - cos(a) * 0.32)
		var pts := PackedVector2Array([P(0.5, 0.56), P(0.5, 0.56).lerp(tip, 0.5) + Vector2(S(0.06), 0), tip, P(0.5, 0.56).lerp(tip, 0.5) - Vector2(S(0.06), 0)])
		draw_colored_polygon(pts, c)
	draw_circle(P(0.5, 0.66), S(0.025), Color("#E2574C"))

func _sensor(c: Color, c2: Color) -> void:
	for i in 3:
		_rrect(R(0.14 + i * 0.25, 0.42, 0.2, 0.2), c, S(0.04))
		draw_circle(P(0.24 + i * 0.25, 0.52), S(0.045), c2)
	draw_arc(P(0.49, 0.38), S(0.1), PI * 1.2, PI * 1.8, 12, c2, 3)
	draw_arc(P(0.49, 0.38), S(0.16), PI * 1.2, PI * 1.8, 12, Color(c2, 0.5), 3)

func _camera(c: Color, c2: Color) -> void:
	draw_circle(P(0.5, 0.52), S(0.28), c)
	draw_circle(P(0.5, 0.52), S(0.2), c.darkened(0.08))
	for i in 6:
		draw_line(P(0.38 + i * 0.045, 0.42), P(0.38 + i * 0.045, 0.62), Color(0, 0, 0, 0.1), 2)
	draw_circle(P(0.5, 0.52), S(0.035), Color("#111111"))
	draw_circle(P(0.62, 0.44), S(0.012), Color("#FF2020"))

func _candle(c: Color, c2: Color) -> void:
	for i in 3:
		var x := 0.2 + i * 0.22
		draw_rect(R(x, 0.44, 0.17, 0.36), c if i != 1 else c.darkened(0.08))
		draw_rect(R(x, 0.56, 0.17, 0.08), c2)
		draw_line(P(x + 0.085, 0.44), P(x + 0.085, 0.39), Color("#333333"), 2)
		_ellipse(P(x + 0.085, 0.36), S(0.018), S(0.035), Color("#FFB238"))

func _sheet(c: Color, c2: Color) -> void:
	_rrect(R(0.2, 0.3, 0.42, 0.5), Color(c, 0.75), S(0.02))
	draw_rect(R(0.26, 0.38, 0.3, 0.06), Color(1, 1, 1, 0.5))
	draw_rect(R(0.62, 0.3, 0.16, 0.5), c2)
	_ellipse(P(0.7, 0.3), S(0.08), S(0.03), c2.lightened(0.2))
	draw_rect(R(0.26, 0.6, 0.24, 0.1), Color(1, 1, 1, 0.85))

func _bag(c: Color, c2: Color) -> void:
	_rrect(R(0.16, 0.3, 0.68, 0.52), Color(c, 0.8), S(0.04))
	draw_line(P(0.18, 0.36), P(0.82, 0.36), c2, S(0.015))
	draw_rect(R(0.74, 0.33, 0.05, 0.06), c2)
	draw_line(P(0.24, 0.5), P(0.76, 0.5), Color(1, 1, 1, 0.4), 2)
	draw_line(P(0.24, 0.66), P(0.76, 0.66), Color(1, 1, 1, 0.4), 2)

func _mug(c: Color, c2: Color) -> void:
	_rrect(R(0.28, 0.36, 0.36, 0.44), c, S(0.03))
	draw_arc(P(0.66, 0.56), S(0.09), -PI / 2, PI / 2, 16, c, S(0.035))
	draw_rect(R(0.33, 0.5, 0.26, 0.12), c2)

func _trophy(c: Color, c2: Color) -> void:
	_poly([[0.3, 0.24], [0.7, 0.24], [0.64, 0.5], [0.36, 0.5]], c)
	draw_arc(P(0.3, 0.34), S(0.08), PI * 0.5, PI * 1.5, 12, c, S(0.025))
	draw_arc(P(0.7, 0.34), S(0.08), -PI * 0.5, PI * 0.5, 12, c, S(0.025))
	draw_rect(R(0.46, 0.5, 0.08, 0.16), c)
	draw_rect(R(0.34, 0.66, 0.32, 0.12), c2)

func _ice(c: Color, c2: Color) -> void:
	_poly([[0.2, 0.46], [0.5, 0.36], [0.8, 0.46], [0.5, 0.56]], c.lightened(0.3))
	_poly([[0.2, 0.46], [0.5, 0.56], [0.5, 0.82], [0.2, 0.72]], c)
	_poly([[0.5, 0.56], [0.8, 0.46], [0.8, 0.72], [0.5, 0.82]], c2)
	for i in 3:
		_ellipse(P(0.35 + i * 0.15, 0.3 - i * 0.03), S(0.07), S(0.03), Color(1, 1, 1, 0.6))

func _hourglass(c: Color, c2: Color) -> void:
	draw_rect(R(0.28, 0.16, 0.44, 0.05), c2)
	draw_rect(R(0.28, 0.79, 0.44, 0.05), c2)
	_poly([[0.33, 0.21], [0.67, 0.21], [0.52, 0.5], [0.67, 0.79], [0.33, 0.79], [0.48, 0.5]], Color(0.85, 0.92, 1, 0.8))
	_poly([[0.4, 0.66], [0.6, 0.66], [0.67, 0.79], [0.33, 0.79]], c)
	_poly([[0.4, 0.3], [0.6, 0.3], [0.5, 0.48]], c)

func _trellis(c: Color, c2: Color) -> void:
	for i in 5:
		draw_line(P(0.2 + i * 0.15, 0.2), P(0.2 + i * 0.15, 0.82), c2, 3)
	for i in 5:
		draw_line(P(0.2, 0.24 + i * 0.14), P(0.8, 0.24 + i * 0.14), c2, 3)
	for p in [[0.35, 0.3], [0.62, 0.45], [0.45, 0.62]]:
		for k in 8:
			var a := TAU * k / 8.0
			draw_circle(P(p[0], p[1]) + Vector2(cos(a), sin(a)) * S(0.05), S(0.03), c)
		draw_circle(P(p[0], p[1]), S(0.035), Color("#5A3A1A"))

func _earmuff(c: Color, c2: Color) -> void:
	draw_arc(P(0.5, 0.52), S(0.25), PI * 1.05, PI * 1.95, 24, c2, S(0.04))
	_rrect(R(0.18, 0.46, 0.16, 0.28), c, S(0.06))
	_rrect(R(0.66, 0.46, 0.16, 0.28), c, S(0.06))

func _device(c: Color, c2: Color) -> void:
	_rrect(R(0.2, 0.3, 0.6, 0.48), c, S(0.04))
	_rrect(R(0.26, 0.36, 0.3, 0.2), c2, S(0.015))
	for i in 3:
		draw_circle(P(0.66, 0.4 + i * 0.1), S(0.025), c2.lightened(0.3))
	draw_rect(R(0.26, 0.62, 0.3, 0.04), Color(0, 0, 0, 0.2))

func _notebook(c: Color, c2: Color) -> void:
	for i in 3:
		_rrect(R(0.24 + i * 0.04, 0.28 - i * 0.03, 0.42, 0.52), c.darkened(0.06 * (2 - i)), S(0.015))
	draw_rect(R(0.36, 0.34, 0.03, 0.46), c2)

func _tube(c: Color, c2: Color) -> void:
	_poly([[0.44, 0.82], [0.56, 0.82], [0.6, 0.5], [0.72, 0.2], [0.58, 0.18], [0.5, 0.45], [0.36, 0.22], [0.28, 0.3], [0.42, 0.52]], c)
	draw_circle(P(0.64, 0.24), S(0.045), c)
	draw_circle(P(0.62, 0.22), S(0.012), Color("#111111"))
	draw_rect(R(0.36, 0.8, 0.28, 0.06), c2)

func _crate(c: Color, c2: Color) -> void:
	_rrect(R(0.16, 0.4, 0.68, 0.42), c, S(0.02))
	for i in 3:
		draw_rect(R(0.16, 0.48 + i * 0.11, 0.68, 0.02), c2)
	for i in 5:
		var cols := [Color("#E2574C"), Color("#E9B949"), Color("#3C9D5D"), Color("#2F8FCE"), Color("#C2577A")]
		_rrect(R(0.2 + i * 0.12, 0.28 + (i % 2) * 0.04, 0.1, 0.16), cols[i], S(0.015))

func _bottle(c: Color, c2: Color) -> void:
	_rrect(R(0.38, 0.34, 0.24, 0.48), c, S(0.04))
	draw_rect(R(0.45, 0.2, 0.1, 0.16), c)
	draw_rect(R(0.44, 0.16, 0.12, 0.05), c2)
	draw_rect(R(0.4, 0.5, 0.2, 0.16), Color(1, 1, 1, 0.8))

func _jug(c: Color, c2: Color) -> void:
	_rrect(R(0.26, 0.32, 0.46, 0.5), c, S(0.06))
	draw_rect(R(0.36, 0.22, 0.12, 0.12), c)
	draw_rect(R(0.35, 0.18, 0.14, 0.05), c2)
	draw_arc(P(0.62, 0.36), S(0.08), -PI * 0.8, PI * 0.1, 12, c, S(0.035))
	draw_rect(R(0.32, 0.5, 0.34, 0.18), Color(1, 1, 1, 0.8))
	draw_rect(R(0.36, 0.55, 0.2, 0.03), c2)

func _band(c: Color, c2: Color) -> void:
	# fitness band: strap loop with a small glowing screen
	_rrect(R(0.42, 0.12, 0.16, 0.76), c.lightened(0.15), S(0.06))
	_rrect(R(0.36, 0.36, 0.28, 0.28), c, S(0.05))
	_rrect(R(0.39, 0.39, 0.22, 0.22), Color("#0B0B0B"), S(0.03))
	draw_string(UI.font("mono_bold"), P(0.405, 0.53), "4:00", HORIZONTAL_ALIGNMENT_LEFT, -1, int(S(0.07)), c2)

func _clock(c: Color, c2: Color) -> void:
	_rrect(R(0.2, 0.34, 0.6, 0.42), c, S(0.06))
	_rrect(R(0.26, 0.42, 0.48, 0.24), c2, S(0.03))
	draw_string(UI.font("mono_bold"), P(0.3, 0.6), "6:00", HORIZONTAL_ALIGNMENT_LEFT, -1, int(S(0.13)), Color("#FF4A3D"))
	draw_circle(P(0.3, 0.32), S(0.07), c.darkened(0.15))
	draw_circle(P(0.7, 0.32), S(0.07), c.darkened(0.15))
	draw_rect(R(0.26, 0.76, 0.05, 0.06), c2)
	draw_rect(R(0.69, 0.76, 0.05, 0.06), c2)

func _lamp(c: Color, c2: Color) -> void:
	_poly([[0.3, 0.42], [0.7, 0.42], [0.6, 0.18], [0.4, 0.18]], c)
	_poly([[0.34, 0.42], [0.66, 0.42], [0.74, 0.62], [0.26, 0.62]], Color(c, 0.18))
	draw_rect(R(0.48, 0.42, 0.04, 0.34), c2)
	_rrect(R(0.34, 0.74, 0.32, 0.08), c2, S(0.02))
	draw_circle(P(0.6, 0.78), S(0.012), Color("#FF3030"))

func _paw(c: Color, c2: Color) -> void:
	_ellipse(P(0.5, 0.62), S(0.17), S(0.14), c)
	for pt in [[0.3, 0.42], [0.42, 0.32], [0.58, 0.32], [0.7, 0.42]]:
		_ellipse(P(pt[0], pt[1]), S(0.065), S(0.08), c2)

func _clip(c: Color, c2: Color) -> void:
	# three small U-shaped nose clips
	for i in 3:
		var cx := 0.28 + i * 0.22
		draw_arc(P(cx, 0.5), S(0.07), PI * 1.0, PI * 2.0, 16, c2, S(0.02))
		_ellipse(P(cx - 0.07, 0.56), S(0.03), S(0.05), c)
		_ellipse(P(cx + 0.07, 0.56), S(0.03), S(0.05), c)
	_rrect(R(0.2, 0.7, 0.6, 0.1), Color(c, 0.35), S(0.03))

func _googly(center: Vector2, rad: float, c: Color, c2: Color, look: Vector2) -> void:
	draw_circle(center, rad, c)
	draw_arc(center, rad, 0, TAU, 24, Color(0, 0, 0, 0.25), maxf(1.0, rad * 0.08))
	draw_circle(center + look * rad * 0.38, rad * 0.5, c2)

func _eyes(c: Color, c2: Color) -> void:
	# a heap of googly eyes, all looking at you (or nearly)
	var spots := [[0.3, 0.62, 0.11, Vector2(0.4, 0.2)], [0.52, 0.66, 0.13, Vector2(-0.2, 0.3)], [0.72, 0.6, 0.1, Vector2(0.1, -0.3)],
		[0.4, 0.44, 0.09, Vector2(0.5, 0.0)], [0.62, 0.42, 0.12, Vector2(-0.4, -0.1)], [0.24, 0.42, 0.06, Vector2(0.0, 0.5)],
		[0.8, 0.4, 0.06, Vector2(-0.5, 0.2)], [0.5, 0.26, 0.07, Vector2(0.2, 0.4)]]
	for sp in spots:
		_googly(P(sp[0], sp[1]), S(sp[2]), c, c2, sp[3])

func _fog(c: Color, c2: Color) -> void:
	# a squat fog machine breathing out a cloud
	_rrect(R(0.16, 0.58, 0.4, 0.24), c, S(0.03))
	draw_rect(R(0.56, 0.64, 0.08, 0.08), c.lightened(0.2))
	draw_circle(P(0.24, 0.66), S(0.025), Color("#E2574C"))
	for i in 6:
		var t := float(i) / 5.0
		_ellipse(P(0.68 + t * 0.12, 0.62 - t * 0.3), S(0.07 + t * 0.06), S(0.05 + t * 0.04), Color(c2, 0.85 - t * 0.35))

func _mask(c: Color, c2: Color) -> void:
	# a mesh face mask with ears
	_poly([[0.3, 0.3], [0.36, 0.12], [0.42, 0.3]], c2)
	_poly([[0.58, 0.3], [0.64, 0.12], [0.7, 0.3]], c2)
	_ellipse(P(0.5, 0.52), S(0.24), S(0.27), c)
	for i in 9:
		var y := 0.3 + i * 0.05
		draw_line(P(0.28, y), P(0.72, y), Color(c2, 0.4), 1.5)
	for i in 9:
		var x := 0.3 + i * 0.05
		draw_line(P(x, 0.26), P(x, 0.78), Color(c2, 0.3), 1.5)
	_rrect(R(0.3, 0.74, 0.4, 0.05), c2, S(0.02))


func _dummy(c: Color, c2: Color) -> void:
	# a ventriloquist figure: big head, hinged jaw, small jacket
	_rrect(R(0.36, 0.52, 0.28, 0.3), c2, S(0.04))
	_poly([[0.44, 0.52], [0.5, 0.62], [0.56, 0.52]], Color(1, 1, 1, 0.9))
	draw_circle(P(0.5, 0.34), S(0.17), c)
	draw_rect(R(0.4, 0.4, 0.2, 0.1), c.darkened(0.12))
	draw_line(P(0.4, 0.4), P(0.4, 0.5), Color(0, 0, 0, 0.5), 2)
	draw_line(P(0.6, 0.4), P(0.6, 0.5), Color(0, 0, 0, 0.5), 2)
	draw_line(P(0.43, 0.43), P(0.57, 0.43), Color("#7A1F2B"), 3)
	_googly(P(0.44, 0.3), S(0.04), Color.WHITE, Color("#111111"), Vector2(0.6, 0.1))
	_googly(P(0.56, 0.3), S(0.04), Color.WHITE, Color("#111111"), Vector2(0.6, 0.1))
	_ellipse(P(0.5, 0.18), S(0.15), S(0.05), c2.darkened(0.2))
	draw_circle(P(0.38, 0.38), S(0.025), Color("#E2574C", 0.5))
	draw_circle(P(0.62, 0.38), S(0.025), Color("#E2574C", 0.5))

func _cutout(c: Color, c2: Color) -> void:
	# a flat, life-size man with folded arms, on a stand
	draw_circle(P(0.5, 0.22), S(0.09), c2)
	_poly([[0.34, 0.34], [0.66, 0.34], [0.62, 0.62], [0.38, 0.62]], c)
	draw_rect(R(0.36, 0.44, 0.28, 0.07), c.lightened(0.15))
	draw_rect(R(0.4, 0.62, 0.08, 0.22), c.darkened(0.25))
	draw_rect(R(0.52, 0.62, 0.08, 0.22), c.darkened(0.25))
	_poly([[0.6, 0.6], [0.76, 0.86], [0.7, 0.86], [0.56, 0.62]], Color(0.55, 0.45, 0.3, 0.7))
	draw_line(P(0.46, 0.22), P(0.54, 0.22), Color(0, 0, 0, 0.45), 2)

func _slippers(c: Color, c2: Color) -> void:
	for x in [0.32, 0.64]:
		_ellipse(P(x, 0.62), S(0.14), S(0.2), c)
		_ellipse(P(x, 0.7), S(0.09), S(0.1), c2)
		for i in 3:
			_poly([[x - 0.08 + i * 0.06, 0.44], [x - 0.05 + i * 0.06, 0.36], [x - 0.02 + i * 0.06, 0.44]], Color.WHITE)

func _pool(c: Color, c2: Color) -> void:
	_ellipse(P(0.5, 0.64), S(0.36), S(0.16), c)
	_ellipse(P(0.5, 0.6), S(0.36), S(0.14), c.lightened(0.15))
	_ellipse(P(0.5, 0.6), S(0.27), S(0.09), c2)
	_ellipse(P(0.44, 0.58), S(0.08), S(0.02), Color(1, 1, 1, 0.6))

func _bubbles(c: Color, c2: Color) -> void:
	_rrect(R(0.18, 0.6, 0.34, 0.22), c, S(0.03))
	draw_circle(P(0.52, 0.68), S(0.06), c.darkened(0.2))
	var spots := [[0.66, 0.5, 0.06], [0.76, 0.36, 0.08], [0.6, 0.26, 0.05], [0.84, 0.2, 0.05], [0.7, 0.14, 0.04], [0.5, 0.4, 0.04]]
	for sp in spots:
		draw_circle(P(sp[0], sp[1]), S(sp[2]), Color(c2, 0.35))
		draw_arc(P(sp[0], sp[1]), S(sp[2]), 0, TAU, 24, Color(1, 1, 1, 0.9), 2)

func _heater(c: Color, c2: Color) -> void:
	draw_rect(R(0.47, 0.34, 0.06, 0.48), Color("#555555"))
	_ellipse(P(0.5, 0.84), S(0.16), S(0.04), Color("#444444"))
	_poly([[0.3, 0.2], [0.7, 0.2], [0.62, 0.36], [0.38, 0.36]], Color("#666666"))
	for i in 3:
		draw_arc(P(0.5, 0.42 + i * 0.07), S(0.12 + i * 0.03), PI * 0.15, PI * 0.85, 16, Color(c2, 0.8 - i * 0.2), 3)
	draw_rect(R(0.44, 0.36, 0.12, 0.06), c)

func _binoculars(c: Color, c2: Color) -> void:
	for x in [0.36, 0.64]:
		_rrect(R(x - 0.11, 0.34, 0.22, 0.4), c, S(0.05))
		draw_circle(P(x, 0.74), S(0.1), c2)
		draw_circle(P(x, 0.74), S(0.06), Color("#9FC3E8"))
	draw_rect(R(0.44, 0.44, 0.12, 0.1), c.darkened(0.2))

func _rug(c: Color, c2: Color) -> void:
	_poly([[0.14, 0.5], [0.7, 0.42], [0.88, 0.66], [0.3, 0.76]], c)
	for i in 10:
		var t := float(i) / 9.0
		draw_line(P(0.3 + t * 0.58, 0.76 - t * 0.1), P(0.3 + t * 0.58, 0.81 - t * 0.1), c2, 3)
	_poly([[0.24, 0.53], [0.66, 0.47], [0.78, 0.64], [0.34, 0.7]], Color(c2, 0.5))

func _sign(c: Color, c2: Color) -> void:
	draw_rect(R(0.47, 0.5, 0.06, 0.34), Color("#7A5C3A"))
	_rrect(R(0.2, 0.24, 0.6, 0.32), c, S(0.03))
	_rrect(R(0.24, 0.28, 0.52, 0.24), Color(0, 0, 0, 0), S(0.02))
	draw_rect(R(0.26, 0.31, 0.48, 0.04), c2)
	draw_rect(R(0.3, 0.39, 0.4, 0.04), c2)
	draw_rect(R(0.34, 0.47, 0.32, 0.03), c2)

func _sprinkler(c: Color, c2: Color) -> void:
	_rrect(R(0.3, 0.72, 0.4, 0.1), c, S(0.03))
	draw_rect(R(0.36, 0.62, 0.28, 0.1), c.darkened(0.2))
	for i in 7:
		var a := PI + PI * (0.1 + 0.8 * float(i) / 6.0)
		var p0 := P(0.5, 0.62)
		draw_line(p0, p0 + Vector2(cos(a), sin(a)) * S(0.36), Color(c2, 0.7), 2)
		draw_circle(p0 + Vector2(cos(a), sin(a)) * S(0.38), S(0.015), c2)

func _pads(c: Color, c2: Color) -> void:
	_rrect(R(0.2, 0.36, 0.6, 0.46), Color("#F2EEE6"), S(0.03))
	for i in 3:
		for j in 2:
			draw_circle(P(0.32 + i * 0.18, 0.5 + j * 0.18), S(0.07), c)
			draw_circle(P(0.32 + i * 0.18, 0.5 + j * 0.18), S(0.07) * 0.6, c2)

func _monitor(c: Color, c2: Color) -> void:
	_rrect(R(0.14, 0.2, 0.72, 0.46), c, S(0.03))
	draw_rect(R(0.18, 0.24, 0.64, 0.38), c2)
	draw_line(P(0.22, 0.3), P(0.5, 0.3), Color(1, 1, 1, 0.5), 3)
	draw_line(P(0.22, 0.38), P(0.66, 0.38), Color(1, 1, 1, 0.35), 3)
	draw_rect(R(0.46, 0.66, 0.08, 0.12), c.lightened(0.15))
	_rrect(R(0.34, 0.78, 0.32, 0.05), c.lightened(0.15), S(0.02))

func _chair(c: Color, c2: Color) -> void:
	_rrect(R(0.32, 0.14, 0.36, 0.36), c, S(0.06))
	_rrect(R(0.28, 0.5, 0.44, 0.1), c2, S(0.04))
	draw_rect(R(0.48, 0.6, 0.04, 0.16), Color("#555555"))
	for dx in [-0.18, -0.06, 0.06, 0.18]:
		draw_line(P(0.5, 0.76), P(0.5 + dx, 0.84), Color("#555555"), 4)
		draw_circle(P(0.5 + dx, 0.85), S(0.02), Color("#333333"))

func _poster(c: Color, c2: Color) -> void:
	draw_rect(R(0.22, 0.12, 0.56, 0.72), c)
	draw_line(P(0.3, 0.26), P(0.7, 0.26), Color("#6B4F3A"), 4)
	draw_circle(P(0.5, 0.42), S(0.08), c2)
	draw_line(P(0.46, 0.34), P(0.46, 0.27), c2, 4)
	draw_line(P(0.54, 0.34), P(0.54, 0.27), c2, 4)
	draw_circle(P(0.47, 0.41), S(0.012), Color("#111111"))
	draw_circle(P(0.53, 0.41), S(0.012), Color("#111111"))
	draw_rect(R(0.3, 0.66, 0.4, 0.04), Color("#222222"))
	draw_rect(R(0.34, 0.73, 0.32, 0.03), Color("#222222"))

func _frame(c: Color, c2: Color) -> void:
	_rrect(R(0.24, 0.2, 0.52, 0.6), c, S(0.02))
	draw_rect(R(0.29, 0.25, 0.42, 0.5), Color("#BFD8EE"))
	for i in 3:
		var x := 0.38 + i * 0.12
		draw_circle(P(x, 0.46), S(0.045), c2)
		draw_rect(R(x - 0.05, 0.51, 0.1, 0.2), Color(c2, 0.8).darkened(0.2))

func _zen(c: Color, c2: Color) -> void:
	_rrect(R(0.14, 0.5, 0.72, 0.3), Color("#6B4F3A"), S(0.02))
	draw_rect(R(0.18, 0.53, 0.64, 0.24), c)
	for i in 4:
		draw_line(P(0.2, 0.57 + i * 0.05), P(0.8, 0.57 + i * 0.05), c.darkened(0.12), 2)
	draw_circle(P(0.36, 0.63), S(0.05), c2)
	draw_circle(P(0.64, 0.68), S(0.04), c2.lightened(0.2))
	draw_line(P(0.7, 0.3), P(0.58, 0.58), Color("#8C6D3A"), 4)

func _nameplate(c: Color, c2: Color) -> void:
	_poly([[0.14, 0.7], [0.86, 0.7], [0.8, 0.46], [0.2, 0.46]], c)
	draw_rect(R(0.14, 0.7, 0.72, 0.06), c.darkened(0.3))
	draw_rect(R(0.3, 0.55, 0.4, 0.05), c2)

func _keyboard(c: Color, c2: Color) -> void:
	_poly([[0.1, 0.72], [0.9, 0.72], [0.82, 0.46], [0.18, 0.46]], c)
	var cols := [Color("#FF3D7F"), Color("#FFB347"), Color("#F7D23E"), Color("#3BA7A0"), Color("#2F8FCE"), Color("#8B5CC2")]
	for row in 3:
		for k in 10:
			var x := 0.2 + k * 0.062 - row * 0.02
			draw_rect(R(x, 0.5 + row * 0.07, 0.048, 0.05), cols[(k + row) % cols.size()])

func _figure(c: Color, c2: Color) -> void:
	_ellipse(P(0.5, 0.8), S(0.16), S(0.04), Color(0, 0, 0, 0.2))
	_ellipse(P(0.5, 0.62), S(0.14), S(0.18), c)
	draw_circle(P(0.5, 0.36), S(0.16), c)
	_googly(P(0.44, 0.34), S(0.045), c2, Color("#111111"), Vector2(0.2, 0.3))
	_googly(P(0.56, 0.34), S(0.045), c2, Color("#111111"), Vector2(-0.2, 0.3))
	draw_line(P(0.46, 0.44), P(0.54, 0.44), Color(0, 0, 0, 0.4), 2)
