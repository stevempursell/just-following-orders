extends AppView
## Chats: every case is a conversation with the client. Their request is the
## first message, your orders are your replies, and their rating arrives as
## their answer. Mail from Delia, Payroll, Facilities and WHAAT? are chats too.

const CLOSED_TEXT := {"declined": "You declined this case.", "expired": "The deadline passed. Case expired.", "reported": "You forwarded this to Delia.", "closed": "Case closed."}

var _jump_end := false

func root_page() -> Dictionary:
	return {"title": "Chats", "build": _build_list, "right": _needs_chip}

# ----------------------------------------------------------- threads

## Which mails belong in which chat. Client replies and ratings go into that
## client's case; everything else is grouped by sender.
func threads() -> Dictionary:
	var by_case := {}
	var by_from := {}
	var cases_of := {}
	for cid in G.state.cases:
		var c := G.case_def(cid)
		if not cases_of.has(c.customer):
			cases_of[c.customer] = []
		cases_of[c.customer].append(cid)
	for i in G.state.inbox.size():
		var e: Dictionary = G.state.inbox[i]
		var id := String(e.get("id", ""))
		var cid := ""
		for pre in ["fb_", "exp_"]:
			if id.begins_with(pre) and G.state.cases.has(id.substr(pre.length())):
				cid = id.substr(pre.length())
		if cid == "" and e.kind == "customer" and cases_of.has(e.from):
			# The client's latest case that had already arrived.
			var best := -1
			for k in cases_of[e.from]:
				var t := int(G.case_inst(k).t)
				if t <= int(e.t) and t > best:
					best = t
					cid = k
		if cid != "":
			if not by_case.has(cid):
				by_case[cid] = []
			by_case[cid].append(i)
		else:
			if not by_from.has(e.from):
				by_from[e.from] = []
			by_from[e.from].append(i)
	return {"case": by_case, "from": by_from}

func _unread(idxs: Array) -> int:
	var n := 0
	for i in idxs:
		if not G.state.inbox[i].read:
			n += 1
	return n

func _needs_chip() -> Control:
	var n := G.open_cases().size()
	if n == 0:
		return null
	return UI.chip("%d NEED YOU" % n, UI.with_alpha(UI.PAL, 0.15), UI.tone(UI.PAL) if not UI.dark else UI.TEAL_DARK, UI.TINY, "black")

func _build_list() -> Control:
	var v := UI.vbox(10)
	if G.state.orders.is_empty() and G.state.day == 0 and not G.state.cases.is_empty():
		desk.tacky("cases")
	var th := threads()
	var groups := {"Needs you": [], "Waiting on delivery": [], "Done": []}
	for cid in G.all_cases_sorted():
		match G.case_phase(cid):
			"new", "open": groups["Needs you"].append(cid)
			"awaiting": groups["Waiting on delivery"].append(cid)
			_: groups["Done"].append(cid)
	if not groups["Waiting on delivery"].is_empty():
		desk.tacky("awaiting")
	if G.state.cases.is_empty() and th.from.is_empty():
		return empty_state("No chats yet", "Clients message you as the day goes on.")
	for g in groups:
		if groups[g].is_empty():
			continue
		v.add_child(section("Clients · " + g))
		for cid in groups[g]:
			v.add_child(_case_row(cid, th.case.get(cid, [])))
	if not th.from.is_empty():
		v.add_child(section("Provision"))
		var senders: Array = th.from.keys()
		senders.sort_custom(func(a, b): return int(G.state.inbox[th.from[a][-1]].t) > int(G.state.inbox[th.from[b][-1]].t))
		for who in senders:
			v.add_child(_sender_row(who, th.from[who]))
	return v

func _row(avatar: Control, name_: String, tag: Control, sub: String, when: String, badge: int, on_tap: Callable, dark := false) -> Control:
	var h := UI.hbox(16)
	h.add_child(avatar)
	var tv := UI.vbox(2)
	var top := UI.hbox(10)
	var nl := UI.lbl(name_, UI.BODY, Color("#F4F1EA") if dark else UI.INK, "bold", false)
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nl.clip_text = true
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nl)
	if tag:
		top.add_child(tag)
	if when != "":
		top.add_child(UI.lbl(when, UI.TINY, Color("#B9C0CF") if dark else UI.INK2, "medium", false))
	tv.add_child(top)
	var bottom := UI.hbox(10)
	var sl := UI.lbl(sub, UI.SMALL, Color("#B9C0CF") if dark else UI.INK2, "regular", false)
	sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sl.clip_text = true
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(sl)
	if badge > 0:
		bottom.add_child(UI.chip(str(badge), UI.CORAL, Color.WHITE, UI.TINY, "black"))
	tv.add_child(bottom)
	h.add_child(tv)
	return UI.tappable(h, on_tap, UI.NIGHT if dark else UI.CARD, Color.TRANSPARENT if dark else UI.LINE, 18, 18)

func _case_row(cid: String, mails: Array) -> Control:
	var c := G.case_def(cid)
	var ci := G.case_inst(cid)
	var who := Data.customer(c.customer)
	var tag: Control = null
	if c.kind != "routine":
		tag = UI.kind_badge(c.kind)
	var badge := _unread(mails) + (1 if ci.state == "new" else 0)
	return _row(W.avatar(c.customer, 76), who.name, tag, c.title + "  ·  " + _last_line(cid), _when(_last_t(cid, mails)), badge, func(): open_case(cid), c.kind == "continuity")

func _sender_row(who: String, mails: Array) -> Control:
	var last: Dictionary = G.state.inbox[mails[-1]]
	return _row(W.avatar(who, 76), String(last.from_name), null, String(last.subject), _when(int(last.t)), _unread(mails), func(): open_thread(who), last.kind == "continuity")

func _last_line(cid: String) -> String:
	var ci := G.case_inst(cid)
	match G.case_phase(cid):
		"awaiting":
			return W.order_when(G.case_delivery(cid).next)
		"delivered":
			var stars := int(G.state.flags.get(cid + ".rated", 0))
			return ("Rated " + "★".repeat(stars) + "☆".repeat(5 - stars)) if stars > 0 else "Delivered"
	match String(ci.state):
		"declined": return "Declined"
		"expired": return "Expired"
		"reported": return "Forwarded to Delia"
	if ci.state == "new":
		return "New request"
	return W.due_text(cid)

func _last_t(cid: String, mails: Array) -> int:
	var t := int(G.case_inst(cid).t)
	for o in G.case_orders(cid):
		t = maxi(t, int(o.placed_at))
		if o.status == "delivered":
			t = maxi(t, int(o.deliver_at))
	for i in mails:
		t = maxi(t, int(G.state.inbox[i].t))
	return mini(t, G.now())

func _when(t: int) -> String:
	if Cal.day_of(t) == int(G.state.day):
		return Cal.fmt_clock(Cal.minute_of(t))
	return Cal.fmt_day(Cal.day_of(t))

# ----------------------------------------------------------- case chat

func open_case(cid: String) -> void:
	if not G.state.cases.has(cid):
		return
	if stack.size() > 1:
		stack.resize(1)
	G.read_case(cid)
	for i in threads().case.get(cid, []):
		G.mark_read(i)
	desk.active_case = cid
	_jump_end = true
	push({"title": G.case_def(cid).title, "noscroll": true, "right": func(): return _info_btn(cid), "build": func(): return _build_case(cid)})

func open_thread(who: String) -> void:
	if stack.size() > 1:
		stack.resize(1)
	var mails: Array = threads().from.get(who, [])
	for i in mails:
		G.mark_read(i)
	_jump_end = true
	push({"title": Data.customer(who).get("name", who), "noscroll": true, "build": func(): return _build_sender(who)})

func _info_btn(cid: String) -> Control:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(72, 72)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(Icon.make("info", UI.INK, 40))
	b.add_child(cc)
	b.pressed.connect(func():
		Sfx.play("tap")
		_case_file(cid))
	return b

## The full case file, as a sheet over the chat.
func _case_file(cid: String) -> void:
	var c := G.case_def(cid)
	var cust := Data.customer(c.customer)
	desk._modal(func(layer):
		var p := UI.panel(UI.PANEL, 22, 30)
		var v := UI.vbox(12)
		v.add_child(UI.lbl("Case file #" + c.number, UI.H2, UI.INK, "black"))
		v.add_child(UI.lbl(cust.name + " · " + cust.get("role", ""), UI.SMALL, UI.INK2))
		v.add_child(W.kv("Budget", UI.money(float(c.budget)) + " incl. shipping", UI.INK, "bold"))
		if not c.get("unauthorized", false):
			v.add_child(W.kv("Your pay", "%s + unspent budget if rated 4★+" % UI.money(G.pay_cfg("commission", 10)), UI.GREEN, "bold"))
		v.add_child(W.kv("Deadline", Cal.fmt_abs(G.case_deadline(cid)), UI.INK, "bold"))
		if c.has("not_before"):
			v.add_child(W.kv("Not before", Cal.fmt_abs(Cal.abs_time(int(c.not_before.day), int(c.not_before.minute))), UI.CORAL, "bold"))
		v.add_child(W.kv("Ship to", c.ship_to))
		var spent := 0.0
		for o in G.case_orders(cid):
			spent += float(o.total)
		v.add_child(W.kv("Spent", UI.money(spent)))
		v.add_child(UI.btn("Close", func(): desk.close_modal(layer), "secondary"))
		p.add_child(v)
		return p)

func _build_case(cid: String) -> Control:
	var c := G.case_def(cid)
	var ci := G.case_inst(cid)
	var dark: bool = c.kind == "continuity"
	var msgs := UI.vbox(14)
	msgs.add_child(_pin(cid))
	# Everything that happened in this case, in order.
	var events: Array = []
	events.append({"t": int(ci.t), "k": "request"})
	for o in G.case_orders(cid):
		events.append({"t": int(o.placed_at), "k": "order", "o": o})
		if o.status == "delivered":
			events.append({"t": int(o.deliver_at), "k": "delivered", "o": o})
	for i in threads().case.get(cid, []):
		events.append({"t": int(G.state.inbox[i].t), "k": "mail", "i": i})
	var rank := {"request": 0, "order": 1, "delivered": 2, "mail": 3}
	events.sort_custom(func(a, b): return a.t < b.t if a.t != b.t else rank[a.k] < rank[b.k])
	for ev in events:
		match ev.k:
			"request":
				msgs.add_child(_sys("%s · %s" % [Cal.fmt_abs(int(ev.t)), c.subject]))
				var bv := UI.vbox(8)
				if c.kind != "routine":
					bv.add_child(UI.kind_badge(c.kind))
				var body := String(ci.get("msg", G.fill(c.message)))
				bv.add_child(UI.rich(UI.esc(body), UI.BODY, Color("#EDEAE2") if dark else UI.INK, "mono" if dark else "regular"))
				msgs.add_child(_bubble(bv, false, UI.NIGHT if dark else UI.CARD, c.customer))
			"order":
				msgs.add_child(_order_bubble(cid, ev.o))
			"delivered":
				msgs.add_child(_sys("Delivered %s · %s" % [Cal.fmt_abs(int(ev.t)), ev.o.id]))
			"mail":
				msgs.add_child(_mail_bubble(ev.i))
	if CLOSED_TEXT.has(String(ci.state)):
		msgs.add_child(_sys(CLOSED_TEXT[ci.state]))
	var page := UI.vbox(0)
	page.add_theme_constant_override("separation", 0)
	var sc := UI.scroll(UI.margin(msgs, 18, 18, 18, 30))
	page.add_child(sc)
	var chips := _chips(cid)
	if chips:
		page.add_child(chips)
	_scroll_to_end(sc)
	return page

## A chat opens at its latest message.
func _scroll_to_end(sc: DragScroll) -> void:
	if _jump_end and is_instance_valid(sc):
		_jump_end = false
		sc.restore(1000000)

## The pinned case card at the top of the chat: budget, deadline, notes.
func _pin(cid: String) -> Control:
	var c := G.case_def(cid)
	var ci := G.case_inst(cid)
	var p := UI.panel(UI.tint(Color("#FFFBE9")), 16, 20, UI.tint(Color("#EADFB5")), 2)
	var v := UI.vbox(8)
	var top := UI.hbox(10)
	var spent := 0.0
	for o in G.case_orders(cid):
		spent += float(o.total)
	var left := float(c.budget) - spent
	var head := "%s left of %s" % [UI.money(left), UI.money(float(c.budget))] if spent > 0 else "Budget " + UI.money(float(c.budget))
	top.add_child(UI.lbl(head, UI.SMALL, UI.CORAL if left < 0 else UI.INK, "black", false))
	top.add_child(UI.spacer())
	top.add_child(W.case_chip(cid))
	v.add_child(top)
	v.add_child(UI.lbl(W.due_text(cid) + "  ·  #" + c.number, UI.TINY, UI.INK2, "bold"))
	for n in c.get("notes", []):
		v.add_child(UI.lbl("•  " + n, UI.SMALL, UI.INK, "medium"))
	if c.get("unauthorized", false):
		v.add_child(UI.lbl("⚠  Sender is not a Provision client. Purchasing for non-clients violates Policy 2.", UI.SMALL, UI.CORAL, "bold"))
	if ci.state in ["new", "open", "ordered"]:
		for e in G.state.locker:
			if e.status == "transit":
				v.add_child(UI.lbl("Locker 4: %s arrives %s" % [String(Data.product(e.pid).name).get_slice(" (", 0), Cal.fmt_abs(int(e.arrive_at))], UI.TINY, UI.INK2, "medium"))
	p.add_child(v)
	return p

func _sys(text: String) -> Control:
	var cc := CenterContainer.new()
	var p := UI.panel(UI.with_alpha(UI.INK2, 0.14), 14, 0)
	var sb: StyleBoxFlat = p.get_theme_stylebox("panel")
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var l := UI.lbl(text, UI.TINY, UI.INK2, "medium", false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	cc.add_child(p)
	return cc

## A chat bubble. Theirs sit left with an avatar; yours sit right in PAL green.
func _bubble(content: Control, mine: bool, bg: Color, who: String = "", on_tap := Callable()) -> Control:
	var row := UI.hbox(10)
	var sb := UI.box(bg, 0)
	sb.corner_radius_top_left = 26
	sb.corner_radius_top_right = 26
	sb.corner_radius_bottom_left = 26 if mine else 6
	sb.corner_radius_bottom_right = 6 if mine else 26
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	var bubble: Control
	if on_tap.is_valid():
		bubble = UI.tappable(content, on_tap, bg, Color.TRANSPARENT, 26, 0)
		for st in ["normal", "hover", "pressed"]:
			var s2: StyleBoxFlat = sb.duplicate()
			if st == "pressed":
				s2.bg_color = bg.darkened(0.1)
			bubble.add_theme_stylebox_override(st, s2)
	else:
		bubble = PanelContainer.new()
		bubble.add_theme_stylebox_override("panel", sb)
		bubble.add_child(content)
	bubble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bubble.size_flags_stretch_ratio = 6.0
	var pad := Control.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.size_flags_stretch_ratio = 1.0
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mine:
		row.add_child(pad)
		row.add_child(bubble)
	else:
		if who != "":
			var av := W.avatar(who, 52)
			av.size_flags_vertical = Control.SIZE_SHRINK_END
			row.add_child(av)
		row.add_child(bubble)
		row.add_child(pad)
	return row

func _order_bubble(cid: String, o: Dictionary) -> Control:
	var c := G.case_def(cid)
	var fg := Color.WHITE
	var v := UI.vbox(6)
	var top := UI.hbox(8)
	var src: String = "Locker 4" if o.retailer == "locker" else String(Data.retailers.get(o.retailer, {}).get("name", o.retailer))
	top.add_child(UI.lbl(("Sent from " if o.retailer == "locker" else "Ordered from ") + src, UI.SMALL, fg, "bold", false))
	top.add_child(UI.spacer())
	top.add_child(UI.lbl(o.id, UI.TINY, Color(1, 1, 1, 0.7), "mono", false))
	v.add_child(top)
	for it in o.items:
		v.add_child(UI.lbl("%d × %s" % [it.qty, Data.product(it.pid).name], UI.SMALL, fg))
	var late := int(o.latest) > G.case_deadline(cid)
	var early := c.has("not_before") and int(o.earliest) < Cal.abs_time(int(c.not_before.day), int(c.not_before.minute))
	var tag := "after deadline" if late else ("too early" if early else "on time")
	v.add_child(UI.lbl("%s  ·  %s" % [UI.money(float(o.total)), W.order_when(o)], UI.TINY, Color(1, 1, 1, 0.85), "medium"))
	v.add_child(UI.lbl(("⚠ " if late or early else "✓ ") + tag, UI.TINY, Color("#FFB4AA") if late or early else Color("#BDF2D5"), "bold"))
	return _bubble(v, true, UI.PAL, "", func(): desk.open_order(o.id))

func _mail_bubble(i: int) -> Control:
	var e: Dictionary = G.state.inbox[i]
	var kind: String = e.kind
	var bg := UI.CARD
	var fg := UI.INK
	var font := "regular"
	match kind:
		"continuity":
			bg = UI.NIGHT; fg = Color("#EDEAE2"); font = "mono"
		"note":
			bg = UI.tint(Color("#F7F0DC")); font = "type"
	var v := UI.vbox(8)
	v.add_child(UI.lbl(e.subject, UI.SMALL, fg if kind != "continuity" else Color("#FF8A7E"), "bold"))
	v.add_child(UI.rich(UI.esc(e.body), UI.BODY, fg, font))
	var col := UI.vbox(6)
	col.add_child(_sys(Cal.fmt_abs(int(e.t))))
	col.add_child(_bubble(v, false, bg, String(e.from)))
	if kind == "offer":
		var o := Ads.offer(String(e.id).trim_prefix("offer_"))
		if not o.is_empty():
			if o.status == "open":
				col.add_child(OfferCard.buttons(o))
				desk.tacky("offers")
			else:
				col.add_child(_sys(Ads.status_line(o)))
				if o.status in ["watched", "paid"]:
					col.add_child(_bubble(UI.lbl(OfferCard.outcome(o), UI.BODY, fg), false, bg, String(e.from)))
	return col

## Quick replies along the bottom of a case chat.
func _chips(cid: String) -> Control:
	var c := G.case_def(cid)
	var ci := G.case_inst(cid)
	if not (ci.state in ["new", "open", "ordered"]):
		return null
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	if ci.state == "ordered":
		var pend := G.case_orders(cid).filter(func(o): return o.status != "delivered")
		if not pend.is_empty():
			flow.add_child(_chip("Track order", func(): desk.open_order(pend[0].id)))
		flow.add_child(_chip("Buy something else", func(): desk.shop_for(cid)))
	else:
		flow.add_child(_chip("Shop for this case", func(): desk.shop_for(cid), "fill"))
	var stock: Array = G.state.locker.filter(func(e): return e.status == "in")
	if stock.size() == 1:
		var e: Dictionary = stock[0]
		var nm := String(Data.product(e.pid).name).get_slice(" (", 0)
		if nm.length() > 26:
			nm = nm.substr(0, 25) + "…"
		flow.add_child(_chip("Send " + nm + " from Locker 4", func(): _confirm_locker(e.lid, cid), "locker"))
	elif stock.size() > 1:
		flow.add_child(_chip("Send from Locker 4 · %d" % stock.size(), func(): _pick_locker(cid), "locker"))
	if not stock.is_empty():
		desk.tacky("locker_case")
	if ci.state in ["new", "open"] and G.settings.get("tacky", true):
		var hm := Ads.hint_mode(cid)
		if hm != "":
			flow.add_child(_chip({"seen": "Tacky's hint", "free": "Ask Tacky", "ad": "Ask Tacky · watch ad"}[hm], func(): Ads.ask_hint(cid, desk.tacky_layer.say)))
	if ci.state in ["new", "open"]:
		var acts: Array = c.get("actions", [])
		if "report" in acts:
			flow.add_child(_chip("Forward to Delia", func(): _confirm_report(cid)))
		if "decline" in acts:
			flow.add_child(_chip("Decline", func(): _confirm_decline(cid), "red"))
	var p := PanelContainer.new()
	var sb := UI.box(UI.CARD)
	sb.border_color = UI.LINE
	sb.border_width_top = 2
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(flow)
	return p

func _chip(text: String, cb: Callable, kind := "line") -> Button:
	var col := UI.PAL if not UI.dark else UI.TEAL_DARK
	var colors := []
	match kind:
		"fill": colors = [UI.PAL, Color.WHITE]
		"red": colors = [UI.CARD, UI.CORAL, UI.CORAL]
		"locker": colors = [Color("#2B2F33"), Color("#F2B705")]
		_: colors = [UI.CARD, col, col]
	var b := UI.btn(text, func():
		Sfx.play("tap")
		cb.call(), "custom", UI.SMALL, colors)
	b.custom_minimum_size = Vector2(0, 72)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var s2: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		s2.set_corner_radius_all(36)
		s2.content_margin_left = 26
		s2.content_margin_right = 26
		b.add_theme_stylebox_override(st, s2)
	return b

# ----------------------------------------------------------- sender chat

func _build_sender(who: String) -> Control:
	var msgs := UI.vbox(14)
	var cust := Data.customer(who)
	var head := UI.vbox(4)
	var av := W.avatar(who, 96)
	av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	head.add_child(av)
	var role := UI.lbl(cust.get("role", ""), UI.SMALL, UI.INK2, "medium")
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(role)
	msgs.add_child(head)
	for i in threads().from.get(who, []):
		msgs.add_child(_mail_bubble(i))
	var sc := UI.scroll(UI.margin(msgs, 18, 18, 18, 30))
	_scroll_to_end(sc)
	return sc

# ----------------------------------------------------------- actions

func _confirm_locker(lid: String, cid: String) -> void:
	var e := G.locker_entry(lid)
	var c := G.case_def(cid)
	var mins := int(G.locker_cfg().get("handoff_minutes", 120))
	desk.confirm("Send from Locker 4?", "%s → %s by Provision van, about %s. $0 to the case.\n\n%d min." % [String(Data.product(e.pid).name).get_slice(" (", 0), Data.customer(c.customer).name, Cal.fmt_abs(G.now() + G.action_cost("locker_send") + mins), G.action_cost("locker_send")], "Send it", func():
		var r := G.send_from_locker(lid, cid)
		if r.ok:
			Sfx.play("stamp")
			desk.toast("order", "Sent from Locker 4", "Arrives " + Cal.fmt_abs(int(r.order.deliver_at)))
		else:
			desk.toast("error", "Couldn't send", r.error))

## Several things in Locker 4: pick which one goes to this client.
func _pick_locker(cid: String) -> void:
	desk._modal(func(layer):
		var p := UI.panel(UI.PANEL, 22, 26)
		var v := UI.vbox(14)
		v.add_child(UI.lbl("Send from Locker 4", UI.H2, UI.INK, "black"))
		for e in G.state.locker:
			if e.status != "in":
				continue
			var pr := Data.product(e.pid)
			var h := UI.hbox(14)
			h.add_child(ProductArt.new().setup(pr, Vector2(96, 96)))
			var l := UI.lbl(String(pr.name).get_slice(" (", 0), UI.SMALL, UI.INK, "bold")
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(l)
			var lid: String = e.lid
			v.add_child(UI.tappable(h, func():
				desk.close_modal(layer)
				_confirm_locker(lid, cid), UI.CARD, UI.LINE, 14, 12))
		v.add_child(UI.btn("Cancel", func(): desk.close_modal(layer), "secondary"))
		p.add_child(v)
		return p)

func _confirm_decline(cid: String) -> void:
	var c := G.case_def(cid)
	var warn := "The client will be told Provision cannot help."
	if c.get("company", false):
		warn = "This is a Continuity requisition. Declining is recorded as a policy violation."
	desk.confirm("Decline %s?" % c.title, warn + "\n\nTakes 3 minutes.", "Decline", func():
		G.decline_case(cid)
		Sfx.play("stamp"))

func _confirm_report(cid: String) -> void:
	desk.confirm("Forward to Delia?", "Gerald's message, including what he's asking for, will go to your manager.\n\nTakes 4 minutes.", "Forward", func():
		G.report_case(cid)
		Sfx.play("stamp"))
