class_name AdPlayer
extends PanelContainer
## A full-screen fake video: a few caption scenes over a product shot, with a
## countdown. The result is reported once, when it finishes or is closed.

var brand: Dictionary
var mode := "reward" # reward | skip | forced
var _done: Callable
var _reported := false
var _secs := 6.0
var _t := 0.0
var _scene := -1
var _headline: Label
var _count: Label
var _bar: ColorRect
var _art: Control
var _end_btn: Button

func setup(desk: Node, b: Dictionary, how: String, done: Callable) -> void:
	brand = b
	mode = how
	_done = done
	_secs = float(b.get("seconds", Data.ads.get("video_seconds", 6)))
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fg := Color(b.fg)
	var sb := UI.box(Color(b.bg))
	sb.content_margin_left = 44
	sb.content_margin_right = 44
	sb.content_margin_top = 28 + desk._safe_top()
	sb.content_margin_bottom = 44
	add_theme_stylebox_override("panel", sb)
	var v := UI.vbox(22)
	var top := UI.hbox(12)
	top.custom_minimum_size.y = 72
	var tag := UI.chip("REQUIRED VIEWING" if mode == "forced" else "ADVERTISEMENT", Color(fg, 0.18), fg, UI.TINY, "bold")
	top.add_child(tag)
	top.add_child(UI.spacer())
	_count = UI.lbl("", UI.SMALL, fg, "bold", false)
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(_count)
	if mode != "forced":
		top.add_child(_quiet_btn("Skip" if mode == "skip" else "Close", fg))
		UI.on_back(self, close)
	v.add_child(top)
	v.add_child(UI.spacer(0, true))
	var p := Data.product(String(b.get("art", "")))
	if not p.is_empty():
		var shot := p.duplicate()
		shot["retailer"] = "none"
		var frame := UI.panel(Color.WHITE, 28, 0)
		frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		frame.add_child(ProductArt.new().setup(shot, Vector2(340, 340)))
		_art = frame
		v.add_child(frame)
	_headline = UI.lbl("", 52, fg, String(b.font))
	_headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_headline.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_headline.custom_minimum_size.y = 260
	v.add_child(_headline)
	v.add_child(UI.spacer(0, true))
	var name_l := UI.lbl(b.name, UI.H1, fg, String(b.font))
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var tl := UI.lbl(b.tag, UI.SMALL, Color(fg, 0.85), "medium")
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tl)
	# The button's space is always there, so nothing jumps when it appears.
	_end_btn = UI.btn("Done", close, "custom", UI.BODY, [fg, Color(b.bg)])
	_end_btn.custom_minimum_size.y = 92
	_end_btn.modulate.a = 0.0
	_end_btn.disabled = true
	v.add_child(_end_btn)
	var track := Control.new()
	track.custom_minimum_size.y = 8
	var bg := ColorRect.new()
	bg.color = Color(fg, 0.2)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	track.add_child(bg)
	_bar = ColorRect.new()
	_bar.color = fg
	_bar.anchor_bottom = 1.0
	track.add_child(_bar)
	v.add_child(track)
	add_child(v)
	_step()

func _quiet_btn(label: String, fg: Color) -> Button:
	var b := UI.btn(label, close, "custom", UI.SMALL, [Color(fg, 0.18), fg])
	b.custom_minimum_size = Vector2(120, 68)
	return b

func _process(delta: float) -> void:
	if not _reported:
		_t += delta
		_step()

func _step() -> void:
	_bar.anchor_right = clampf(_t / _secs, 0.0, 1.0)
	var lines: Array = brand.lines
	var i := mini(int(_t / _secs * lines.size()), lines.size() - 1)
	if i != _scene:
		_scene = i
		_headline.text = lines[i]
		_enter_scene()
	if _t >= _secs:
		_finish()
		return
	var left := ceili(_secs - _t)
	_count.text = {"reward": "Reward in %d", "skip": "%d", "forced": "Cannot be skipped · %d"}[mode] % left

func _enter_scene() -> void:
	if not is_inside_tree() or G.settings.get("reduce_motion", false):
		return
	var tw := create_tween().set_parallel()
	_headline.modulate.a = 0.0
	if brand.style == "shout":
		Sfx.play("stamp", 1.3)
		_headline.pivot_offset = _headline.size / 2.0
		_headline.scale = Vector2(1.4, 1.4)
		tw.tween_property(_headline, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_headline, "modulate:a", 1.0, 0.1)
	else:
		tw.tween_property(_headline, "modulate:a", 1.0, 0.7)
	if _art:
		_art.pivot_offset = _art.size / 2.0
		var turn := 0.08 if brand.style == "shout" else 0.02
		tw.tween_property(_art, "rotation", turn if _scene % 2 == 0 else -turn, 0.2 if brand.style == "shout" else 1.8).set_trans(Tween.TRANS_SINE)

func _finish() -> void:
	_count.text = "Reward earned" if mode == "reward" else ""
	_end_btn.disabled = false
	_end_btn.modulate.a = 1.0
	Sfx.play("chime")
	UI.on_back(self, close)
	_report(true)

func close() -> void:
	_report(false)
	queue_free()

func _report(finished: bool) -> void:
	if _reported:
		return
	_reported = true
	_done.call(finished)

## Torn down with the screen: counts as closed early.
func _exit_tree() -> void:
	_report(false)
