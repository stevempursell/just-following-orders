extends Control
## Title screen.

var menu: VBoxContainer
var art: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.build_theme()
	var bg := ColorRect.new()
	bg.color = UI.PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	art = preload("res://scripts/ui/title_art.gd").new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(art)
	var v := UI.vbox(16)
	var m := UI.margin(v, 48, 130, 48, 70)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Let taps on empty space reach the conveyor art (hidden FPS toggle).
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(m)
	# Studio line + build version, always on screen (the parcel stamp scrolls away).
	var top := UI.hbox(10)
	var studio := UI.lbl("PROVISION SERVICES PRESENTS", UI.TINY, UI.INK2, "mono")
	studio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	studio.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(studio)
	var ver := UI.lbl("v" + str(ProjectSettings.get_setting("application/config/version", "?")), UI.TINY, UI.INK2, "mono")
	ver.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(ver)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var t1 := UI.lbl("JUST\nFOLLOWING\nORDERS", 92, UI.INK, "display")
	t1.add_theme_constant_override("line_spacing", -18)
	v.add_child(t1)
	v.add_child(UI.lbl("A purchasing simulation about doing your job very, very well.", UI.BODY, UI.INK2, "medium"))
	v.add_child(UI.spacer(0, true))
	menu = UI.vbox(14)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(menu)
	_build_menu()
	var cr := UI.lbl("© 2026 KnotTheory Games", UI.TINY, UI.INK2, "mono")
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cr)
	Sfx.play_music("music_title")

## Android's Back button: close the dialog on top, or leave the game.
func handle_back() -> void:
	if not UI.back_layer(self):
		G.save_settings()
		get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back()

func _build_menu() -> void:
	for c in menu.get_children():
		c.queue_free()
	if G.has_save():
		var info := _save_info()
		var cont := UI.btn("Continue", _continue, "dark", UI.H2)
		cont.custom_minimum_size.y = 96
		menu.add_child(cont)
		if info != "":
			var l := UI.lbl(info, UI.SMALL, UI.INK2, "medium")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			menu.add_child(l)
		menu.add_child(UI.btn("New game", _confirm_new, "secondary", UI.BODY))
	else:
		var ng := UI.btn("New game", _new_game, "dark", UI.H2)
		ng.custom_minimum_size.y = 96
		menu.add_child(ng)
	var row := UI.hbox(12)
	var s := UI.btn("Settings", _settings, "secondary", UI.SMALL)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(s)
	var cr := UI.btn("Credits", _credits, "secondary", UI.SMALL)
	cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cr)
	if not OS.has_feature("web") and not OS.has_feature("mobile"):
		var q := UI.btn("Quit", func(): get_tree().quit(), "secondary", UI.SMALL)
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(q)
	menu.add_child(row)

func _save_info() -> String:
	var f := FileAccess.open(G.save_path, FileAccess.READ)
	if f == null:
		return ""
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return ""
	if d.get("phase", "") == "ending":
		return "Week four complete" if int(d.get("day", 0)) >= int(Data.balance.get("demo_days", 26)) - 1 else "Week one complete · continue to week two"
	return "%s · %s" % [Cal.fmt_day_long(int(d.day)), Cal.fmt_clock(int(d.minute))]

func _continue() -> void:
	if G.load_game():
		get_tree().change_scene_to_file("res://scenes/desk.tscn")
	else:
		_toast("That save couldn't be read. Starting fresh.")
		_new_game()

func _confirm_new() -> void:
	_dialog("Start a new game?", "Your current progress will be overwritten.", "Start over", _new_game)

func _new_game() -> void:
	G.delete_save()
	G.new_game()
	var intro := preload("res://scripts/ui/story_view.gd").new()
	add_child(intro)
	UI.on_back(intro, func():
		if not intro.intro_back():
			intro.queue_free()
			_build_menu())
	intro.setup_intro(func(): get_tree().change_scene_to_file("res://scenes/desk.tscn"))

func _dialog(title: String, text: String, ok: String, cb: Callable) -> void:
	var layer := ColorRect.new()
	layer.color = Color(0.05, 0.07, 0.12, 0.6)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cc)
	var p := UI.panel(UI.PANEL, 22, 30)
	p.custom_minimum_size.x = 620
	var v := UI.vbox(18)
	v.add_child(UI.lbl(title, UI.H2, UI.INK, "black"))
	v.add_child(UI.lbl(text, UI.BODY, UI.INK2))
	var h := UI.hbox(12)
	var c := UI.btn("Cancel", layer.queue_free, "secondary")
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var o := UI.btn(ok, func():
		layer.queue_free()
		cb.call(), "danger")
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(c)
	h.add_child(o)
	v.add_child(h)
	p.add_child(v)
	cc.add_child(p)
	UI.on_back(layer, layer.queue_free)
	add_child(layer)

func _settings() -> void:
	var layer := ColorRect.new()
	layer.color = Color(0.05, 0.07, 0.12, 0.6)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cc)
	var p := UI.panel(UI.PANEL, 22, 30)
	p.custom_minimum_size.x = 640
	var v := UI.vbox(18)
	v.add_child(UI.lbl("Settings", UI.H2, UI.INK, "black"))
	for pair in [["Sound effects", "sfx"], ["Music", "music"]]:
		var h := UI.hbox(14)
		var l := UI.lbl(pair[0], UI.SMALL, UI.INK, "bold", false)
		l.custom_minimum_size.x = 220
		h.add_child(l)
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 1
		s.step = 0.05
		s.value = float(G.settings.get(pair[1], 0.7))
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.custom_minimum_size.y = 56
		s.value_changed.connect(func(val):
			G.settings[pair[1]] = val
			Sfx.update_volume())
		h.add_child(s)
		v.add_child(h)
	var ts := UI.hbox(10)
	ts.add_child(UI.lbl("Text size", UI.SMALL, UI.INK, "bold"))
	for opt in [["S", 0.9], ["M", 1.0], ["L", 1.15], ["XL", 1.3]]:
		var on: bool = is_equal_approx(float(G.settings.text_scale), opt[1])
		var b := UI.btn(opt[0], func():
			G.settings.text_scale = opt[1]
			G.save_settings()
			get_tree().reload_current_scene(), "primary" if on else "secondary", UI.SMALL)
		b.custom_minimum_size = Vector2(80, 64)
		ts.add_child(b)
	v.add_child(ts)
	v.add_child(UI.theme_picker(func(): get_tree().reload_current_scene()))
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
	rm.button_pressed = bool(G.settings.get("reduce_motion", false))
	rm.add_theme_font_size_override("font_size", UI.s(UI.SMALL))
	rm.toggled.connect(func(on): G.settings.reduce_motion = on)
	v.add_child(rm)
	var done := func():
		G.save_settings()
		layer.queue_free()
	v.add_child(UI.btn("Done", done, "dark"))
	p.add_child(v)
	cc.add_child(p)
	UI.on_back(layer, done)
	add_child(layer)

func _credits() -> void:
	_dialog_info("Credits", "Just Following Orders, by KnotTheory Games.\n\nDesign, writing, code, art and audio by KnotTheory Games. All products, retailers, people and towns are fictional.\n\nBuilt with Godot 4.7. Fonts: Inter, DM Serif Display, IBM Plex Mono, Archivo Black, Bowlby One SC (SIL Open Font License) and Special Elite (Apache 2.0).")

func _dialog_info(title: String, text: String) -> void:
	var layer := ColorRect.new()
	layer.color = Color(0.05, 0.07, 0.12, 0.6)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(cc)
	var p := UI.panel(UI.PANEL, 22, 30)
	p.custom_minimum_size.x = 640
	var v := UI.vbox(18)
	v.add_child(UI.lbl(title, UI.H2, UI.INK, "black"))
	v.add_child(UI.lbl(text, UI.SMALL, UI.INK2))
	if title == "Credits":
		v.add_child(_studio_logo())
		var cr := UI.lbl("© 2026 KnotTheory Games", UI.SMALL, UI.INK, "bold")
		cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cr)
	v.add_child(UI.btn("Close", layer.queue_free, "dark"))
	p.add_child(v)
	cc.add_child(p)
	UI.on_back(layer, layer.queue_free)
	add_child(layer)

## The KnotTheory Games lockup, cut from the clean portrait splash (the
## standalone lockup PNGs carry crop artifacts at their edges).
func _studio_logo() -> Control:
	var at := AtlasTexture.new()
	at.atlas = load("res://assets/branding/splash_portrait_1080x1920.png")
	at.region = Rect2(240, 680, 600, 560)
	var p := UI.panel(Color("#2E2B28"), 16, 12)
	var tr := TextureRect.new()
	tr.texture = at
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(0, 300)
	p.add_child(tr)
	return p

func _toast(t: String) -> void:
	push_warning(t)
