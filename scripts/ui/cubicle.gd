class_name Cubicle
extends Control
## Desk 4, drawn: partition walls, the desk, and whatever you've bought for it.
## Items are ProductArt thumbnails placed by kind (wall, desk back, desk front, floor).

const WALL := ["poster", "frame"]
const BACK := ["monitor", "lamp"]
const FLOOR := ["chair"]

var _items: Array = []

func setup(items: Array) -> Cubicle:
	_items = items
	custom_minimum_size = Vector2(0, 420)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_place.call_deferred()
	resized.connect(_place)
	return self

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color("#B9B3A6"))
	# fabric partition with a darker trim
	draw_rect(Rect2(0, 0, w, h * 0.62), Color("#8E97A3"))
	for i in int(w / 6):
		draw_line(Vector2(i * 6, 0), Vector2(i * 6, h * 0.62), Color(0, 0, 0, 0.04), 1)
	draw_rect(Rect2(0, 0, w, 10), Color("#5B6470"))
	draw_rect(Rect2(0, h * 0.6, w, 8), Color("#5B6470"))
	# desk top and front
	draw_rect(Rect2(0, h * 0.62, w, h * 0.12), Color("#D9CBB0"))
	draw_rect(Rect2(0, h * 0.74, w, h * 0.26), Color("#C2B394"))
	draw_rect(Rect2(w * 0.04, h * 0.1, w * 0.3, 26), Color("#EDEAE2"))
	var f := UI.font("mono_bold")
	draw_string(f, Vector2(w * 0.04 + 10, h * 0.1 + 19), "DESK 4  ·  0416", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#5B6470"))
	if _items.is_empty():
		draw_string(UI.font("medium"), Vector2(w * 0.04, h * 0.88), "Nothing of yours here yet.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0, 0, 0, 0.45))

func _place() -> void:
	for c in get_children():
		c.queue_free()
	var w := size.x
	var h := size.y
	if w <= 0:
		return
	var rows := {"wall": [], "back": [], "front": [], "floor": []}
	for e in _items:
		var p := Data.product(e.pid)
		var k := String(p.get("art", {}).get("kind", ""))
		var row := "front"
		if k in WALL:
			row = "wall"
		elif k in BACK:
			row = "back"
		elif k in FLOOR:
			row = "floor"
		rows[row].append(p)
	_row(rows.wall, h * 0.16, h * 0.3, w * 0.4, w * 0.98)
	_row(rows.back, h * 0.3, h * 0.33, w * 0.04, w * 0.7)
	_row(rows.front, h * 0.56, h * 0.17, w * 0.04, w * 0.98)
	_row(rows.floor, h * 0.74, h * 0.26, w * 0.72, w * 0.98)
	queue_redraw()

func _row(items: Array, y: float, sz: float, x0: float, x1: float) -> void:
	if items.is_empty():
		return
	var step := minf(sz * 1.05, (x1 - x0) / items.size())
	for i in items.size():
		var p: Dictionary = items[i].duplicate()
		p["retailer"] = "none"
		var a := ProductArt.new().setup(p, Vector2(sz, sz))
		a.size = Vector2(sz, sz)
		a.position = Vector2(x0 + i * step, y)
		add_child(a)
