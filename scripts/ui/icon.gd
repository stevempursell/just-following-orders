class_name Icon
extends Control
## Simple vector icons for the ProvisionOS dock and headers.

var kind := "inbox"
var color := UI.INK
var thick := 3.0

static func make(k: String, c: Color, sz: float = 40.0) -> Icon:
	var i := Icon.new()
	i.kind = k
	i.color = c
	i.custom_minimum_size = Vector2(sz, sz)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i

func set_color(c: Color) -> void:
	color = c
	queue_redraw()

func Q(x: float, y: float) -> Vector2:
	var s := minf(size.x, size.y)
	return (size - Vector2(s, s)) / 2.0 + Vector2(x, y) * s

func _line(pts: Array, closed: bool = false) -> void:
	var p := PackedVector2Array()
	for q in pts:
		p.append(Q(q[0], q[1]))
	if closed:
		p.append(p[0])
	draw_polyline(p, color, thick * size.x / 40.0, true)

func _draw() -> void:
	var s := minf(size.x, size.y)
	match kind:
		"inbox":
			_line([[0.1, 0.25], [0.9, 0.25], [0.9, 0.78], [0.1, 0.78]], true)
			_line([[0.1, 0.27], [0.5, 0.56], [0.9, 0.27]])
		"cases":
			_line([[0.2, 0.16], [0.8, 0.16], [0.8, 0.9], [0.2, 0.9]], true)
			draw_rect(Rect2(Q(0.36, 0.08), Vector2(s * 0.28, s * 0.14)), color)
			_line([[0.32, 0.42], [0.68, 0.42]])
			_line([[0.32, 0.58], [0.68, 0.58]])
			_line([[0.32, 0.74], [0.56, 0.74]])
		"browser":
			draw_arc(Q(0.5, 0.5), s * 0.38, 0, TAU, 32, color, thick * size.x / 40.0, true)
			_line([[0.12, 0.5], [0.88, 0.5]])
			draw_arc(Q(0.5, 0.5), s * 0.38, -PI / 2, PI / 2, 24, color, 0.1)
			var pts := PackedVector2Array()
			for i in 25:
				var a := -PI / 2 + PI * i / 24.0
				pts.append(Q(0.5, 0.5) + Vector2(cos(a) * s * 0.16, sin(a) * s * 0.38))
			draw_polyline(pts, color, thick * size.x / 40.0, true)
			var pts2 := PackedVector2Array()
			for i in 25:
				var a := PI / 2 + PI * i / 24.0
				pts2.append(Q(0.5, 0.5) + Vector2(cos(a) * s * 0.16, sin(a) * s * 0.38))
			draw_polyline(pts2, color, thick * size.x / 40.0, true)
		"cart":
			_line([[0.06, 0.18], [0.2, 0.18], [0.3, 0.66], [0.82, 0.66], [0.9, 0.32], [0.24, 0.32]])
			draw_circle(Q(0.36, 0.82), s * 0.06, color)
			draw_circle(Q(0.74, 0.82), s * 0.06, color)
		"orders":
			_line([[0.14, 0.32], [0.5, 0.14], [0.86, 0.32], [0.86, 0.72], [0.5, 0.9], [0.14, 0.72]], true)
			_line([[0.14, 0.32], [0.5, 0.5], [0.86, 0.32]])
			_line([[0.5, 0.5], [0.5, 0.9]])
		"office":
			_line([[0.18, 0.9], [0.18, 0.14], [0.62, 0.14], [0.62, 0.9]])
			_line([[0.62, 0.42], [0.86, 0.42], [0.86, 0.9]])
			_line([[0.08, 0.9], [0.94, 0.9]])
			for y in [0.28, 0.46, 0.64]:
				_line([[0.3, y], [0.5, y]])
		"back":
			_line([[0.62, 0.16], [0.28, 0.5], [0.62, 0.84]])
		"search":
			draw_arc(Q(0.42, 0.42), s * 0.26, 0, TAU, 28, color, thick * size.x / 40.0, true)
			_line([[0.62, 0.62], [0.88, 0.88]])
		"clock":
			draw_arc(Q(0.5, 0.5), s * 0.4, 0, TAU, 28, color, thick * size.x / 40.0, true)
			_line([[0.5, 0.24], [0.5, 0.5], [0.7, 0.6]])
		"news":
			_line([[0.12, 0.2], [0.88, 0.2], [0.88, 0.84], [0.12, 0.84]], true)
			draw_rect(Rect2(Q(0.22, 0.32), Vector2(s * 0.26, s * 0.22)), color)
			for y in [0.36, 0.48, 0.64, 0.74]:
				_line([[0.56 if y < 0.6 else 0.22, y], [0.78, y]])
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2 + TAU * i / 10.0
				var r := 0.42 if i % 2 == 0 else 0.18
				pts.append(Q(0.5, 0.52) + Vector2(cos(a), sin(a)) * r * s)
			draw_colored_polygon(pts, color)
		"compare":
			_line([[0.14, 0.2], [0.42, 0.2], [0.42, 0.82], [0.14, 0.82]], true)
			_line([[0.58, 0.2], [0.86, 0.2], [0.86, 0.82], [0.58, 0.82]], true)
		"chat":
			_line([[0.12, 0.2], [0.88, 0.2], [0.88, 0.68], [0.46, 0.68], [0.24, 0.86], [0.26, 0.68], [0.12, 0.68]], true)
			for x in [0.34, 0.5, 0.66]:
				draw_circle(Q(x, 0.44), s * 0.045, color)
		"me":
			draw_arc(Q(0.5, 0.34), s * 0.17, 0, TAU, 24, color, thick * size.x / 40.0, true)
			var arc := PackedVector2Array()
			for i in 21:
				var a := PI + PI * i / 20.0
				arc.append(Q(0.5, 0.9) + Vector2(cos(a) * s * 0.34, sin(a) * s * 0.3))
			draw_polyline(arc, color, thick * size.x / 40.0, true)
		"fwd":
			_line([[0.38, 0.16], [0.72, 0.5], [0.38, 0.84]])
		"lock":
			draw_rect(Rect2(Q(0.22, 0.46), Vector2(s * 0.56, s * 0.42)), color)
			draw_arc(Q(0.5, 0.44), s * 0.19, PI, TAU, 16, color, thick * size.x / 40.0, true)
			_line([[0.31, 0.44], [0.31, 0.5]])
			_line([[0.69, 0.44], [0.69, 0.5]])
		"book":
			_line([[0.5, 0.24], [0.5, 0.86]])
			_line([[0.5, 0.24], [0.1, 0.16], [0.1, 0.78], [0.5, 0.86], [0.9, 0.78], [0.9, 0.16]], true)
		"info":
			draw_arc(Q(0.5, 0.5), s * 0.4, 0, TAU, 28, color, thick * size.x / 40.0, true)
			draw_circle(Q(0.5, 0.31), s * 0.05, color)
			_line([[0.5, 0.44], [0.5, 0.74]])
		"phone":
			_line([[0.3, 0.1], [0.7, 0.1], [0.7, 0.9], [0.3, 0.9]], true)
			_line([[0.44, 0.8], [0.56, 0.8]])
		_:
			draw_circle(Q(0.5, 0.5), s * 0.3, color)
