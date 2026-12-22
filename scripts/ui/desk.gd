extends Control
## PAL Messenger: the company phone app. Every case is a chat with the
## client; vendor sites open in the Browser tab. Hosts the tabs, the
## clock, banners, incoming-call interrupts and the modal layer.

const APPS := [
	["chats", "Chats", "chat", preload("res://scripts/ui/app_chats.gd")],
	["browser", "Browser", "browser", preload("res://scripts/ui/app_browser.gd")],
	["cart", "Cart", "cart", preload("res://scripts/ui/app_cart.gd")],
	["orders", "Orders", "orders", preload("res://scripts/ui/app_orders.gd")],
	["office", "Me", "me", preload("res://scripts/ui/app_office.gd")],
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
var tabbar: Control
var return_to := "chats" # where the browser's Done button goes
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
	Sfx.play_music("music_office" if int(G.state.day) % 7 < 2 else "music_tense")
	if G.state.phase == "eval":
		show_eval(G.state.evals[-1], true)
	elif G.state.phase == "ending":
		show_ending()
	else:
		go("chats")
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
	tabbar = _build_dock()
	root.add_child(tabbar)
	# Banners drop in from the top, like a phone's notifications.
	toast_box = UI.vbox(10)
	toast_box.anchor_left = 0.0
	toast_box.anchor_right = 1.0
	toast_box.offset_left = 16
	toast_box.offset_right = -16
	toast_box.offset_top = 16 + _safe_top()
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
	var sb := UI.box(UI.PAL)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 14 + _safe_top()
	sb.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", sb)
	var v := UI.vbox(10)
	var h := UI.hbox(12)
	var brand := UI.vbox(0)
	brand.add_child(UI.lbl("PAL", UI.SMALL, Color.WHITE, "display", false))
	day_lbl = UI.lbl("", UI.TINY, Color(1, 1, 1, 0.75), "bold", false)
	brand.add_child(day_lbl)
	h.add_child(brand)
	h.add_child(UI.spacer())
	clock_lbl = UI.lbl("9:00 AM", UI.H1, Color.WHITE, "mono_bold", false)
	h.add_child(clock_lbl)
	v.add_child(h)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, 8)
	progress_bg = ColorRect.new()
	progress_bg.color = Color(1, 1, 1, 0.2)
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
	var sb := UI.box(UI.CARD)
	sb.border_color = UI.LINE
	sb.border_width_top = 2
	sb.content_margin_top = 6
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	for a in APPS:
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 92)
		var vv := UI.vbox(2)
		vv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vv.alignment = BoxContainer.ALIGNMENT_CENTER
		vv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Icon.make(a[2], UI.INK2, 38)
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
	if id == "browser" and current != "browser" and current != "":
		return_to = current
	var was_browser := current == "browser"
	current = id
	for k in apps:
		apps[k].visible = k == id
	apps[id].on_shown()
	# Tacky stands on the tabs, or on the browser's controls when they're there.
	tacky_layer.offset_bottom = -apps.browser.controls.get_combined_minimum_size().y if id == "browser" else 0.0
	if id == "browser" and not was_browser and not G.settings.get("reduce_motion", false) and is_inside_tree():
		var b: Control = apps.browser
		b.modulate.a = 0.0
		var tw := b.create_tween()
		tw.tween_property(b, "modulate:a", 1.0, 0.16)
	var on_col := UI.PAL if not UI.dark else UI.TEAL_DARK
	for k in dock_buttons:
		var on: bool = k == id
		dock_buttons[k].icon.set_color(on_col if on else UI.INK2)
		dock_buttons[k].label.add_theme_color_override("font_color", on_col if on else UI.INK2)

## The browser's Done button: back to the chat (or tab) you came from.
func close_browser() -> void:
	go(return_to if return_to != "browser" and apps.has(return_to) else "chats")

func open_case(cid: String) -> void:
	go("chats")
	apps.chats.open_case(cid)

func open_thread(who: String) -> void:
	go("chats")
	apps.chats.open_thread(who)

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

## Android's Back button. An open dialog closes the way its Cancel would, then
## pages pop, then you land on Chats, and Back from there saves and leaves for
## the title. Calls, reviews and day cards have one button and no way round it.
func handle_back() -> void:
	if overlay.get_children().any(func(c): return not c.is_queued_for_deletion()):
		UI.back_layer(overlay)
		return
	if G.state.phase != "work": # the day just ended and its review is on the way
		return
	var app: AppView = apps[current]
	if app.go_back():
		Sfx.play("tap")
	elif current == "browser":
		close_browser()
	elif current != "chats":
		go("chats")
	else:
		G.save()
		to_title()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back()

func to_title() -> void:
	get_tree().change_scene_to_file("res://scenes/title.tscn")

# ------------------------------------------------------------- chrome

func _update_chrome() -> void:
	if G.state.is_empty() or clock_lbl == null:
		return
	clock_lbl.text = Cal.fmt_clock(int(G.state.minute))
	day_lbl.text = Cal.fmt_day(G.state.day).to_upper() + "  ·  OWED " + UI.money(G.debt()) + "  ·  PAY " + UI.money(G.cash())
	var frac := float(int(G.state.minute) - Cal.DAY_START) / float(Cal.DAY_END - Cal.DAY_START)
	progress.anchor_right = clampf(frac, 0.0, 1.0)
	progress.color = UI.CORAL if frac > 0.85 else UI.MUSTARD
	_badge("chats", G.unread_count() + G.new_case_count())
	_badge("cart", G.cart_count())
	_badge("browser", G.unread_news())
	if apps.has("browser"):
		apps.browser.update_chrome()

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
	var colors := {"mail": Color("#15201B"), "case": UI.CORAL, "news": Color("#333333"), "error": UI.CORAL, "order": UI.PAL, "cart": UI.PAL, "pay": UI.GREEN, "deal": Color("#5B2B8C")}
	var h := UI.hbox(14)
	var icon_kind: String = {"mail": "chat", "case": "chat", "news": "news", "error": "clock", "order": "orders", "cart": "cart", "pay": "me", "deal": "browser"}.get(kind, "chat")
	h.add_child(Icon.make(icon_kind, Color.WHITE, 40))
	var v := UI.vbox(0)
	v.add_child(UI.lbl(title, UI.SMALL, Color.WHITE, "bold"))
	if text != "":
		var t := text if text.length() < 80 else text.substr(0, 78) + "…"
		v.add_child(UI.lbl(t, UI.TINY, Color(1, 1, 1, 0.85)))
	h.add_child(v)
	var target: String = {"mail": "chats", "case": "chats", "news": "browser", "order": "orders", "cart": "cart", "pay": "office", "deal": "deal"}.get(kind, "")
	var card := UI.tappable(h, func():
		if target == "news":
			go("browser")
			apps.browser.open_ledger()
		elif target == "deal":
			go("browser")
			apps.browser.open_whaat()
		elif target == "chats":
			if current == "chats":
				apps.chats.reset()
			go("chats")
		elif target != "":
			go(target), colors.get(kind, UI.INK), Color.TRANSPARENT, 22, 18)
	card.modulate.a = 0.0
	toast_box.add_child(card)
	toast_box.move_child(card, 0)
	while toast_box.get_child_count() > 2:
		var old := toast_box.get_child(toast_box.get_child_count() - 1)
		toast_box.remove_child(old)
		old.queue_free()
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.8)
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
	UI.on_back(layer, func(): close_modal(layer))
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

## Company events ring through like an incoming call that you can't decline.
func _show_interrupt() -> void:
	if _interrupt_queue.is_empty():
		return
	var it: Dictionary = _interrupt_queue[0]
	Sfx.play("alert")
	_update_chrome()
	modal_open = true
	var layer := PanelContainer.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := UI.box(Color("#15201B"))
	sb.content_margin_left = 56
	sb.content_margin_right = 56
	sb.content_margin_top = 120 + _safe_top()
	sb.content_margin_bottom = 90
	layer.add_theme_stylebox_override("panel", sb)
	var v := UI.vbox(22)
	var who := UI.lbl("Incoming call · Provision Services", UI.SMALL, Color(1, 1, 1, 0.7), "medium")
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(who)
	var av := W.avatar("delia", 150)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(av)
	var t := UI.lbl(it.title, UI.H1, Color.WHITE, "black")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var chip := UI.chip("COMPANY EVENT  ·  −%d MIN" % int(it.cost), UI.MUSTARD, Color("#15201B"), UI.TINY, "black")
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(chip)
	v.add_child(UI.gap(10))
	var body := UI.lbl(it.body, UI.BODY, Color(1, 1, 1, 0.9))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(body)
	v.add_child(UI.spacer(0, true))
	var ok := UI.btn(it.get("button", "OK"), func():
		close_modal(layer)
		_interrupt_queue.pop_front()
		if not _interrupt_queue.is_empty():
			_show_interrupt()
		elif pending_eval:
			_show_pending_eval(), "custom", UI.BODY, [Color("#2FA36B"), Color.WHITE])
	ok.custom_minimum_size = Vector2(0, 104)
	var st: StyleBoxFlat = ok.get_theme_stylebox("normal").duplicate()
	st.set_corner_radius_all(52)
	ok.add_theme_stylebox_override("normal", st)
	v.add_child(ok)
	layer.add_child(v)
	overlay.add_child(layer)
	layer.modulate.a = 0.0
	layer.create_tween().tween_property(layer, "modulate:a", 1.0, 0.18)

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
	if not final:
		UI.on_back(view, view.queue_free)
	overlay.add_child(view)

func after_eval() -> void:
	G.next_day()
	if G.state.phase == "ending":
		show_ending()
		return
	Sfx.play_music("music_office" if int(G.state.day) % 7 < 2 else "music_tense")
	for k in apps:
		apps[k].reset()
	active_case = ""
	go("chats")
	_update_chrome()
	G.state["day_card_%d" % G.state.day] = true
	show_day_card()
	if Cal.weekday(int(G.state.day)) == 0:
		show_week_recap(Cal.week_of(int(G.state.day)) - 1)

## Monday morning: last week's recap sits on top of the day card.
func show_week_recap(week: int) -> void:
	var v := preload("res://scripts/ui/story_view.gd").new()
	v.setup_week_recap(self, week)
	overlay.add_child(v)

func show_day_card() -> void:
	var v := preload("res://scripts/ui/story_view.gd").new()
	v.setup_day_card(self)
	overlay.add_child(v)

func show_ending() -> void:
	Sfx.play_music("music_eval")
	var v := preload("res://scripts/ui/story_view.gd").new()
	v.setup_ending(self)
	UI.on_back(v, to_title)
	overlay.add_child(v)
