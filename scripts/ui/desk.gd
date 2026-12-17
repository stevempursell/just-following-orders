extends Control
## ProvisionOS: the company tablet. Hosts the apps, the clock, the dock,
## notifications and the modal layer.

const APPS := [
	["inbox", "Inbox", "inbox", preload("res://scripts/ui/app_inbox.gd")],
	["cases", "Cases", "cases", preload("res://scripts/ui/app_cases.gd")],
	["browser", "Browser", "browser", preload("res://scripts/ui/app_browser.gd")],
	["cart", "Cart", "cart", preload("res://scripts/ui/app_cart.gd")],
	["orders", "Orders", "orders", preload("res://scripts/ui/app_orders.gd")],
	["office", "Office", "office", preload("res://scripts/ui/app_office.gd")],
]

var apps := {}
var dock_buttons := {}
var current := ""
var active_case := ""
var clock_lbl: Label
var day_lbl: Label
var progress: ColorRect
var progress_bg: ColorRect
var content: Control
var overlay: Control
var toast_box: VBoxContainer
var tacky_layer: Tacky
var time_chip: PanelContainer
var _last_chip: Control
var modal_open := false
var pending_eval := false
var _interrupt_queue: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.build_theme()
	_build()
	G.changed.connect(_update_chrome)
	G.time_spent.connect(_on_time_spent)
	G.notify.connect(_on_notify)
	G.interrupt.connect(_on_interrupt)
	G.day_over.connect(_on_day_over)
	_update_chrome()
	Sfx.play_music("music_office" if int(G.state.day) < 2 else "music_tense")
	if G.state.phase == "eval":
		show_eval(G.state.evals[-1], true)
	elif G.state.phase == "ending":
		show_ending()
	else:
		go("inbox" if G.unread_count() > 0 else "cases")
		if G.state.minute == Cal.DAY_START and not G.state.get("day_card_%d" % G.state.day, false):
			G.state["day_card_%d" % G.state.day] = true
			show_day_card()

func _build() -> void:
	for c in get_children():
		c.queue_free()
	apps.clear()
	dock_buttons.clear()
	var bg := ColorRect.new()
	bg.color = UI.PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.add_child(_build_topbar())
	content = Control.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.clip_contents = true
	root.add_child(content)
	for a in APPS:
		var app: AppView = a[3].new()
		app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		app.visible = false
		content.add_child(app)
		app.setup(self, a[1])
		apps[a[0]] = app
	root.add_child(_build_dock())
	# notification layer
	toast_box = UI.vbox(10)
	toast_box.alignment = BoxContainer.ALIGNMENT_END
	toast_box.anchor_left = 0.0
	toast_box.anchor_right = 1.0
	toast_box.anchor_top = 1.0
	toast_box.anchor_bottom = 1.0
	toast_box.offset_left = 16
	toast_box.offset_right = -16
	toast_box.offset_bottom = -132
	toast_box.offset_top = -132
	toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_box)
	tacky_layer = Tacky.new()
	add_child(tacky_layer)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

func _safe_top() -> int:
	if OS.has_feature("mobile"):
		var sa := DisplayServer.get_display_safe_area()
		var ws := DisplayServer.window_get_size()
		if ws.y > 0:
			return int(sa.position.y * get_viewport_rect().size.y / ws.y)
	return 0

func _build_topbar() -> Control:
	var p := PanelContainer.new()
	var sb := UI.box(UI.NIGHT)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 14 + _safe_top()
	sb.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", sb)
	var v := UI.vbox(10)
	var h := UI.hbox(12)
	var brand := UI.vbox(0)
	brand.add_child(UI.lbl("PROVISION", UI.SMALL, Color("#F3EEE3"), "display", false))
	day_lbl = UI.lbl("", UI.TINY, Color(1, 1, 1, 0.6), "bold", false)
	brand.add_child(day_lbl)
	h.add_child(brand)
	h.add_child(UI.spacer())
	clock_lbl = UI.lbl("9:00 AM", UI.H1, Color("#F3EEE3"), "mono_bold", false)
	h.add_child(clock_lbl)
	v.add_child(h)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 8)
	progress_bg = ColorRect.new()
	progress_bg.color = Color(1, 1, 1, 0.12)
	progress_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.add_child(progress_bg)
	progress = ColorRect.new()
	progress.color = UI.MUSTARD
	progress.anchor_bottom = 1.0
	bar.add_child(progress)
	v.add_child(bar)
	p.add_child(v)
	# The time chip floats under the bar.
	time_chip = UI.chip("", UI.MUSTARD, UI.NIGHT, UI.TINY)
	time_chip.modulate.a = 0.0
	return p

func _build_dock() -> Control:
	var p := PanelContainer.new()
	var sb := UI.box(UI.PANEL)
	sb.border_color = UI.LINE
	sb.border_width_top = 2
	sb.content_margin_top = 8
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	for a in APPS:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 96)
		var vv := UI.vbox(2)
		vv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vv.alignment = BoxContainer.ALIGNMENT_CENTER
		vv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Icon.make(a[2], UI.INK2, 40)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vv.add_child(ic)
		var l := UI.lbl(a[1], UI.TINY, UI.INK2, "bold", false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vv.add_child(l)
		b.add_child(vv)
		var badge := UI.chip("", UI.CORAL, Color.WHITE, UI.TINY)
		badge.position = Vector2(64, 2)
		badge.visible = false
		b.add_child(badge)
		var id: String = a[0]
		b.pressed.connect(func():
			Sfx.play("tap")
			if current == id:
				apps[id].reset()
			go(id))
		h.add_child(b)
		dock_buttons[id] = {"button": b, "icon": ic, "label": l, "badge": badge}
	p.add_child(h)
	return p

func rebuild() -> void:
	theme = UI.build_theme()
	UI._fonts.clear()
	var cur := current
	_build()
	_update_chrome()
	go(cur if cur != "" else "office")

# ------------------------------------------------------------- navigation

func go(id: String) -> void:
	if id != current and tacky_layer:
		tacky_layer.on_navigate()
	current = id
	for k in apps:
		apps[k].visible = k == id
	apps[id].on_shown()
	for k in dock_buttons:
		var on: bool = k == id
		dock_buttons[k].icon.set_color(UI.TEAL if on else UI.INK2)
		dock_buttons[k].label.add_theme_color_override("font_color", UI.TEAL if on else UI.INK2)

func open_case(cid: String) -> void:
	go("cases")
	apps.cases.open_case(cid)

func shop_for(cid: String) -> void:
	active_case = cid
	go("browser")
	if apps.browser.stack.size() > 1 and apps.browser.stack[1].get("title", "") == "The Oakhaven Ledger":
		apps.browser.reset()
	else:
		apps.browser.refresh()

func open_order(oid: String) -> void:
	go("orders")
	apps.orders.open_order(oid)

func to_title() -> void:
	get_tree().change_scene_to_file("res://scenes/title.tscn")

# ------------------------------------------------------------- chrome

func _update_chrome() -> void:
	if G.state.is_empty() or clock_lbl == null:
		return
	clock_lbl.text = Cal.fmt_clock(int(G.state.minute))
	day_lbl.text = Cal.fmt_day_long(G.state.day).to_upper() + "  ·  OWED " + UI.money(G.debt()) + "  ·  PAY " + UI.money(G.cash())
	var frac := float(int(G.state.minute) - Cal.DAY_START) / float(Cal.DAY_END - Cal.DAY_START)
	progress.anchor_right = clampf(frac, 0.0, 1.0)
	progress.color = UI.CORAL if frac > 0.85 else UI.MUSTARD
	_badge("inbox", G.unread_count())
	_badge("cases", G.new_case_count())
	_badge("cart", G.cart_count())
	_badge("browser", G.unread_news())

func _badge(id: String, n: int) -> void:
	if not dock_buttons.has(id):
		return
	var b: PanelContainer = dock_buttons[id].badge
	b.visible = n > 0
	(b.get_child(0) as Label).text = str(n)

func _on_time_spent(mins: int, reason: String) -> void:
	_update_chrome()
	if mins <= 0:
		return
	if is_instance_valid(_last_chip):
		_last_chip.queue_free()
	var chip := UI.chip("+%d min · %s" % [mins, reason], UI.MUSTARD, UI.NIGHT, UI.TINY)
	_last_chip = chip
	add_child(chip)
	chip.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(chip):
		return
	var cp := clock_lbl.get_global_rect()
	# Sits just under the top bar, right-aligned with the clock, so it never covers the date.
	chip.position = Vector2(cp.end.x - chip.size.x, cp.end.y + 8)
	var tw := create_tween()
	tw.tween_property(chip, "position:y", chip.position.y + 10, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(chip, "modulate:a", 1.0, 0.15)
	tw.tween_interval(1.1)
	tw.tween_property(chip, "modulate:a", 0.0, 0.4)
	tw.tween_callback(chip.queue_free)
	Sfx.play("tap", 0.8)

## Tacky explains a mechanic the first time the player meets it, then never again.
func tacky(id: String) -> void:
	if G.state.is_empty() or not G.settings.get("tacky", true) or tacky_layer == null:
		return
	var key := "tacky." + id
	if G.state.flags.get(key, false):
		return
	var tip := String(Data.tacky.get("tips", {}).get(id, ""))
	if tip == "":
		return
	G.state.flags[key] = true
	tip = tip.format({
		"slots": int(G.locker_cfg().get("slots", 3)),
		"interest": str(snappedf(G.pay_cfg("interest_nightly", 0.01) * 100.0, 0.1)).trim_suffix(".0"),
		"min": UI.money(G.pay_cfg("min_payment", 150)).trim_suffix(".00"),
	})
	if not G.state.flags.get("tacky.met", false):
		G.state.flags["tacky.met"] = true
		tip = String(Data.tacky.get("intro", "")) + "\n\n" + tip
	tacky_layer.say(tip)

func toast(kind: String, title: String, text: String) -> void:
	var colors := {"mail": UI.SLAB, "case": UI.CORAL, "news": Color("#333333"), "error": UI.CORAL, "order": UI.TEAL, "cart": UI.TEAL, "pay": UI.GREEN, "deal": Color("#5B2B8C")}
	var h := UI.hbox(14)
	var icon_kind: String = {"mail": "inbox", "case": "cases", "news": "news", "error": "clock", "order": "orders", "cart": "cart", "pay": "office", "deal": "browser"}.get(kind, "inbox")
	h.add_child(Icon.make(icon_kind, Color.WHITE, 40))
	var v := UI.vbox(0)
	v.add_child(UI.lbl(title, UI.SMALL, Color.WHITE, "bold"))
	if text != "":
		var t := text if text.length() < 80 else text.substr(0, 78) + "…"
		v.add_child(UI.lbl(t, UI.TINY, Color(1, 1, 1, 0.85)))
	h.add_child(v)
	var target: String = {"mail": "inbox", "case": "cases", "news": "browser", "order": "orders", "cart": "cart", "pay": "office", "deal": "deal"}.get(kind, "")
	var card := UI.tappable(h, func():
		if target == "news":
			go("browser")
			apps.browser.open_ledger()
		elif target == "deal":
			go("browser")
			apps.browser.open_whaat()
		elif target != "":
			go(target), colors.get(kind, UI.INK), Color.TRANSPARENT, 16, 18)
	card.modulate.a = 0.0
	toast_box.add_child(card)
	while toast_box.get_child_count() > 3:
		var old := toast_box.get_child(0)
		toast_box.remove_child(old)
		old.queue_free()
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.2)
	tw.tween_interval(3.2)
	tw.tween_property(card, "modulate:a", 0.0, 0.4)
	tw.tween_callback(card.queue_free)

func _on_notify(kind: String, title: String, text: String) -> void:
	Sfx.play({"mail": "mail", "case": "case", "news": "news"}.get(kind, "chime"))
	toast(kind, title, text)
	_update_chrome()

# ------------------------------------------------------------- modals

func _modal(build: Callable, dim: float = 0.55) -> Control:
	modal_open = true
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.07, 0.12, dim)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var card: Control = build.call(layer)
	card.custom_minimum_size.x = min(size.x - 60, 640)
	center.add_child(card)
	overlay.add_child(layer)
	layer.modulate.a = 0.0
	layer.create_tween().tween_property(layer, "modulate:a", 1.0, 0.18)
	return layer

func close_modal(layer: Control) -> void:
	modal_open = false
	if is_instance_valid(layer):
		layer.queue_free()

func confirm(title: String, text: String, ok_label: String, on_ok: Callable) -> void:
	_modal(func(layer):
		var p := UI.panel(UI.PANEL, 22, 30)
		var v := UI.vbox(18)
		v.add_child(UI.lbl(title, UI.H2, UI.INK, "black"))
		v.add_child(UI.lbl(text, UI.BODY, UI.INK2))
		var h := UI.hbox(12)
		var c := UI.btn("Cancel", func(): close_modal(layer), "secondary")
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var o := UI.btn(ok_label, func():
			close_modal(layer)
			on_ok.call(), "danger" if ok_label in ["Decline", "Clock out"] else "primary")
		o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(c)
		h.add_child(o)
		v.add_child(h)
		p.add_child(v)
		return p)

func _on_interrupt(it: Dictionary) -> void:
	_interrupt_queue.append(it)
	if _interrupt_queue.size() == 1:
		_show_interrupt.call_deferred()

func _show_interrupt() -> void:
	if _interrupt_queue.is_empty():
		return
	var it: Dictionary = _interrupt_queue[0]
	Sfx.play("alert")
	_update_chrome()
	_modal(func(layer):
		var p := UI.panel(UI.PANEL, 22, 0)
		var v := UI.vbox(0)
		var head := UI.panel(UI.MUSTARD, 0, 22)
		var hv := UI.vbox(2)
		hv.add_child(UI.lbl("COMPANY EVENT  ·  −%d MIN" % int(it.cost), UI.TINY, UI.NIGHT, "black"))
		hv.add_child(UI.lbl(it.title, UI.H2, UI.NIGHT, "black"))
		head.add_child(hv)
		v.add_child(head)
		var body := UI.vbox(20)
		body.add_child(UI.lbl(it.body, UI.BODY, UI.INK))
		body.add_child(UI.btn(it.get("button", "OK"), func():
			close_modal(layer)
			_interrupt_queue.pop_front()
			if not _interrupt_queue.is_empty():
				_show_interrupt()
			elif pending_eval:
				_show_pending_eval(), "dark"))
		v.add_child(UI.margin(body, 26))
		p.add_child(v)
		return p, 0.65)

# ------------------------------------------------------------- day flow

func _on_day_over() -> void:
	tacky_layer.clear()
	pending_eval = true
	if _interrupt_queue.is_empty():
		_show_pending_eval.call_deferred()

func _show_pending_eval() -> void:
	pending_eval = false
	# Give the last action's feedback a beat before the lights go out.
	await get_tree().create_timer(0.6).timeout
	Sfx.play("day_end")
	show_eval(G.state.evals[-1], true)

func show_eval(ev: Dictionary, final: bool) -> void:
	var view := preload("res://scripts/ui/eval_view.gd").new()
	view.setup(self, ev, final)
	overlay.add_child(view)

func after_eval() -> void:
	G.next_day()
	if G.state.phase == "ending":
		show_ending()
		return
	Sfx.play_music("music_office" if int(G.state.day) < 2 else "music_tense")
	for k in apps:
		apps[k].reset()
	active_case = ""
	go("inbox")
	_update_chrome()
	G.state["day_card_%d" % G.state.day] = true
	show_day_card()

func show_day_card() -> void:
	var v := preload("res://scripts/ui/story_view.gd").new()
	v.setup_day_card(self)
	overlay.add_child(v)

func show_ending() -> void:
	Sfx.play_music("music_eval")
	var v := preload("res://scripts/ui/story_view.gd").new()
	v.setup_ending(self)
	overlay.add_child(v)
