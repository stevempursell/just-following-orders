class_name Tacky
extends Control
## Tacky: the ProvisionOS desktop helper, an animated thumbtack with googly
## eyes. Each mechanic is explained once, by Tacky, the first time the player
## meets it. Tips live in data/tacky.json. Tacky never blocks input outside its
## own bubble, and can be unpinned from Office settings.

signal dismissed

var pin: TackyPin
var bubble: PanelContainer
var text_lbl: Label
var _queue: Array = []
var _showing := false
var _shown_at := 0

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Queue a tip. Returns true if it will be shown.
func say(text: String) -> bool:
	if text == "":
		return false
	_queue.append(text)
	if not _showing:
		_next.call_deferred()
	return true

func is_showing() -> bool:
	return _showing

func _next() -> void:
	if _queue.is_empty():
		_showing = false
		return
	_showing = true
	_shown_at = Time.get_ticks_msec()
	_build(String(_queue.pop_front()))

func _build(text: String) -> void:
	for c in get_children():
		c.queue_free()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.anchor_left = 0.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = 14
	row.offset_right = -14
	row.offset_bottom = -124
	row.offset_top = -124
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	pin = TackyPin.new()
	pin.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(pin)
	bubble = PanelContainer.new()
	var sb := UI.box(UI.PANEL, 18, UI.CORAL, 3, 16)
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	bubble.add_theme_stylebox_override("panel", sb)
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.size_flags_vertical = Control.SIZE_SHRINK_END
	bubble.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := UI.vbox(8)
	v.add_child(UI.lbl("TACKY  ·  DESKTOP HELPER", UI.TINY, UI.CORAL, "black"))
	text_lbl = UI.lbl(text, UI.SMALL, UI.INK, "medium")
	text_lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	v.add_child(text_lbl)
	var h := UI.hbox(10)
	var unpin := UI.btn("Unpin Tacky", _unpin, "ghost", UI.TINY)
	unpin.custom_minimum_size.y = 48
	h.add_child(unpin)
	h.add_child(UI.spacer())
	var ok := UI.btn("Got it", _close, "primary", UI.SMALL)
	ok.custom_minimum_size = Vector2(130, 52)
	h.add_child(ok)
	v.add_child(h)
	bubble.add_child(v)
	row.add_child(bubble)
	_enter()

func _enter() -> void:
	Sfx.play("stamp", 1.6)
	if G.settings.get("reduce_motion", false):
		return
	bubble.modulate.a = 0.0
	pin.drop_in()
	text_lbl.visible_ratio = 0.0
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(bubble, "modulate:a", 1.0, 0.18)
	var secs := clampf(text_lbl.text.length() / 120.0, 0.4, 1.2)
	tw.tween_property(text_lbl, "visible_ratio", 1.0, secs)
	tw.tween_callback(func():
		if is_instance_valid(pin):
			pin.talking = false)
	pin.talking = true

func _close() -> void:
	if not is_instance_valid(bubble):
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	tw.tween_callback(func():
		for c in get_children():
			c.queue_free()
		modulate.a = 1.0
		dismissed.emit()
		_next())

func _unpin() -> void:
	_queue.clear()
	G.settings.tacky = false
	G.save_settings()
	text_lbl.text = String(Data.tacky.get("unpin", ""))
	text_lbl.visible_ratio = 1.0
	pin.sad = true
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_callback(_close)

## The player moved on: a tip that has had a few seconds on screen goes away.
func on_navigate() -> void:
	if _showing and is_instance_valid(bubble) and Time.get_ticks_msec() - _shown_at >= 3000:
		_close()

## Close whatever is showing and forget the queue (day end, title).
func clear() -> void:
	_queue.clear()
	for c in get_children():
		c.queue_free()
	_showing = false


## The thumbtack itself: red dome, collar, steel point stuck into the screen
## edge, and googly eyes that wobble a beat behind the head.
class TackyPin:
	extends Control

	var t := 0.0
	var talking := false
	var sad := false
	var _drop := 1.0 # 1 = fully dropped in
	var _blink := 0.0
	var _next_blink := 2.5
	var _eye_lag := Vector2.ZERO
	var _prev_head := Vector2.ZERO

	func _init() -> void:
		custom_minimum_size = Vector2(100, 150)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func drop_in() -> void:
		_drop = 0.0
		var tw := create_tween()
		tw.tween_property(self, "_drop", 1.0, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

	func _process(delta: float) -> void:
		t += delta
		_next_blink -= delta
		if _next_blink <= 0.0:
			_blink = 0.14
			_next_blink = randf_range(2.0, 4.5)
		_blink = maxf(0.0, _blink - delta)
		queue_redraw()

	func _draw() -> void:
		var still: bool = G.settings.get("reduce_motion", false)
		var w := size.x
		var h := size.y
		var base := Vector2(w * 0.5, h - 8) # where the point goes in
		var bob := 0.0 if still else sin(t * 2.2) * 4.0
		if talking and not still:
			bob += absf(sin(t * 14.0)) * -5.0
		var lean := deg_to_rad(-8.0 + (0.0 if still else sin(t * 1.3) * 5.0))
		if sad:
			lean = deg_to_rad(18.0)
		var lift := (1.0 - _drop) * -260.0
		var dir := Vector2(sin(lean), -cos(lean)) # from point toward head
		var shaft_len := 46.0
		var collar := base + dir * shaft_len + Vector2(0, bob + lift)
		var head := collar + dir * 40.0
		# Shadow on the "screen".
		draw_circle(base + Vector2(10, 2), 9.0, Color(0, 0, 0, 0.18))
		# Steel point
		var perp := Vector2(-dir.y, dir.x)
		var tip := base + Vector2(0, lift * 0.0)
		draw_colored_polygon(PackedVector2Array([collar + perp * 4.5, collar - perp * 4.5, tip]), Color("#B8C0CA"))
		draw_line(collar + perp * 1.5, tip, Color(1, 1, 1, 0.55), 1.5)
		# Collar (the flat disc under the dome)
		var cpts := PackedVector2Array()
		for i in 24:
			var a := TAU * i / 24.0
			cpts.append(collar + perp * cos(a) * 30.0 + dir * sin(a) * 9.0)
		draw_colored_polygon(cpts, Color("#B3261E"))
		# Body: tapered neck from collar to dome
		draw_colored_polygon(PackedVector2Array([
			collar + perp * 17.0, collar - perp * 17.0,
			head - perp * 22.0 - dir * 6.0, head + perp * 22.0 - dir * 6.0]), Color("#D6372C"))
		# Dome
		draw_circle(head, 31.0, Color("#E2463A"))
		draw_circle(head + perp * 10.0 + dir * 12.0, 9.0, Color(1, 1, 1, 0.35))
		# Googly eyes: pupils swing behind the head's motion.
		var move := head - _prev_head
		_prev_head = head
		_eye_lag = _eye_lag.lerp(-move * 1.6 + Vector2(0, 2.5), 0.25)
		_eye_lag = _eye_lag.limit_length(5.0)
		for side in [-1.0, 1.0]:
			var ec: Vector2 = head + perp * (12.0 * side) - dir * 2.0
			draw_circle(ec, 11.0, Color.WHITE)
			draw_arc(ec, 11.0, 0, TAU, 24, Color(0, 0, 0, 0.35), 1.5)
			if _blink > 0.0 or sad:
				draw_line(ec - perp * 8.0, ec + perp * 8.0, Color("#1A1A1A"), 3.0)
			else:
				var look := Vector2(-3.0, 1.0) if not talking else Vector2(4.0 * sin(t * 3.0), 0)
				draw_circle(ec + _eye_lag + look, 5.0, Color("#1A1A1A"))
		# Mouth: a small open "o" while talking, a flat line otherwise.
		var mc := head - dir * 17.0
		if talking and not still and fmod(t, 0.24) < 0.12:
			draw_circle(mc, 4.5, Color("#5A0F0A"))
		elif sad:
			draw_arc(mc - dir * 4.0, 7.0, lean + PI * 1.15, lean + PI * 1.85, 8, Color("#5A0F0A"), 2.5)
		else:
			draw_arc(mc + dir * 4.0, 7.0, lean + PI * 0.15, lean + PI * 0.85, 8, Color("#5A0F0A"), 2.5)
