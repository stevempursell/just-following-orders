extends AppView
## Order history and fulfillment tracking.

func root_page() -> Dictionary:
	return {"title": "Orders", "build": _build_list}

func _build_list() -> Control:
	var v := UI.vbox(12)
	if G.state.orders.is_empty():
		return empty_state("No orders yet", "Orders you place appear here with delivery tracking.")
	var pending: Array = G.pending_orders()
	pending.sort_custom(func(a, b): return int(a.earliest) < int(b.earliest) if a.earliest != b.earliest else int(a.latest) < int(b.latest))
	var done: Array = G.state.orders.filter(func(o): return o.status == "delivered")
	done.sort_custom(func(a, b): return int(a.deliver_at) > int(b.deliver_at))
	v.add_child(section("Pending delivery · %d" % pending.size()))
	if pending.is_empty():
		v.add_child(UI.lbl("Nothing in transit.", UI.SMALL, UI.INK2, "medium"))
	for o in pending:
		v.add_child(_row(o))
	if not done.is_empty():
		v.add_child(section("Delivered · %d" % done.size()))
		for o in done:
			v.add_child(_row(o))
	return v

func _row(o: Dictionary) -> Control:
	var delivered: bool = o.status == "delivered"
	var v := UI.vbox(6)
	var top := UI.hbox(8)
	top.add_child(UI.lbl(o.id, UI.SMALL, UI.INK2, "mono", false))
	top.add_child(UI.lbl(Data.retailers[o.retailer].name, UI.SMALL, UI.INK, "bold", false))
	top.add_child(UI.spacer())
	top.add_child(W.order_chip(o))
	v.add_child(top)
	var names: Array = o.items.map(func(it): return "%d × %s" % [it.qty, Data.product(it.pid).name])
	v.add_child(UI.lbl("\n".join(PackedStringArray(names)), UI.SMALL, UI.INK, "medium"))
	var c := G.case_def(o.case)
	v.add_child(UI.lbl("%s  ·  to %s" % [c.title, o.ship_to], UI.TINY, UI.INK2))
	v.add_child(UI.lbl(W.order_when(o), UI.SMALL, UI.GREEN if delivered else UI.INK, "bold"))
	var card := UI.tappable(v, func(): open_order(o.id), UI.tint(Color("#F4F1EA")) if delivered else UI.PANEL, UI.LINE, 16, 18)
	return card

func open_order(oid: String) -> void:
	stack.resize(1)
	push({"title": oid, "build": func(): return _build_order(oid)})

func _build_order(oid: String) -> Control:
	var o := G.get_order(oid)
	var c := G.case_def(o.case)
	var v := UI.vbox(16)
	var hd := UI.hbox(12)
	hd.add_child(UI.lbl(Data.retailers[o.retailer].name, UI.H2, UI.INK, "black", false))
	hd.add_child(UI.spacer())
	hd.add_child(W.order_chip(o))
	v.add_child(hd)
	for it in o.items:
		var p := Data.product(it.pid)
		var h := UI.hbox(14)
		h.add_child(ProductArt.new().setup(p, Vector2(110, 110)))
		var vv := UI.vbox(4)
		vv.add_child(UI.lbl(p.name, UI.SMALL, UI.INK, "medium"))
		vv.add_child(UI.lbl("%d × %s" % [it.qty, UI.money(float(it.price))], UI.SMALL, UI.INK2))
		h.add_child(vv)
		v.add_child(h)
	var p := UI.panel(UI.PANEL, 16, 20, UI.LINE, 2)
	var pv := UI.vbox(8)
	pv.add_child(W.kv("Case", "%s (#%s)" % [c.title, c.number]))
	pv.add_child(W.kv("Ship to", o.ship_to))
	pv.add_child(W.kv("Method", o.ship_name))
	pv.add_child(W.kv("Subtotal", UI.money(float(o.subtotal))))
	if float(o.get("discount", 0.0)) > 0.0:
		pv.add_child(W.kv("Partner coupon", "−" + UI.money(float(o.discount)), UI.GREEN, "bold"))
	pv.add_child(W.kv("Shipping", UI.money(float(o.ship_cost))))
	pv.add_child(W.kv("Total", UI.money(float(o.total)), UI.INK, "black"))
	p.add_child(pv)
	v.add_child(p)
	v.add_child(section("Tracking"))
	var steps := [["Order placed", int(o.placed_at), true], ["Shipped", int(o.placed_at) + 60, o.status != "processing"]]
	if o.earliest == o.latest or o.status == "delivered":
		steps.append(["Delivered", int(o.deliver_at), o.status == "delivered"])
	else:
		steps.append(["Delivery window %s – %s" % [Cal.fmt_day(Cal.day_of(int(o.earliest))), Cal.fmt_day(Cal.day_of(int(o.latest)))], -1, false])
	for s in steps:
		var h := UI.hbox(12)
		h.add_child(UI.lbl("●" if s[2] else "○", UI.BODY, UI.TEAL if s[2] else UI.INK2, "bold", false))
		h.add_child(UI.lbl(s[0], UI.SMALL, UI.INK if s[2] else UI.INK2, "bold"))
		if s[1] >= 0:
			h.add_child(UI.lbl(Cal.fmt_abs(s[1]), UI.TINY, UI.INK2, "regular", false))
		v.add_child(h)
	var dl := G.case_deadline(o.case)
	v.add_child(UI.lbl("Client deadline: " + Cal.fmt_abs(dl), UI.SMALL, UI.CORAL if int(o.latest) > dl else UI.INK2, "bold"))
	v.add_child(UI.btn("Open the chat", func(): desk.open_case(o.case), "secondary"))
	return v
