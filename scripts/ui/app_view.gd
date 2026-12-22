class_name AppView
extends VBoxContainer
## Base for ProvisionOS apps: a header bar plus a stack of pages.
## A page is {title, build: Callable -> Control, theme: {bg, fg, font}, noscroll}.

var desk: Node
var app_name := ""
var stack: Array = []
var header: PanelContainer
var header_title: Label
var back_btn: Button
var header_right: HBoxContainer
var body: Control
var _dirty := false
var _scroll_pos := {}

func _init() -> void:
	add_theme_constant_override("separation", 0)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

func setup(d: Node, name_: String) -> void:
	desk = d
	app_name = name_
	header = PanelContainer.new()
	var hb := UI.hbox(10)
	header.add_child(hb)
	back_btn = Button.new()
	back_btn.flat = true
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.custom_minimum_size = Vector2(64, 72)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bi := Icon.make("back", UI.INK, 34)
	cc.add_child(bi)
	back_btn.add_child(cc)
	back_btn.pressed.connect(func():
		Sfx.play("tap")
		back())
	hb.add_child(back_btn)
	header_title = UI.lbl("", UI.H2, UI.INK, "black", false)
	header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header_title.clip_text = true
	header_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(header_title)
	header_right = UI.hbox(8)
	hb.add_child(header_right)
	add_child(header)
	body = Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.clip_contents = true
	add_child(body)
	G.changed.connect(_on_changed)
	reset()

## Override: return the root page dictionary.
func root_page() -> Dictionary:
	return {"title": app_name, "build": func(): return Control.new()}

func reset() -> void:
	stack = [root_page()]
	_scroll_pos.clear()
	render()

func push(page: Dictionary) -> void:
	_remember_scroll()
	stack.append(page)
	render(true)

func replace_top(page: Dictionary) -> void:
	stack[-1] = page
	render(true)

func back() -> void:
	if stack.size() > 1:
		stack.pop_back()
		render()

## Back one page. False when already on the root page.
func go_back() -> bool:
	if stack.size() < 2:
		return false
	back()
	return true

func _on_changed() -> void:
	if not is_visible_in_tree():
		_dirty = true
		return
	if not _dirty:
		_dirty = true
		refresh.call_deferred()

func refresh() -> void:
	_dirty = false
	_remember_scroll()
	render()

func on_shown() -> void:
	if _dirty:
		refresh()

func _remember_scroll() -> void:
	# Pages built with noscroll keep their scroller deeper (e.g. under a case strip).
	var sc := _find_scroll(body)
	if sc:
		_scroll_pos[stack.size()] = sc.scroll_vertical

static func _find_scroll(root: Node) -> DragScroll:
	if root is DragScroll:
		return root
	for c in root.get_children():
		if c.is_queued_for_deletion():
			continue
		var f := _find_scroll(c)
		if f:
			return f
	return null

func render(top: bool = false) -> void:
	_dirty = false
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	var page: Dictionary = stack[-1]
	var th: Dictionary = page.get("theme", {})
	var bg: Color = th.get("bg", UI.PAPER)
	var fg: Color = th.get("fg", UI.INK)
	var hb := UI.box(bg, 0)
	hb.content_margin_left = 8
	hb.content_margin_right = 20
	hb.content_margin_top = 8
	hb.content_margin_bottom = 8
	if not th.has("bg"):
		hb.border_color = UI.LINE
		hb.border_width_bottom = 2
	header.add_theme_stylebox_override("panel", hb)
	header_title.text = page.get("title", "")
	header_title.add_theme_color_override("font_color", fg)
	header_title.add_theme_font_override("font", UI.font(th.get("font", "black")))
	header_title.add_theme_font_size_override("font_size", UI.s(th.get("size", UI.H2)))
	back_btn.visible = stack.size() > 1
	(back_btn.get_child(0).get_child(0) as Icon).set_color(fg)
	if stack.size() == 1:
		header_title.custom_minimum_size.x = 0
		var m := 20 - 8
		hb.content_margin_left = 20
	for c in header_right.get_children():
		c.queue_free()
	if page.has("right"):
		var r: Control = page.right.call()
		if r:
			header_right.add_child(r)
	var content: Control = page.build.call()
	var holder: Control
	if page.get("noscroll", false):
		holder = content
	else:
		var m := UI.margin(content, 22, 22, 22, 40)
		holder = UI.scroll(m)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.add_child(holder)
	if not top:
		var pos: int = _scroll_pos.get(stack.size(), 0)
		var sc := _find_scroll(holder)
		if sc and pos > 0:
			sc.restore(pos)

func section(text: String) -> Label:
	var l := UI.lbl(text.to_upper(), UI.TINY, UI.INK2, "bold")
	return l

func empty_state(title: String, text: String) -> Control:
	var v := UI.vbox(10)
	v.add_child(UI.gap(60))
	var t := UI.lbl(title, UI.H2, UI.INK2, "bold")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var b := UI.lbl(text, UI.BODY, UI.INK2)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	return v
