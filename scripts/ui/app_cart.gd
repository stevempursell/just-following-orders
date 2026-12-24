extends AppView
## Cart and checkout. One checkout per vendor; every order is charged to a case.

var co_case := ""
var co_ship := ""

func root_page() -> Dictionary:
	return {"title": "Cart", "build": _build_cart}

func _build_cart() -> Control:
	var v := UI.vbox(16)
	var rets := G.cart_retailers()
	if rets.is_empty():
		return empty_state("Your cart is empty", "Find something in the Browser and add it here.")
	for rid in rets:
		var th: Dictionary = preload("res://scripts/ui/app_browser.gd")._themes()[rid]
		var pv := UI.vbox(12)
		pv.add_child(UI.lbl(th.logo, UI.BODY if rid != "industrial" else UI.SMALL, th.fg, th.font))
		var items := G.cart_items(rid)
		var inner := UI.vbox(12)
		for it in items:
			inner.add_child(_item_row(it))
		var sub := G.subtotal(items)
		var sr := UI.hbox(8)
		sr.add_child(UI.lbl("Subtotal", UI.BODY, UI.INK, "bold"))
		sr.add_child(UI.spacer())
		sr.add_child(UI.lbl(UI.money(sub), UI.BODY, UI.INK, "black", false))
		inner.add_child(sr)
		for prob in G.checkout_problems(rid):
			inner.add_child(UI.lbl("⚠ " + prob, UI.SMALL, UI.CORAL, "bold"))
		inner.add_child(UI.btn("Checkout at " + Data.retailers[rid].name, func(): open_checkout(rid), "primary"))
		var ip := UI.panel(UI.PANEL, 14, 18)
		ip.add_child(inner)
		pv.add_child(ip)
		var outer := UI.panel(th.bg, 18, 16)
		outer.add_child(pv)
		v.add_child(outer)
	return v

func _item_row(it: Dictionary) -> Control:
	var p := Data.product(it.pid)
	var h := UI.hbox(14)
	h.add_child(ProductArt.new().setup(p, Vector2(110, 110)))
	var v := UI.vbox(6)
	v.add_child(UI.lbl(p.name, UI.SMALL, UI.INK, "medium"))
	var row := UI.hbox(10)
	row.add_child(UI.lbl(UI.money(float(p.price)) + " each", UI.SMALL, UI.INK2, "regular", false))
	row.add_child(UI.spacer())
	var moq := int(p.get("moq", 1))
	row.add_child(W.stepper(int(it.qty), moq, func(n):
		if n < moq:
			G.cart_set_qty(it.pid, 0 if n < 1 or moq > 1 and n < moq else n)
		else:
			G.cart_set_qty(it.pid, n)))
	v.add_child(row)
	var rm := UI.btn("Remove", func(): G.cart_set_qty(it.pid, 0), "ghost", UI.TINY)
	rm.custom_minimum_size = Vector2(0, 44)
	rm.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(rm)
	h.add_child(v)
	return h

# ------------------------------------------------------------- checkout

func open_checkout(rid: String) -> void:
	co_case = desk.active_case if desk.active_case in _chargeable() else ""
	co_ship = ""
	push({"title": "Checkout", "build": func(): return _build_checkout(rid)})

func _chargeable() -> Array:
	var out: Array = []
	for cid in G.all_cases_sorted():
		if G.case_inst(cid).state in ["new", "open", "ordered"]:
			out.append(cid)
	return out

func _build_checkout(rid: String) -> Control:
	var v := UI.vbox(16)
	var items := G.cart_items(rid)
	if items.is_empty():
		return empty_state("Nothing to check out", "Your cart for this vendor is empty.")
	v.add_child(UI.lbl(Data.retailers[rid].name, UI.H2, UI.INK, "black"))
	for it in items:
		var p := Data.product(it.pid)
		v.add_child(UI.lbl("%d × %s  ·  %s" % [it.qty, p.name, UI.money(float(p.price) * int(it.qty))], UI.SMALL, UI.INK))
	# 1. Case
	v.add_child(section("1 · Charge to case"))
	var cases := _chargeable()
	if cases.is_empty():
		v.add_child(UI.lbl("You have no open cases to charge this to.", UI.SMALL, UI.CORAL, "bold"))
	for cid in cases:
		v.add_child(_case_choice(cid))
	# 2. Shipping
	v.add_child(section("2 · Shipping"))
	var opts := G.checkout_options(rid)
	if opts.is_empty():
		v.add_child(UI.lbl("These items have no shipping method in common. Check out separately.", UI.SMALL, UI.CORAL, "bold"))
	for q in opts:
		v.add_child(_ship_choice(q))
	# 3. Summary
	v.add_child(section("3 · Review"))
	var sub := G.subtotal(items)
	var ship_price := 0.0
	for q in opts:
		if q.id == co_ship:
			ship_price = q.price
	var discount := snappedf(sub * Ads.coupon(rid), 0.01)
	var total := sub - discount + ship_price
	var sumv := UI.vbox(8)
	sumv.add_child(W.kv("Subtotal", UI.money(sub)))
	if discount > 0.0:
		sumv.add_child(W.kv("Partner coupon", "−" + UI.money(discount), UI.GREEN, "bold"))
	sumv.add_child(W.kv("Shipping", UI.money(ship_price) if co_ship != "" else "—"))
	sumv.add_child(W.kv("Total", UI.money(total), UI.INK, "black"))
	if co_case != "":
		var c := G.case_def(co_case)
		var spent := 0.0
		for o in G.case_orders(co_case):
			spent += float(o.total)
		var left := float(c.budget) - spent - total
		sumv.add_child(W.kv("Case budget left", UI.money(left) if left >= 0 else "%s OVER" % UI.money(-left), UI.CORAL if left < 0 else UI.GREEN, "bold"))
		if c.get("unauthorized", false):
			sumv.add_child(UI.lbl("⚠ Not a Provision client. This purchase will be flagged, and recovered from your wages.", UI.SMALL, UI.CORAL, "bold"))
		else:
			var cut := G.pay_cfg("commission", 10) + left
			if left < 0:
				sumv.add_child(W.kv("Your pay if rated 4★+", "−" + UI.money(-cut) if cut < 0 else UI.money(cut), UI.CORAL, "bold"))
			else:
				sumv.add_child(W.kv("Your pay if rated 4★+", UI.money(cut), UI.GREEN, "bold"))
	for prob in G.checkout_problems(rid):
		sumv.add_child(UI.lbl("⚠ " + prob, UI.SMALL, UI.CORAL, "bold"))
	var sp := UI.panel(UI.PANEL, 16, 20, UI.LINE, 2)
	sp.add_child(sumv)
	v.add_child(sp)
	var place := UI.btn("Place order  (%d min)" % G.action_cost("checkout"), func(): _place(rid), "primary")
	place.disabled = co_case == "" or co_ship == "" or not G.checkout_problems(rid).is_empty()
	v.add_child(place)
	return v

func _case_choice(cid: String) -> Control:
	var c := G.case_def(cid)
	var sel := cid == co_case
	var h := UI.hbox(12)
	h.add_child(UI.lbl("●" if sel else "○", UI.H2, UI.TEAL if sel else UI.INK2, "bold", false))
	var vv := UI.vbox(2)
	vv.add_child(UI.lbl("%s · %s" % [c.title, Data.customer(c.customer).name], UI.SMALL, UI.INK, "bold"))
	vv.add_child(UI.lbl("%s · %s" % [UI.money(float(c.budget)), W.due_text(cid)], UI.TINY, UI.INK2))
	h.add_child(vv)
	return UI.tappable(h, func():
		co_case = cid
		render(), UI.tint(Color("#E4F1EE")) if sel else UI.PANEL, UI.TEAL if sel else UI.LINE, 14, 14)

func _ship_choice(q: Dictionary) -> Control:
	var sel: bool = q.id == co_ship
	var h := UI.hbox(12)
	h.add_child(UI.lbl("●" if sel else "○", UI.H2, UI.TEAL if sel else UI.INK2, "bold", false))
	var vv := UI.vbox(2)
	var top := UI.hbox(8)
	top.add_child(UI.lbl(q.name, UI.SMALL, UI.INK if q.available else UI.INK2, "bold"))
	top.add_child(UI.lbl("Free" if q.price == 0 else UI.money(q.price), UI.SMALL, UI.INK, "bold", false))
	vv.add_child(top)
	if not q.available:
		vv.add_child(UI.lbl(q.reason, UI.TINY, UI.CORAL, "medium"))
	else:
		var eta := Shipping.window_label(q, G.now())
		vv.add_child(UI.lbl(("Arrives " if q.earliest == q.latest else "Window ") + eta, UI.TINY, UI.INK, "medium"))
		if co_case != "":
			var dl := G.case_deadline(co_case)
			var c := G.case_def(co_case)
			var msg := ""
			var col := UI.GREEN
			if q.earliest > dl:
				msg = "✗ Misses the deadline (%s)" % Cal.fmt_abs(dl); col = UI.CORAL
			elif q.latest > dl:
				msg = "⚠ Might miss the deadline (%s)" % Cal.fmt_abs(dl); col = UI.tone(Color("#C07A00"))
			elif c.has("not_before") and q.earliest < Cal.abs_time(int(c.not_before.day), int(c.not_before.minute)):
				msg = "✗ Arrives before the client wants it"; col = UI.CORAL
			else:
				msg = "✓ Meets the deadline"
			vv.add_child(UI.lbl(msg, UI.TINY, col, "bold"))
	h.add_child(vv)
	var b := UI.tappable(h, func():
		if q.available:
			co_ship = q.id
			render(), UI.tint(Color("#E4F1EE")) if sel else (UI.PANEL if q.available else UI.tint(Color("#F1EEE8"))), UI.TEAL if sel else UI.LINE, 14, 14)
	return b

func _place(rid: String) -> void:
	var r := G.checkout(rid, co_case, co_ship)
	if not r.ok:
		Sfx.play("error")
		desk.toast("error", "Order not placed", r.error)
		render()
		return
	Sfx.play("cash")
	var o: Dictionary = r.order
	desk.toast("order", "Order %s placed" % o.id, "Charged to " + G.case_def(o.case).title)
	stack.resize(1)
	push({"title": "Order placed", "build": func(): return _build_done(o)})

func _build_done(o: Dictionary) -> Control:
	var v := UI.vbox(16)
	v.add_child(UI.gap(20))
	var stamp := UI.lbl("ORDER PLACED", UI.H1, UI.TEAL, "display")
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(stamp)
	var id := UI.lbl(o.id, UI.BODY, UI.INK2, "mono")
	id.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(id)
	var p := UI.panel(UI.PANEL, 16, 22, UI.LINE, 2)
	var pv := UI.vbox(8)
	pv.add_child(W.kv("Case", G.case_def(o.case).title))
	pv.add_child(W.kv("Ship to", o.ship_to))
	pv.add_child(W.kv("Shipping", o.ship_name))
	var eta := Cal.fmt_abs(int(o.deliver_at)) if o.earliest == o.latest else "%s – %s" % [Cal.fmt_day(Cal.day_of(int(o.earliest))), Cal.fmt_day(Cal.day_of(int(o.latest)))]
	pv.add_child(W.kv("Expected", eta, UI.INK, "bold"))
	pv.add_child(W.kv("Total", UI.money(float(o.total)), UI.INK, "black"))
	p.add_child(pv)
	v.add_child(p)
	v.add_child(UI.btn("Back to the chat", func(): desk.open_case(o.case), "primary"))
	v.add_child(UI.btn("View orders", func(): desk.go("orders"), "secondary"))
	return v
