class_name UI
extends RefCounted
## Widget factory and visual identity for ProvisionOS (the company tablet).
## All UI is built in code from these helpers so styling stays consistent.

# Palette. These are static vars, not consts, so dark mode can swap them.
# Screens are built in code and rebuilt on a theme change, so every widget
# reads the live palette when it is made.
static var PAPER := Color("#F3EEE3")
static var PANEL := Color("#FFFDF8")
static var CARD := Color("#FFFFFF") # listing cards, inputs: pure white in light mode
static var INK := Color("#1F2A44")
static var INK2 := Color("#5B6B82")
static var LINE := Color("#DDD5C4")
static var TEAL := Color("#1E7F74")
static var TEAL_DARK := Color("#155E56") # teal text on pale teal
static var CORAL := Color("#E2574C")
static var MUSTARD := Color("#E9B949")
static var GREEN := Color("#3C9D5D")
static var NIGHT := Color("#161C2C")
static var SLAB := Color("#1F2A44") # dark panels that carry white text
static var PAL := Color("#0B5D47") # PAL Messenger brand: status bar, your own chat bubbles
static var dark := false

const LIGHT_PALETTE := {
	"PAPER": Color("#F3EEE3"), "PANEL": Color("#FFFDF8"), "CARD": Color("#FFFFFF"),
	"INK": Color("#1F2A44"), "INK2": Color("#5B6B82"), "LINE": Color("#DDD5C4"),
	"TEAL": Color("#1E7F74"), "TEAL_DARK": Color("#155E56"), "CORAL": Color("#E2574C"),
	"MUSTARD": Color("#E9B949"), "GREEN": Color("#3C9D5D"), "NIGHT": Color("#161C2C"),
	"SLAB": Color("#1F2A44"), "PAL": Color("#0B5D47"),
}
const DARK_PALETTE := {
	"PAPER": Color("#14171D"), "PANEL": Color("#1E222A"), "CARD": Color("#232832"),
	"INK": Color("#E6E2D8"), "INK2": Color("#9AA4B4"), "LINE": Color("#343A46"),
	"TEAL": Color("#2E9A8B"), "TEAL_DARK": Color("#8ED8CD"), "CORAL": Color("#EE6A5F"),
	"MUSTARD": Color("#E9B949"), "GREEN": Color("#4DB874"), "NIGHT": Color("#0B0D12"),
	"SLAB": Color("#2B3346"), "PAL": Color("#0E5443"),
}

## Theme setting: "light", "dark" or "system".
static func wants_dark(mode: String) -> bool:
	match mode:
		"dark": return true
		"light": return false
	return system_dark()

static func system_dark() -> bool:
	if OS.has_feature("web"):
		var r = JavaScriptBridge.eval("!!(window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches)", true)
		return r == true
	if DisplayServer.is_dark_mode_supported():
		return DisplayServer.is_dark_mode()
	return false

static func apply_palette(want_dark: bool) -> void:
	dark = want_dark
	var pal: Dictionary = DARK_PALETTE if want_dark else LIGHT_PALETTE
	PAPER = pal.PAPER; PANEL = pal.PANEL; CARD = pal.CARD
	INK = pal.INK; INK2 = pal.INK2; LINE = pal.LINE
	TEAL = pal.TEAL; TEAL_DARK = pal.TEAL_DARK; CORAL = pal.CORAL
	MUSTARD = pal.MUSTARD; GREEN = pal.GREEN; NIGHT = pal.NIGHT; SLAB = pal.SLAB; PAL = pal.PAL
	RenderingServer.set_default_clear_color(PAPER)

## A pale tinted surface (info box, highlight, note paper). In dark mode it
## becomes a dark surface with a hint of the same hue.
static func tint(light: Color) -> Color:
	if not dark:
		return light
	var base := PANEL
	if light.s < 0.04:
		return Color(base.lightened(0.03), light.a)
	var hue := Color.from_hsv(light.h, 0.55, 0.55)
	return Color(base.lerp(hue, 0.16), light.a)

## A dark text color chosen for a pale surface. In dark mode it becomes a
## light color of the same hue so it reads on the dark tint.
static func tone(c: Color) -> Color:
	if not dark:
		return c
	if c.s < 0.08:
		return Color(INK.lerp(INK2, clampf(c.v * 1.4, 0.0, 1.0)), c.a)
	return Color(Color.from_hsv(c.h, minf(c.s, 0.55), 0.88), c.a)

const BODY := 26
const SMALL := 23
const TINY := 20
const H2 := 31
const H1 := 40

static var _fonts := {}

static func font(kind: String = "regular") -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var f: Font
	match kind:
		"regular", "medium", "bold", "black":
			var base: FontFile = load("res://assets/fonts/Inter.ttf")
			var v := FontVariation.new()
			v.base_font = base
			var w: int = {"regular": 420, "medium": 560, "bold": 700, "black": 860}[kind]
			v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
			f = v
		"serif":
			f = load("res://assets/fonts/DMSerifDisplay.ttf")
		"mono":
			f = load("res://assets/fonts/IBMPlexMono.ttf")
		"mono_bold":
			f = load("res://assets/fonts/IBMPlexMono-Bold.ttf")
		"display":
			f = load("res://assets/fonts/ArchivoBlack.ttf")
		"bargain":
			f = load("res://assets/fonts/BowlbyOneSC.ttf")
		"type":
			f = load("res://assets/fonts/SpecialElite.ttf")
		_:
			f = font("regular")
	_fonts[kind] = f
	return f

## Width to pass to an antialiased draw_line/arc/polyline so it looks `w` wide.
## Godot 4.7 narrows antialiased lines to make up for their soft edge (it didn't
## in 4.5), which thinned the icons. This is the inverse of the engine's
## RendererCanvasCull::canvas_item_get_compensated_antialiasing_width().
static func aa_width(w: float) -> float:
	if w <= 1.25:
		return w * 2.0
	if w <= 4.375:
		return (0.25 + sqrt(0.8 * w - 0.4375)) / 0.4
	return w + 0.625

static func s(size: int) -> int:
	return int(round(size * float(G.settings.get("text_scale", 1.0))))

static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font("regular")
	t.default_font_size = s(BODY)
	t.set_color("font_color", "Label", INK)
	t.set_color("default_color", "RichTextLabel", INK)
	for st in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(st, "CheckButton", INK)
	t.set_font("bold_font", "RichTextLabel", font("bold"))
	t.set_font("italics_font", "RichTextLabel", font("medium"))
	t.set_font("mono_font", "RichTextLabel", font("mono"))
	# Scrollbars: slim and quiet.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(INK, 0.25)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 3
	sb.content_margin_right = 3
	t.set_stylebox("grabber", "VScrollBar", sb)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb)
	t.set_stylebox("grabber_pressed", "VScrollBar", sb)
	var empty := StyleBoxEmpty.new()
	t.set_stylebox("scroll", "VScrollBar", empty)
	t.set_stylebox("scroll", "HScrollBar", empty)
	# LineEdit
	var le := box(CARD, 12, LINE, 2)
	le.content_margin_left = 18
	le.content_margin_right = 18
	le.content_margin_top = 14
	le.content_margin_bottom = 14
	t.set_stylebox("normal", "LineEdit", le)
	var lef := le.duplicate()
	lef.border_color = TEAL
	t.set_stylebox("focus", "LineEdit", lef)
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(INK2, 0.7))
	t.set_color("caret_color", "LineEdit", TEAL)
	t.set_font_size("font_size", "LineEdit", s(BODY))
	# HSlider
	var track := box(LINE, 6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", track)
	var fill := box(TEAL, 6)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _circle_tex(34, TEAL))
	t.set_icon("grabber_highlight", "HSlider", _circle_tex(38, TEAL_DARK))
	return t

static func _circle_tex(d: int, c: Color) -> ImageTexture:
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var r := d / 2.0
	for y in d:
		for x in d:
			var dist := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var a := clampf(r - dist, 0.0, 1.0)
			var col := c if dist < r - 4 else Color.WHITE
			col.a = a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

static func box(bg: Color, radius: int = 0, border: Color = Color.TRANSPARENT, bw: int = 0, pad: int = 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.set_corner_radius_all(radius)
	if bw > 0:
		b.border_color = border
		b.set_border_width_all(bw)
	b.content_margin_left = pad
	b.content_margin_right = pad
	b.content_margin_top = pad
	b.content_margin_bottom = pad
	b.anti_aliasing = true
	return b

static func lbl(text: String, size: int = BODY, color: Color = INK, kind: String = "regular", wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(kind))
	l.add_theme_font_size_override("font_size", s(size))
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func rich(bbcode: String, size: int = BODY, color: Color = INK, kind: String = "regular") -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_theme_font_override("normal_font", font(kind))
	r.add_theme_font_override("bold_font", font("bold") if kind == "regular" or kind == "medium" else font(kind))
	r.add_theme_font_size_override("normal_font_size", s(size))
	r.add_theme_font_size_override("bold_font_size", s(size))
	r.add_theme_color_override("default_color", color)
	r.add_theme_constant_override("line_separation", 4)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	r.selection_enabled = false
	r.text = bbcode
	return r

static func esc(t: String) -> String:
	return t.replace("[", "[lb]")

static func vbox(sep: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v

static func hbox(sep: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func margin(c: Control, l: int, t: int = -1, r: int = -1, b: int = -1) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", l if t < 0 else t)
	m.add_theme_constant_override("margin_right", l if r < 0 else r)
	m.add_theme_constant_override("margin_bottom", (l if t < 0 else t) if b < 0 else b)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if c:
		m.add_child(c)
	return m

static func panel(bg: Color = PANEL, radius: int = 18, pad: int = 22, border: Color = LINE, bw: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, radius, border, bw, pad))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

static func card() -> PanelContainer:
	var p := panel(PANEL, 18, 22, LINE, 2)
	return p

static func spacer(h: int = 0, v: bool = false) -> Control:
	var c := Control.new()
	if v:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func gap(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(1, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func sep(color: Color = LINE) -> Control:
	var c := ColorRect.new()
	c.color = color
	c.custom_minimum_size = Vector2(0, 2)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## What Android's Back button does while this layer is on top.
static func on_back(layer: Control, cb: Callable) -> void:
	layer.set_meta("on_back", cb)

## Send Back to host's topmost child. False if that child doesn't handle it, so
## Back never reaches a layer hidden under another.
static func back_layer(host: Node) -> bool:
	for i in range(host.get_child_count() - 1, -1, -1):
		var c := host.get_child(i)
		if c.is_queued_for_deletion():
			continue
		if not c.has_meta("on_back"):
			return false
		(c.get_meta("on_back") as Callable).call()
		return true
	return false

## Buttons. kind: primary | secondary | ghost | danger | dark | custom (use colors)
static func btn(text: String, cb: Callable = Callable(), kind: String = "primary", size: int = BODY, colors: Array = []) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 76)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font("bold"))
	b.add_theme_font_size_override("font_size", s(size))
	var bg := TEAL
	var fg := Color.WHITE
	var border := Color.TRANSPARENT
	match kind:
		"secondary":
			bg = PANEL; fg = INK; border = LINE
		"ghost":
			bg = Color(0, 0, 0, 0); fg = TEAL
		"danger":
			bg = CORAL; fg = Color.WHITE
		"dark":
			bg = SLAB; fg = Color.WHITE
		"custom":
			bg = colors[0]; fg = colors[1]
			if colors.size() > 2:
				border = colors[2]
	var normal := box(bg, 14, border, 2 if border.a > 0 else 0, 0)
	normal.content_margin_left = 24
	normal.content_margin_right = 24
	normal.content_margin_top = 12
	normal.content_margin_bottom = 12
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.08) if bg.a > 0 else Color(TEAL, 0.08)
	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.12) if bg.a > 0 else Color(TEAL, 0.16)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(bg, 0.35) if bg.a > 0 else Color(0, 0, 0, 0)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(st, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.5))
	if cb.is_valid():
		b.pressed.connect(func():
			Sfx.play("click")
			cb.call())
	return b

## A whole-card tap target that holds arbitrary content.
static func tappable(content: Control, cb: Callable, bg: Color = PANEL, border: Color = LINE, radius: int = 18, pad: int = 22) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := box(bg, radius, border, 2 if border.a > 0 else 0, pad)
	var h := n.duplicate()
	h.bg_color = bg.lightened(0.04) if dark and bg.v < 0.4 else bg.darkened(0.03)
	var p := n.duplicate()
	p.bg_color = bg.lightened(0.08) if dark and bg.v < 0.4 else bg.darkened(0.07)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		m.add_theme_constant_override("margin_" + side, pad)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ignore_mouse(content)
	m.add_child(content)
	b.add_child(m)
	# Size the button to its content.
	b.resized.connect(func(): pass)
	m.minimum_size_changed.connect(func(): b.custom_minimum_size.y = m.get_combined_minimum_size().y)
	b.ready.connect(func(): b.custom_minimum_size.y = m.get_combined_minimum_size().y)
	b.pressed.connect(func():
		Sfx.play("tap")
		cb.call())
	return b

static func _ignore_mouse(c: Control) -> void:
	if c is Button or c is LineEdit or c is Slider:
		return
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for ch in c.get_children():
		if ch is Control:
			_ignore_mouse(ch)

static func chip(text: String, bg: Color, fg: Color = Color.WHITE, size: int = TINY, kind: String = "bold") -> PanelContainer:
	var p := PanelContainer.new()
	var b := box(bg, 8)
	b.content_margin_left = 10
	b.content_margin_right = 10
	b.content_margin_top = 3
	b.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", b)
	var l := lbl(text, size, fg, kind, false)
	p.add_child(l)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func stars_text(n: float) -> String:
	var full := int(round(n))
	return "★".repeat(clampi(full, 0, 5)) + "☆".repeat(5 - clampi(full, 0, 5))

static func stars(n: float, size: int = SMALL, color: Color = MUSTARD) -> Label:
	return lbl(stars_text(n), size, color, "regular", false)

static func money(v: float) -> String:
	var neg := v < 0
	var a := absf(v)
	var whole := int(floor(a))
	var cents := int(round((a - whole) * 100.0))
	if cents == 100:
		whole += 1
		cents = 0
	var ws := str(whole)
	var out := ""
	while ws.length() > 3:
		out = "," + ws.substr(ws.length() - 3) + out
		ws = ws.substr(0, ws.length() - 3)
	out = ws + out
	return ("-$" if neg else "$") + out + ".%02d" % cents

static func scroll(content: Control) -> DragScroll:
	var sc := DragScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sc

static func kind_badge(kind: String) -> PanelContainer:
	match kind:
		"priority": return chip("PRIORITY", CORAL)
		"special": return chip("SPECIAL", Color("#7A5CC2"))
		"continuity": return chip("CONTINUITY", NIGHT, Color("#FF6B5E"))
		"unverified": return chip("UNVERIFIED", Color("#8A8F98"))
		"standing": return chip("STANDING ORDER", Color("#8C6D3A"))
	return chip("ROUTINE", Color(TEAL, 0.15), TEAL_DARK)

static func with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)

## Light / Dark / Auto picker. `after` runs once the palette has changed, to rebuild the screen.
static func theme_picker(after: Callable) -> Control:
	var h := hbox(10)
	h.add_child(lbl("Display", SMALL, INK, "bold"))
	var cur := String(G.settings.get("theme", "system"))
	for opt in [["Light", "light"], ["Dark", "dark"], ["Auto", "system"]]:
		var on: bool = cur == opt[1]
		var b := btn(opt[0], func():
			G.settings.theme = opt[1]
			G.save_settings()
			G.apply_theme()
			after.call(), "primary" if on else "secondary", SMALL)
		b.custom_minimum_size = Vector2(110, 64)
		h.add_child(b)
	return h
