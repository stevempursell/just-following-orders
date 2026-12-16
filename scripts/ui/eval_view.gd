extends Control
## End-of-day Performance Review. Management's priorities, not the client's.

var desk: Node
var ev: Dictionary
var final := true

func setup(d: Node, e: Dictionary, is_final: bool) -> void:
	desk = d
	ev = e
	final = is_final
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("#ECE6D8")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var v := UI.vbox(18)
	var sc := UI.scroll(UI.margin(v, 30, 40 + 20, 30, 60))
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sc)
	_build(v)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)
	if final:
		Sfx.play_music("music_eval")

func _build(v: VBoxContainer) -> void:
	var sc: Dictionary = ev.score
	var m: Dictionary = ev.metrics
	v.add_child(UI.lbl("PROVISION SERVICES", UI.SMALL, UI.INK2, "display"))
	v.add_child(UI.lbl("Performance Review", UI.H1, UI.INK, "black"))
	v.add_child(UI.lbl("Associate 0417  ·  " + Cal.fmt_day_long(int(ev.day)), UI.SMALL, UI.INK2, "medium"))
	# Grade stamp
	var gh := UI.hbox(24)
	var stamp := Label.new()
	stamp.text = sc.grade
	stamp.add_theme_font_override("font", UI.font("display"))
	stamp.add_theme_font_size_override("font_size", 150)
	var gcol: Color = UI.TEAL if sc.grade in ["A", "B"] else UI.CORAL
	stamp.add_theme_color_override("font_color", gcol)
	stamp.pivot_offset = Vector2(60, 90)
	gh.add_child(stamp)
	var gv := UI.vbox(4)
	gv.add_child(UI.lbl("PROVISION ALIGNMENT INDEX", UI.TINY, UI.INK2, "black"))
	gv.add_child(UI.lbl(str(sc.pai), 72, UI.INK, "display", false))
	gv.add_child(UI.lbl("%d of %d cases handled" % [m.completed, m.total], UI.SMALL, UI.INK, "bold"))
	gh.add_child(gv)
	v.add_child(gh)
	if final and not G.settings.get("reduce_motion", false):
		stamp.scale = Vector2(2.2, 2.2)
		stamp.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.5)
		tw.tween_callback(func(): Sfx.play("stamp"))
		tw.parallel().tween_property(stamp, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(stamp, "modulate:a", 1.0, 0.1)
	# Metrics, in the order management cares about them.
	var mp := UI.panel(UI.PANEL, 18, 22, UI.LINE, 2)
	var mv := UI.vbox(14)
	mv.add_child(UI.lbl("HOW YOU WERE MEASURED", UI.TINY, UI.INK2, "black"))
	mv.add_child(_bar("Policy compliance", sc.compliance, "35%"))
	mv.add_child(_bar("Spend efficiency", sc.spend_eff, "25%"))
	mv.add_child(_bar("Completion", sc.completion, "20%"))
	mv.add_child(_bar("On-time delivery", sc.ontime, "10%"))
	mv.add_child(_bar("Client satisfaction", sc.csat, "10%"))
	mv.add_child(UI.lbl("Spent %s of %s budgeted · %d policy violation%s" % [UI.money(m.budget_used), UI.money(m.budget_total), m.violations, "" if m.violations == 1 else "s"], UI.SMALL, UI.INK2))
	var rated := int(m.get("rated", 0))
	var transit := int(m.get("in_transit", 0))
	var rt := "Client ratings received today: %d." % rated if rated > 0 else "No client ratings received today, so satisfaction is scored at 50% and on-time is assumed."
	if transit > 0:
		rt += " %d order%s still in transit; clients rate on delivery." % [transit, "" if transit == 1 else "s"]
	mv.add_child(UI.lbl(rt, UI.SMALL, UI.INK2))
	mp.add_child(mv)
	v.add_child(mp)
	if ev.has("pay"):
		v.add_child(_pay_panel(ev.pay))
	# Cases
	v.add_child(UI.lbl("CASES", UI.TINY, UI.INK2, "black"))
	for row in ev.rows:
		v.add_child(_case_row(row))
	if not ev.referred.is_empty():
		var rp := UI.panel(UI.NIGHT, 14, 20)
		var rv := UI.vbox(8)
		rv.add_child(UI.lbl("REFERRED TO CLIENT CONTINUITY", UI.SMALL, Color("#FF8A7E"), "mono_bold"))
		for cid in ev.referred:
			var c := G.case_def(cid)
			rv.add_child(UI.lbl("%s  %s (%s)" % [c.number, c.title, Data.customer(c.customer).name], UI.SMALL, Color("#EDEAE2"), "mono"))
		rv.add_child(UI.lbl("No further action is required from you.", UI.TINY, Color(1, 1, 1, 0.6), "mono"))
		rp.add_child(rv)
		v.add_child(rp)
	if not ev.outstanding.is_empty():
		v.add_child(UI.lbl("%d case%s carried over to tomorrow." % [ev.outstanding.size(), "" if ev.outstanding.size() == 1 else "s"], UI.SMALL, UI.INK2, "bold"))
	# Manager memo
	var memo := UI.panel(Color("#FFFDF5"), 4, 26, UI.LINE, 2)
	var memv := UI.vbox(10)
	var mh := UI.hbox(12)
	mh.add_child(W.avatar("delia", 52))
	var mhv := UI.vbox(0)
	mhv.add_child(UI.lbl("Delia Marsh", UI.SMALL, UI.INK, "bold"))
	mhv.add_child(UI.lbl("Regional Acquisitions Lead", UI.TINY, UI.INK2))
	mh.add_child(mhv)
	memv.add_child(mh)
	memv.add_child(UI.rich(UI.esc(ev.comment), UI.BODY, UI.INK))
	memo.add_child(memv)
	v.add_child(memo)
	if final:
		var label := "Go home" if not G.is_last_day() else "Go home (end of demo)"
		v.add_child(UI.btn(label, func():
			Sfx.play("thud")
			queue_free()
			desk.after_eval(), "dark"))
	else:
		v.add_child(UI.btn("Close", queue_free, "secondary"))

func _bar(label: String, value: float, weight: String) -> Control:
	var v := UI.vbox(4)
	var h := UI.hbox(8)
	h.add_child(UI.lbl(label, UI.SMALL, UI.INK, "bold"))
	h.add_child(UI.lbl("weight " + weight, UI.TINY, UI.INK2, "regular", false))
	h.add_child(UI.lbl("%d%%" % int(round(value * 100)), UI.SMALL, UI.INK, "black", false))
	v.add_child(h)
	var track := Control.new()
	track.custom_minimum_size = Vector2(0, 14)
	var bg := ColorRect.new()
	bg.color = UI.LINE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	track.add_child(bg)
	var fill := ColorRect.new()
	fill.color = UI.TEAL if value >= 0.7 else (UI.MUSTARD if value >= 0.4 else UI.CORAL)
	fill.anchor_bottom = 1.0
	fill.anchor_right = 0.0
	track.add_child(fill)
	if final:
		create_tween().tween_property(fill, "anchor_right", clampf(value, 0, 1), 0.8).set_delay(0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		fill.anchor_right = clampf(value, 0, 1)
	v.add_child(track)
	return v

func _case_row(row: Dictionary) -> Control:
	var p := UI.panel(UI.PANEL, 12, 16, UI.LINE, 2)
	var h := UI.hbox(12)
	var v := UI.vbox(2)
	v.add_child(UI.lbl(row.title, UI.SMALL, UI.INK, "bold"))
	v.add_child(UI.lbl(row.customer, UI.TINY, UI.INK2))
	h.add_child(v)
	var r := UI.vbox(2)
	if int(row.stars) >= 1:
		var st := UI.stars(float(row.stars), UI.SMALL)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(st)
		var t := "%s / %s" % [UI.money(row.spend), UI.money(row.budget)]
		if row.ontime == false:
			t += " · late"
		var l := UI.lbl(t, UI.TINY, UI.CORAL if row.spend > row.budget or row.ontime == false else UI.INK2, "medium", false)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(l)
	else:
		if int(row.get("due", -1)) >= 0:
			var tl := UI.lbl("In transit", UI.SMALL, UI.INK2, "bold", false)
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			r.add_child(tl)
			var dl := UI.lbl("%s spent · arrives %s" % [UI.money(row.spend), Cal.fmt_day(Cal.day_of(int(row.due)))], UI.TINY, UI.CORAL if row.spend > row.budget else UI.INK2, "medium", false)
			dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			r.add_child(dl)
			h.add_child(r)
			p.add_child(h)
			return p
		var lab: String = {"declined": "Declined", "expired": "Expired", "reported": "Forwarded", "new": "Not started", "open": "In progress"}.get(row.state, row.state)
		r.add_child(UI.lbl(lab, UI.SMALL, UI.INK2, "bold", false))
	h.add_child(r)
	p.add_child(h)
	return p

func _pay_panel(pay: Dictionary) -> Control:
	var p := UI.panel(UI.PANEL, 18, 22, UI.LINE, 2)
	var v := UI.vbox(8)
	v.add_child(UI.lbl("YOUR PAY STATEMENT", UI.TINY, UI.INK2, "black"))
	var lines: Array = pay.get("lines", [])
	if lines.is_empty():
		v.add_child(UI.lbl("No pay posted today.", UI.SMALL, UI.INK2))
	for e in lines:
		var h := UI.hbox(10)
		var l := UI.lbl(String(e.label), UI.SMALL, UI.INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var amt := float(e.amount)
		h.add_child(UI.lbl(("+" if amt >= 0 else "−") + UI.money(absf(amt)), UI.SMALL, UI.TEAL if amt >= 0 else UI.CORAL, "mono_bold", false))
		v.add_child(h)
	var net := float(pay.get("net", 0.0))
	var nh := UI.hbox(10)
	var nl := UI.lbl("Net today", UI.SMALL, UI.INK, "bold")
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nh.add_child(nl)
	nh.add_child(UI.lbl(("+" if net >= 0 else "−") + UI.money(absf(net)), UI.SMALL, UI.TEAL if net >= 0 else UI.CORAL, "mono_bold", false))
	v.add_child(nh)
	v.add_child(UI.lbl("Balance owed to Provision: " + UI.money(float(pay.get("debt", 0.0))), UI.BODY, UI.INK, "black"))
	v.add_child(UI.lbl("Your PAY: %s. Interest of 1%% is added to the balance overnight." % UI.money(G.cash()), UI.SMALL, UI.INK2))
	v.add_child(UI.lbl("Pay posts when a client rates a delivered case: $%d commission, plus the unspent budget if they rate it 4★ or better." % int(G.pay_cfg("commission", 10)), UI.TINY, UI.INK2))
	p.add_child(v)
	return p
