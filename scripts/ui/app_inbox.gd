extends AppView
## Inbox: client mail, company memos, Continuity notices and recovered drafts.

func root_page() -> Dictionary:
	return {"title": "Inbox", "build": _build_list}

func _build_list() -> Control:
	var v := UI.vbox(12)
	var mails: Array = []
	for i in G.state.inbox.size():
		mails.append(i)
	mails.sort_custom(func(a, b): return G.state.inbox[a].t > G.state.inbox[b].t)
	if mails.is_empty():
		return empty_state("Nothing yet", "Mail arrives as the day goes on.")
	var last_day := -1
	for i in mails:
		var e: Dictionary = G.state.inbox[i]
		var d := Cal.day_of(int(e.t))
		if d != last_day:
			last_day = d
			v.add_child(section("Today" if d == G.state.day else Cal.fmt_day_long(d)))
		v.add_child(_row(i, e))
	return v

func _row(i: int, e: Dictionary) -> Control:
	var kind: String = e.kind
	var bg := UI.PANEL
	var fg := UI.INK
	var sub := UI.INK2
	var font := "bold"
	match kind:
		"continuity":
			bg = UI.NIGHT; fg = Color("#F4F1EA"); sub = Color("#FF8A7E")
		"note":
			bg = UI.tint(Color("#F7F0DC")); font = "type"
	var h := UI.hbox(16)
	h.add_child(W.avatar(e.from, 60))
	var v := UI.vbox(2)
	var top := UI.hbox(8)
	var who := UI.lbl(e.from_name, UI.SMALL, sub if kind == "continuity" else UI.INK2, "bold", false)
	top.add_child(who)
	top.add_child(UI.spacer())
	top.add_child(UI.lbl(Cal.fmt_clock(Cal.minute_of(int(e.t))), UI.TINY, sub, "regular", false))
	v.add_child(top)
	var subj := UI.lbl(e.subject, UI.BODY, fg, font if not e.read else ("type" if kind == "note" else "medium"))
	v.add_child(subj)
	var preview := String(e.body).replace("\n", " ")
	if preview.length() > 90:
		preview = preview.substr(0, 88) + "…"
	v.add_child(UI.lbl(preview, UI.SMALL, Color(fg, 0.65), "type" if kind == "note" else "regular"))
	h.add_child(v)
	if not e.read:
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", UI.box(UI.CORAL, 8))
		dot.custom_minimum_size = Vector2(16, 16)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
	return UI.tappable(h, func(): open_mail(i), bg, UI.LINE if kind != "continuity" else Color.TRANSPARENT, 18, 18)

func open_mail(i: int) -> void:
	G.mark_read(i)
	push({"title": "Message", "build": func(): return _build_mail(i)})

func _build_mail(i: int) -> Control:
	var e: Dictionary = G.state.inbox[i]
	var kind: String = e.kind
	var v := UI.vbox(18)
	var head := UI.hbox(16)
	head.add_child(W.avatar(e.from, 76))
	var hv := UI.vbox(2)
	hv.add_child(UI.lbl(e.from_name, UI.BODY, UI.INK, "bold"))
	hv.add_child(UI.lbl(Data.customer(e.from).get("role", ""), UI.SMALL, UI.INK2))
	hv.add_child(UI.lbl(Cal.fmt_abs(int(e.t)), UI.TINY, UI.INK2))
	head.add_child(hv)
	v.add_child(head)
	var bg := UI.PANEL
	var fg := UI.INK
	var font := "regular"
	match kind:
		"continuity":
			bg = UI.NIGHT; fg = Color("#EDEAE2"); font = "mono"
		"note":
			bg = UI.tint(Color("#F7F0DC")); font = "type"
	var p := UI.panel(bg, 18, 28, UI.LINE, 0 if kind == "continuity" else 2)
	var pv := UI.vbox(16)
	pv.add_child(UI.lbl(e.subject, UI.H2, fg, "type" if kind == "note" else ("mono_bold" if kind == "continuity" else "black")))
	pv.add_child(UI.rich(UI.esc(e.body), UI.BODY, fg, font))
	p.add_child(pv)
	v.add_child(p)
	# Jump to a related open case, if there is one.
	for cid in G.state.cases:
		var c := G.case_def(cid)
		if c.customer == e.from and G.case_inst(cid).state in ["new", "open", "ordered"]:
			var b := UI.btn("Open case: " + c.title, func(): desk.open_case(cid), "secondary")
			v.add_child(b)
			break
	return v
