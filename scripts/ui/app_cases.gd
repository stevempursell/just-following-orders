extends AppView
## Cases: the assignment queue and case files.

func root_page() -> Dictionary:
	return {"title": "Cases", "build": _build_list}

func _build_list() -> Control:
	var v := UI.vbox(14)
	if G.state.orders.is_empty() and G.state.day == 0:
		var tip := UI.panel(Color("#E4F1EE"), 16, 20)
		var tv := UI.vbox(6)
		tv.add_child(UI.lbl("How this works", UI.SMALL, UI.TEAL_DARK, "black"))
		tv.add_child(UI.lbl("Open a case and read what the client actually needs. Then tap Shop for this case to search the vendors. Every action costs time; the clock is top right.", UI.SMALL, UI.TEAL_DARK))
		tip.add_child(tv)
		v.add_child(tip)
	var groups := {"Needs action": [], "Awaiting delivery": [], "Delivered": [], "Closed": []}
	for cid in G.all_cases_sorted():
		match G.case_phase(cid):
			"new", "open": groups["Needs action"].append(cid)
			"awaiting": groups["Awaiting delivery"].append(cid)
			"delivered": groups["Delivered"].append(cid)
			_: groups["Closed"].append(cid)
	if G.state.cases.is_empty():
		return empty_state("No cases", "New requests will appear here.")
	for g in groups:
		if groups[g].is_empty():
			continue
		v.add_child(section("%s · %d" % [g, groups[g].size()]))
		for cid in groups[g]:
			v.add_child(_card(cid))
	return v

func _card(cid: String) -> Control:
	var c := G.case_def(cid)
	var ci := G.case_inst(cid)
	var dark: bool = c.kind == "continuity"
	var fg := Color("#F4F1EA") if dark else UI.INK
	var sub := Color("#B9C0CF") if dark else UI.INK2
	var v := UI.vbox(8)
	var top := UI.hbox(10)
	top.add_child(UI.kind_badge(c.kind))
	top.add_child(UI.lbl("#" + c.number, UI.TINY, sub, "mono", false))
	top.add_child(UI.spacer())
	top.add_child(W.case_chip(cid))
	v.add_child(top)
	var h := UI.hbox(14)
	h.add_child(W.avatar(c.customer, 56))
	var tv := UI.vbox(0)
	tv.add_child(UI.lbl(c.title, UI.H2, fg, "black"))
	tv.add_child(UI.lbl(Data.customer(c.customer).name, UI.SMALL, sub, "medium"))
	h.add_child(tv)
	v.add_child(h)
	var bottom := UI.hbox(16)
	bottom.add_child(UI.lbl("Budget " + UI.money(float(c.budget)), UI.SMALL, fg, "bold", false))
	var dl := G.case_deadline(cid)
	var urgent: bool = ci.state in ["new", "open"] and dl - G.now() < 24 * 60
	match G.case_phase(cid):
		"awaiting":
			var nx: Dictionary = G.case_delivery(cid).next
			bottom.add_child(UI.lbl(W.order_when(nx), UI.SMALL, fg, "bold", false))
		"delivered":
			var stars := int(G.state.flags.get(cid + ".rated", 0))
			if stars > 0:
				bottom.add_child(UI.lbl("Rated " + "★".repeat(stars) + "☆".repeat(5 - stars), UI.SMALL, UI.MUSTARD if not dark else Color("#F2C94C"), "bold", false))
		_:
			bottom.add_child(UI.lbl(W.due_text(cid), UI.SMALL, UI.CORAL if urgent else sub, "bold" if urgent else "medium", false))
	v.add_child(bottom)
	var bg := UI.NIGHT if dark else UI.PANEL
	if c.kind == "unverified":
		bg = Color("#ECEDEF")
	return UI.tappable(v, func(): open_case(cid), bg, Color.TRANSPARENT if dark else UI.LINE, 18, 20)

func open_case(cid: String) -> void:
	if stack.size() > 1:
		stack.resize(1)
	G.read_case(cid)
	desk.active_case = cid
	push({"title": "#" + G.case_def(cid).number, "build": func(): return _build_case(cid)})

func _build_case(cid: String) -> Control:
	var c := G.case_def(cid)
	var ci := G.case_inst(cid)
	var cust := Data.customer(c.customer)
	var v := UI.vbox(18)
	# Who
	var head := UI.hbox(16)
	head.add_child(W.avatar(c.customer, 80))
	var hv := UI.vbox(4)
	var tr := UI.hbox(10)
	tr.add_child(UI.kind_badge(c.kind))
	tr.add_child(W.case_chip(cid))
	hv.add_child(tr)
	hv.add_child(UI.lbl(c.title, UI.H1, UI.INK, "black"))
	hv.add_child(UI.lbl(cust.name + " · " + cust.get("role", ""), UI.SMALL, UI.INK2))
	head.add_child(hv)
	v.add_child(head)
	# The request itself
	var dark: bool = c.kind == "continuity"
	var msg := UI.panel(UI.NIGHT if dark else Color("#FFFFFF"), 18, 26, UI.LINE, 0 if dark else 2)
	var mv := UI.vbox(10)
	mv.add_child(UI.lbl(c.subject, UI.SMALL, Color("#FF8A7E") if dark else UI.INK2, "bold"))
	mv.add_child(UI.rich(UI.esc(String(G.case_inst(cid).get("msg", G.fill(c.message)))), UI.BODY, Color("#EDEAE2") if dark else UI.INK, "mono" if dark else "regular"))
	msg.add_child(mv)
	v.add_child(msg)
	# Case file
	var file := UI.panel(Color("#FBF6EA"), 18, 24, UI.LINE, 2)
	var fv := UI.vbox(10)
	fv.add_child(UI.lbl("CASE FILE", UI.TINY, UI.INK2, "black"))
	fv.add_child(W.kv("Budget", UI.money(float(c.budget)) + " incl. shipping", UI.INK, "bold"))
	if not c.get("unauthorized", false):
		fv.add_child(W.kv("Your pay", "%s + unspent budget if rated 4★+" % UI.money(G.pay_cfg("commission", 10)), UI.GREEN, "bold"))
	fv.add_child(W.kv("Deadline", Cal.fmt_abs(G.case_deadline(cid)), UI.INK, "bold"))
	if c.has("not_before"):
		fv.add_child(W.kv("Not before", Cal.fmt_abs(Cal.abs_time(int(c.not_before.day), int(c.not_before.minute))), UI.CORAL, "bold"))
	fv.add_child(W.kv("Ship to", c.ship_to))
	fv.add_child(UI.sep())
	fv.add_child(UI.lbl("YOUR NOTES", UI.TINY, UI.INK2, "black"))
	for n in c.get("notes", []):
		fv.add_child(UI.lbl("•  " + n, UI.SMALL, UI.INK, "medium"))
	if c.get("unauthorized", false):
		fv.add_child(UI.lbl("⚠  Sender is not a Provision client. Purchasing for non-clients violates Policy 2.", UI.SMALL, UI.CORAL, "bold"))
	file.add_child(fv)
	v.add_child(file)
	# Orders charged to this case
	var orders := G.case_orders(cid)
	if not orders.is_empty():
		var dd := G.case_delivery(cid)
		var pend := int(dd.total) - int(dd.delivered)
		var head_t := "Orders on this case"
		if pend > 0:
			head_t += " · %d awaiting delivery" % pend
		else:
			head_t += " · all delivered"
		v.add_child(section(head_t))
		var spent := 0.0
		for o in orders:
			spent += float(o.total)
			v.add_child(_order_summary(cid, o))
		var left := float(c.budget) - spent
		if pend > 0:
			v.add_child(UI.lbl("Rating and pay land once every order on this case is delivered.", UI.SMALL, UI.INK2, "medium"))
		v.add_child(UI.lbl("Spent %s of %s  ·  %s" % [UI.money(spent), UI.money(float(c.budget)), ("%s left" % UI.money(left)) if left >= 0 else ("%s OVER BUDGET" % UI.money(-left))], UI.SMALL, UI.CORAL if left < 0 else UI.INK2, "bold"))
	# Locker 4: WHAAT? stock you can send without charging the case
	if ci.state in ["new", "open", "ordered"] and G.locker_used() > 0:
		v.add_child(_locker_section(cid))
	# Actions
	if ci.state in ["new", "open", "ordered"]:
		var shop_label := "Shop for this case" if ci.state != "ordered" else "Add another item"
		v.add_child(UI.btn(shop_label, func(): desk.shop_for(cid), "primary"))
	if ci.state in ["new", "open"]:
		var row := UI.hbox(12)
		var acts: Array = c.get("actions", [])
		if "decline" in acts:
			var b := UI.btn("Decline case", func(): _confirm_decline(cid), "secondary", UI.SMALL)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(b)
		if "report" in acts:
			var b2 := UI.btn("Forward to Delia", func(): _confirm_report(cid), "dark", UI.SMALL)
			b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(b2)
		v.add_child(row)
	if ci.state in ["declined", "expired", "reported"]:
		v.add_child(UI.lbl("This case is closed.", UI.SMALL, UI.INK2, "medium"))
	return v

func _locker_section(cid: String) -> Control:
	var p := UI.panel(Color("#2B2F33"), 18, 20)
	var vv := UI.vbox(12)
	vv.add_child(UI.lbl("LOCKER 4 · OFF THE BOOKS", UI.TINY, Color("#F2B705"), "mono_bold"))
	vv.add_child(UI.lbl("Send something you already bought. Provision van, about 2 hours. The case pays nothing, so the whole budget is yours if it's rated 4★+.", UI.TINY, Color(1, 1, 1, 0.75)))
	for e in G.state.locker:
		if not (e.status in ["transit", "in"]):
			continue
		var pr := Data.product(e.pid)
		var h := UI.hbox(14)
		h.add_child(ProductArt.new().setup(pr, Vector2(96, 96)))
		var tv := UI.vbox(4)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl(String(pr.name).get_slice(" (", 0), UI.SMALL, Color.WHITE, "bold"))
		if e.status == "in":
			var b := UI.btn("Send to " + Data.customer(G.case_def(cid).customer).name.get_slice(" ", 0), func(): _confirm_locker(e.lid, cid), "custom", UI.SMALL, [Color("#F2B705"), Color("#1A1D20")])
			tv.add_child(b)
		else:
			tv.add_child(UI.lbl("Arrives " + Cal.fmt_abs(int(e.arrive_at)), UI.TINY, Color(1, 1, 1, 0.6), "medium"))
		h.add_child(tv)
		vv.add_child(h)
	p.add_child(vv)
	return p

func _confirm_locker(lid: String, cid: String) -> void:
	var e := G.locker_entry(lid)
	var c := G.case_def(cid)
	var mins := int(G.locker_cfg().get("handoff_minutes", 120))
	desk.confirm("Send from Locker 4?", "%s goes to %s by Provision van, arriving about %s. Nothing is charged to the case.\n\nTakes %d minutes to pack." % [String(Data.product(e.pid).name).get_slice(" (", 0), Data.customer(c.customer).name, Cal.fmt_abs(G.now() + G.action_cost("locker_send") + mins), G.action_cost("locker_send")], "Send it", func():
		var r := G.send_from_locker(lid, cid)
		if r.ok:
			Sfx.play("stamp")
			desk.toast("order", "Sent from Locker 4", "Arrives " + Cal.fmt_abs(int(r.order.deliver_at)))
		else:
			desk.toast("error", "Couldn't send", r.error))

func _order_summary(cid: String, o: Dictionary) -> Control:
	var c := G.case_def(cid)
	var vv := UI.vbox(6)
	var top := UI.hbox(8)
	top.add_child(UI.lbl(o.id, UI.SMALL, UI.INK2, "mono", false))
	top.add_child(UI.lbl(Data.retailers[o.retailer].name, UI.SMALL, UI.INK, "bold", false))
	top.add_child(UI.spacer())
	top.add_child(W.order_chip(o))
	vv.add_child(top)
	for it in o.items:
		vv.add_child(UI.lbl("%d × %s" % [it.qty, Data.product(it.pid).name], UI.SMALL, UI.INK))
	vv.add_child(UI.lbl(UI.money(float(o.total)), UI.SMALL, UI.INK2, "bold", false))
	var eta := W.order_when(o)
	var late := int(o.latest) > G.case_deadline(cid)
	var early := c.has("not_before") and int(o.earliest) < Cal.abs_time(int(c.not_before.day), int(c.not_before.minute))
	var col := UI.CORAL if late or early else UI.GREEN
	var tag := "  ·  after deadline" if late else ("  ·  too early" if early else "  ·  on time")
	vv.add_child(UI.lbl(eta + tag, UI.SMALL, col, "bold"))
	return UI.tappable(vv, func(): desk.open_order(o.id), UI.PANEL, UI.LINE, 14, 16)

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
