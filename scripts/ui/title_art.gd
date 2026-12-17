extends Control
## Title illustration: parcels riding a conveyor out of frame, forever.

var t := 0.0
## One parcel is stamped with the build version.
var LABELS := ["FRAGILE", "THIS SIDE UP", "", "DO NOT OPEN", "v" + str(ProjectSettings.get_setting("application/config/version", "?")), "KEEP FROZEN", "", "PERISHABLE"]
var _taps := 0
var _last_tap := 0

func _ready() -> void:
	# Five quick taps anywhere on the art toggle the hidden FPS readout.
	mouse_filter = Control.MOUSE_FILTER_STOP

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var now := Time.get_ticks_msec()
		_taps = _taps + 1 if now - _last_tap < 600 else 1
		_last_tap = now
		if _taps >= 5:
			_taps = 0
			Fps.toggle()

func _process(delta: float) -> void:
	if G.settings.get("reduce_motion", false):
		return
	t += delta
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var belt_y := h * 0.6
	# belt
	draw_rect(Rect2(0, belt_y, w, 22), Color("#1F2A44"))
	draw_rect(Rect2(0, belt_y + 22, w, 8), Color("#161C2C"))
	var off := fmod(t * 60.0, 40.0)
	var x := -40.0 + off
	while x < w + 40:
		draw_circle(Vector2(x, belt_y + 11), 6, Color("#3A4664"))
		x += 40
	# parcels
	var spacing := 210.0
	var n := int(w / spacing) + 3
	for i in n:
		var px := fmod(t * 60.0 + i * spacing, w + spacing * 2) - spacing
		var idx := (i * 7 + int((t * 60.0 + i * spacing) / (w + spacing * 2))) % LABELS.size()
		var bw := 120.0 + (idx % 3) * 30.0
		var bh := 90.0 + (idx % 2) * 50.0
		if LABELS[idx] == "KEEP FROZEN":
			bw = 190.0
			bh = 120.0
		var r := Rect2(px, belt_y - bh, bw, bh)
		var col := Color("#C99B5F") if idx % 2 == 0 else Color("#B88A4F")
		draw_rect(r, col)
		draw_rect(Rect2(px + bw * 0.42, belt_y - bh, bw * 0.16, bh), Color(1, 1, 1, 0.18))
		draw_rect(Rect2(px, belt_y - bh, bw, 6), col.darkened(0.15))
		if LABELS[idx] != "":
			var f := UI.font("mono_bold")
			draw_string(f, Vector2(px + 10, belt_y - bh * 0.35), LABELS[idx], HORIZONTAL_ALIGNMENT_LEFT, bw - 20, 15, Color(0.1, 0.1, 0.1, 0.75))
		# shipping label
		draw_rect(Rect2(px + bw - 48, belt_y - bh + 16, 36, 26), Color("#F7F3EA"))
		draw_line(Vector2(px + bw - 44, belt_y - bh + 24), Vector2(px + bw - 16, belt_y - bh + 24), Color("#555555"), 2)
		draw_line(Vector2(px + bw - 44, belt_y - bh + 32), Vector2(px + bw - 22, belt_y - bh + 32), Color("#999999"), 2)
	# floor
	draw_rect(Rect2(0, belt_y + 30, w, h - belt_y - 30), Color("#E9E2D3") if not UI.dark else Color("#1A1E26"))
