extends AppView
## Me (the Office): today's numbers, past reviews, company directory and settings.

func root_page() -> Dictionary:
	return {"title": "Me · Associate 0417", "build": _build_root}

func _build_root() -> Control:
	var v := UI.vbox(16)
	v.add_child(UI.lbl("EMPLOYEE ID  " + G.employee_id, UI.SMALL, UI.INK2, "mono_bold"))
	# Today
	var today := G.build_eval(int(G.state.day))
	var tp := UI.panel(UI.SLAB, 18, 24)
	var tv := UI.vbox(10)
	tv.add_child(UI.lbl("TODAY · " + Cal.fmt_day_long(G.state.day).to_upper(), UI.TINY, Color(1, 1, 1, 0.6), "black"))
	var m: Dictionary = today.metrics
	tv.add_child(UI.lbl("%d of %d cases handled" % [m.completed, m.total], UI.H2, Color.WHITE, "black"))
	tv.add_child(UI.lbl("Spent %s of %s budgeted on handled cases" % [UI.money(m.budget_used), UI.money(m.budget_total)], UI.SMALL, Color(1, 1, 1, 0.8)))
	tv.add_child(UI.lbl("%s left in your shift" % _dur(G.minutes_left()), UI.SMALL, UI.MUSTARD, "bold"))
	tv.add_child(UI.lbl("Provision Alignment Index (projected): %d" % today.score.pai, UI.SMALL, Color(1, 1, 1, 0.8)))
	tp.add_child(tv)
	v.add_child(tp)
	if G.is_working():
		v.add_child(UI.btn("Clock out early", _confirm_clockout, "dark"))
	# Pay
	v.add_child(section("Pay and balance"))
	var pp := UI.panel(UI.PANEL, 16, 20, UI.LINE, 2)
	var pv := UI.vbox(8)
	pv.add_child(UI.lbl("Owed to Provision: " + UI.money(G.debt()), UI.H2, UI.INK, "black"))
	pv.add_child(UI.lbl("Your PAY: " + UI.money(G.cash()), UI.H2, UI.TEAL, "black"))
	var need := G.pay_cfg("min_payment", 150)
	var paid := float(G.state.wallet.get("paid_week", 0.0))
	var due_txt := "Minimum %s by Fri 12:00 PM · paid %s" % [UI.money(need), UI.money(paid)]
	if G.state.flags.get("credit.restricted", false):
		due_txt += " · Credit RESTRICTED"
	if int(G.state.day) >= 3 and paid < need and G.debt() > 0.0:
		desk.tacky("friday")
	pv.add_child(UI.lbl(due_txt, UI.SMALL, UI.CORAL if paid < need else UI.GREEN, "bold"))
	if G.is_working() and G.cash() > 0.0 and G.debt() > 0.0:
		var ph := UI.hbox(10)
		for amt in [50.0, need, G.cash()]:
			if amt > G.cash() + 0.005 and amt != G.cash():
				continue
			var label := ("Pay all " + UI.money(amt)) if is_equal_approx(amt, G.cash()) else ("Pay " + UI.money(amt))
			var b := UI.btn(label, func():
				var r := G.pay_debt(amt)
				if r.ok:
					Sfx.play("cash")
					desk.toast("pay", "Paid " + UI.money(float(r.amount)), "Owed now " + UI.money(G.debt()))
				else:
					desk.toast("error", "Couldn't pay", r.error), "secondary", UI.SMALL)
			ph.add_child(b)
		pv.add_child(ph)
		pv.add_child(UI.lbl("%d min to pay." % G.action_cost("pay_debt"), UI.TINY, UI.INK2))
	var ledger: Array = G.state.wallet.ledger
	for i in range(ledger.size() - 1, maxi(-1, ledger.size() - 9), -1):
		var e: Dictionary = ledger[i]
		var h := UI.hbox(10)
		var l := UI.lbl(String(e.label), UI.TINY, UI.INK)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var amt := float(e.amount)
		h.add_child(UI.lbl(("+" if amt >= 0 else "−") + UI.money(absf(amt)), UI.TINY, UI.TEAL if amt >= 0 else UI.CORAL, "mono_bold", false))
		pv.add_child(h)
	pp.add_child(pv)
	v.add_child(pp)
	var perks := Ads.perk_lines()
	if not perks.is_empty():
		v.add_child(section("Partner perks"))
		var kp := UI.panel(UI.PANEL, 16, 20, UI.LINE, 2)
		var kv := UI.vbox(6)
		for line in perks:
			kv.add_child(UI.lbl("•  " + line, UI.SMALL, UI.INK, "medium"))
		kp.add_child(kv)
		v.add_child(kp)
	# Desk 4
	v.add_child(section("Desk 4"))
	var dp := UI.panel(UI.PANEL, 16, 12, UI.LINE, 2)
	var dv := UI.vbox(8)
	dv.add_child(Cubicle.new().setup(G.desk_items()))
	for e in G.state.desk:
		var p := Data.product(e.pid)
		var st := ""
		match String(e.status):
			"transit": st = "arrives " + Cal.fmt_abs(int(e.arrive_at))
			"confiscated": st = "held by Facilities"
			_:
				if G.gear_obsolete(e):
					st = "obsolete"
				elif G.gear_active(e):
					st = String(p.perk.get("tag", "working"))
				else:
					st = "on the desk"
		dv.add_child(UI.lbl("•  %s · %s" % [String(p.name).get_slice(" (", 0), st], UI.TINY, UI.CORAL if st in ["obsolete", "held by Facilities"] else UI.INK))
	for sid in Data.deals.get("sets", {}):
		var have := G.set_progress(sid).size()
		if have > 0 or G.state.locker.any(func(e): return Data.product(e.pid).has("collectible")):
			dv.add_child(UI.lbl("%s: %d of %d on the desk" % [Data.deals.sets[sid].name, have, Data.deals.sets[sid].pids.size()], UI.TINY, UI.INK2, "bold"))
	if G.state.desk.is_empty():
		dv.add_child(UI.lbl("Nothing of yours yet.", UI.TINY, UI.INK2))
	dp.add_child(dv)
	v.add_child(dp)
	# Locker 4
	v.add_child(section("Locker 4"))
	var lp := UI.panel(Color("#2B2F33"), 16, 20)
	var lv := UI.vbox(6)
	lv.add_child(UI.lbl("%d/%d slots · label still says 0416" % [G.locker_used(), G.locker_slots()], UI.SMALL, Color("#F2B705"), "mono_bold"))
	var listed := false
	for e in G.state.locker:
		var nm := String(Data.product(e.pid).name).get_slice(" (", 0)
		var st: String = {"transit": "arrives " + Cal.fmt_abs(int(e.arrive_at)), "in": "in the locker", "used": "sent to " + String(G.case_def(String(e.cid)).get("title", "")), "swept": "cleared by Facilities", "desk": "on Desk 4"}.get(e.status, "")
		lv.add_child(UI.lbl("•  %s · %s" % [nm, st], UI.TINY, Color(1, 1, 1, 0.85 if e.status in ["transit", "in"] else 0.5)))
		if e.status == "in" and Data.product(e.pid).has("collectible") and G.is_working():
			var lid: String = e.lid
			lv.add_child(UI.btn("Put it on Desk 4  (%d min)" % G.action_cost("display"), func():
				var r := G.display_collectible(lid)
				if not r.ok:
					desk.toast("error", "Couldn't", r.error), "custom", UI.TINY, [Color("#F2B705"), Color("#2B2F33")]))
		listed = true
	if not listed:
		lv.add_child(UI.lbl("Empty.", UI.TINY, Color(1, 1, 1, 0.6)))
	var sw: Dictionary = G.next_sweep()
	if not sw.is_empty():
		lv.add_child(UI.lbl("Facilities clears it %s." % Cal.fmt_abs(Cal.abs_time(int(sw.day), int(sw.minute))), UI.TINY, UI.CORAL, "bold"))
	lp.add_child(lv)
	v.add_child(lp)
	# Reviews
	if not G.state.evals.is_empty():
		v.add_child(section("Performance reviews"))
		for ev in G.state.evals:
			var h := UI.hbox(12)
			h.add_child(UI.lbl(ev.score.grade, UI.H1, UI.CORAL if ev.score.grade in ["C", "D"] else UI.TEAL, "display", false))
			var hv := UI.vbox(2)
			hv.add_child(UI.lbl(Cal.fmt_day_long(int(ev.day)), UI.BODY, UI.INK, "bold"))
			hv.add_child(UI.lbl("Alignment Index %d · %d/%d handled" % [ev.score.pai, ev.metrics.completed, ev.metrics.total], UI.SMALL, UI.INK2))
			h.add_child(hv)
			v.add_child(UI.tappable(h, func(): desk.show_eval(ev, false), UI.PANEL, UI.LINE, 16, 18))
	# Directory
	v.add_child(section("Company directory"))
	for who in ["delia", "pal", "people", "continuity"]:
		var c := Data.customer(who)
		var h := UI.hbox(14)
		h.add_child(W.avatar(who, 52))
		var hv := UI.vbox(0)
		hv.add_child(UI.lbl(c.name, UI.SMALL, UI.INK, "bold"))
		hv.add_child(UI.lbl(c.role, UI.TINY, UI.INK2))
		h.add_child(hv)
		var p := UI.panel(UI.PANEL, 14, 14, UI.LINE, 2)
		p.add_child(h)
		v.add_child(p)
	# Settings
	v.add_child(section("Settings"))
	v.add_child(_slider("Sound effects", "sfx"))
	v.add_child(_slider("Music", "music"))
	var ts := UI.hbox(10)
	ts.add_child(UI.lbl("Text size", UI.SMALL, UI.INK, "bold"))
	for opt in [["S", 0.9], ["M", 1.0], ["L", 1.15], ["XL", 1.3]]:
		var on: bool = is_equal_approx(float(G.settings.text_scale), opt[1])
		var b := UI.btn(opt[0], func():
			G.settings.text_scale = opt[1]
			G.save_settings()
			desk.rebuild(), "primary" if on else "secondary", UI.SMALL)
		b.custom_minimum_size = Vector2(80, 64)
		ts.add_child(b)
	v.add_child(ts)
	v.add_child(UI.theme_picker(desk.rebuild))
	var tk := CheckButton.new()
	tk.text = "Tacky (desktop helper)"
	tk.button_pressed = bool(G.settings.get("tacky", true))
	tk.add_theme_font_size_override("font_size", UI.s(UI.SMALL))
	tk.add_theme_color_override("font_color", UI.INK)
	tk.add_theme_color_override("font_pressed_color", UI.INK)
	tk.toggled.connect(func(on):
		G.settings.tacky = on
		G.save_settings())
	v.add_child(tk)
	if Fps.visible: # testing aid, on with the hidden frame-rate readout
		v.add_child(_ad_schedule())
	v.add_child(UI.btn("Save and return to title", func():
		G.save()
		desk.to_title(), "secondary"))
	v.add_child(UI.lbl("Your progress saves automatically after every action.", UI.TINY, UI.INK2))
	return v

## Testing only: try the ad schedule that the paid unlock (or the web build) uses.
func _ad_schedule() -> Control:
	var h := UI.hbox(10)
	h.add_child(UI.lbl("Ads (test)", UI.SMALL, UI.INK, "bold"))
	for opt in [["Default", ""], ["All day", "all_day"], ["After 5", "after_hours"]]:
		var b := UI.btn(opt[0], func():
			G.settings.ad_schedule = opt[1]
			G.save_settings()
			render(), "primary" if String(G.settings.get("ad_schedule", "")) == opt[1] else "secondary", UI.SMALL)
		b.custom_minimum_size = Vector2(110, 64)
		h.add_child(b)
	return h

func _slider(label: String, key: String) -> Control:
	var h := UI.hbox(14)
	var l := UI.lbl(label, UI.SMALL, UI.INK, "bold", false)
	l.custom_minimum_size.x = 220
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 1
	s.step = 0.05
	s.value = float(G.settings.get(key, 0.7))
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size.y = 56
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(func(val):
		G.settings[key] = val
		Sfx.update_volume())
	s.drag_ended.connect(func(_c):
		G.save_settings()
		Sfx.play("tap"))
	h.add_child(s)
	return h

func _dur(m: int) -> String:
	return "%dh %02dm" % [m / 60, m % 60]

func _confirm_clockout() -> void:
	var open := G.open_cases().size()
	desk.confirm("Clock out now?", "You still have %d open case%s. Unfinished cases carry over, but deadlines don't wait." % [open, "" if open == 1 else "s"], "Clock out", func(): G.clock_out())
