extends Control
## Full-screen narrative moments: the opening, day cards and the end-of-week recap.

const DAY_LINES := [
	"First day. The coffee machine has a laminated sign: PROVISION PROVIDES. It does not provide coffee.",
	"The chair at Desk 4 leans slightly left. It was adjusted for someone else, and nobody has adjusted it back.",
	"Someone has left a pastry on your desk with a sticky note: BIG DAY! — D. The pastry is still warm. Nobody saw who brought it.",
	"The pastry is gone. The sticky note is still there. Someone has added, underneath, in different handwriting: IT IS.",
	"Friday. Desk 5 has been cleaned overnight. Nobody sits at Desk 5. The chair has been adjusted.",
	"Monday. Your chair has been turned to face the desk. It wasn't like that on Friday. You don't think it was like that on Friday.",
	"There's a new laminated sign in the kitchen: THE KETTLE KNOWS. Below it there's a smaller one: Please descale the kettle.",
	"The carpet's been cleaned. It's a slightly different color where your feet go, already.",
	"Someone has watered the plastic plant by the lift. It's grown.",
	"Friday again. The lights come on one row at a time as you walk in, and the last one's yours.",
	"There's tinsel on the monitors, all cut to the same length. Yours has a tag: PROPERTY OF DESK 4.",
	"The coffee machine's working. Everyone's standing round it, looking at it. Nobody wants to be first.",
	"Somebody has left a card on every desk. They're all signed, 'From all of us.' You recognise your own handwriting.",
	"Christmas Eve. The radio in the corridor's playing one carol. It's been the same one since Monday.",
	"Christmas Day. The car park's full.",
	"Monday, probably. The tinsel's gone. There's no sign it was ever there, apart from in your hair.",
	"Desk 6 has a lamp now. It's switched on. It's pointing at you.",
	"The clock over the door has stopped at five to nine. Everybody seems to be on time.",
	"New Year's Eve. There's a countdown on the big screen in the lobby. It doesn't say what it's counting down to. There are nine hours left.",
	"New Year's Day. The countdown got to zero, and then it started again.",
]

const WEEK_NAMES := ["one", "two", "three", "four", "five"]

const INTRO := [
	"Congratulations.",
	"Your application to Provision Services has been accepted.",
	"Provision is a concierge purchasing firm. Clients tell us what they need. We provide it. Discreetly, on time, and within budget.",
	"You will not need to meet the clients. You will not need to know why.",
	"You will be issued a company tablet, a desk, and an associate number.",
	"Your number is 0417.\n\nEmployee ID\n{employee_id}\n\nIt has never been anyone else's. It will always be yours.",
	"Please arrive at 9:00 AM. Please leave at 5:00 PM.\nPlease do not be here after five.",
]

var desk: Node
var on_done: Callable
var _cards: Array = []
var _i := 0
var _week := 0 # which week a recap covers
var _holder: VBoxContainer
var _bg: ColorRect

func _base(color: Color) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = ColorRect.new()
	_bg.color = color
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_holder = UI.vbox(22)
	var m := UI.margin(_holder, 48, 120, 48, 80)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(m)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4)

func _clear() -> void:
	for c in _holder.get_children():
		c.queue_free()

func _fade_in(c: Control, delay: float = 0.0) -> void:
	c.modulate.a = 0.0
	var tw := c.create_tween()
	if delay > 0:
		tw.tween_interval(delay)
	tw.tween_property(c, "modulate:a", 1.0, 0.5)

# ---------------------------------------------------------------- intro

func setup_intro(done: Callable) -> void:
	on_done = done
	_base(UI.NIGHT)
	_intro_step()

func _intro_step() -> void:
	_clear()
	if _i >= INTRO.size():
		on_done.call()
		return
	_holder.add_child(UI.spacer(0, true))
	_holder.add_child(UI.lbl("PROVISION SERVICES  ·  OFFER OF EMPLOYMENT", UI.TINY, Color(1, 1, 1, 0.4), "mono"))
	var l := UI.lbl(G.fill(INTRO[_i]), UI.H2 if _i != 5 else UI.H1, Color("#F3EEE3"), "mono" if _i != 5 else "display")
	_holder.add_child(l)
	_type_in(l)
	_holder.add_child(UI.spacer(0, true))
	var h := UI.hbox(12)
	var skip := UI.btn("Skip", func():
		_i = INTRO.size()
		_intro_step(), "custom", UI.SMALL, [Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.6)])
	h.add_child(skip)
	h.add_child(UI.spacer())
	var nxt := UI.btn("Continue" if _i < INTRO.size() - 1 else "Accept", func():
		_i += 1
		Sfx.play("type")
		_intro_step(), "custom", UI.BODY, [Color("#F3EEE3"), UI.NIGHT])
	h.add_child(nxt)
	_holder.add_child(h)

## Back one card. False on the first one.
func intro_back() -> bool:
	if _i <= 0:
		return false
	_i -= 1
	_intro_step()
	return true

func _type_in(l: Label) -> void:
	if G.settings.get("reduce_motion", false):
		return
	l.visible_ratio = 0.0
	var tw := l.create_tween()
	tw.tween_property(l, "visible_ratio", 1.0, clampf(l.text.length() * 0.025, 0.4, 2.0))

# ---------------------------------------------------------------- day card

func setup_day_card(d: Node) -> void:
	desk = d
	_base(UI.NIGHT)
	var day := int(G.state.day)
	_holder.add_child(UI.spacer(0, true))
	var dl := UI.lbl(Cal.WEEKDAYS_LONG[Cal.weekday(day)].to_upper(), 96, Color("#F3EEE3"), "display", false)
	_holder.add_child(dl)
	_fade_in(dl)
	var date := UI.lbl("%s  ·  9:00 AM  ·  DAY %d" % [Cal.fmt_date(day).to_upper(), day + 1], UI.BODY, UI.MUSTARD, "mono_bold")
	_holder.add_child(date)
	_fade_in(date, 0.3)
	var line := UI.lbl(DAY_LINES[mini(Cal.week_of(day) * 5 + mini(Cal.weekday(day), 4), DAY_LINES.size() - 1)], UI.BODY, Color(1, 1, 1, 0.75))
	_holder.add_child(line)
	_fade_in(line, 0.8)
	var n_cases := G.open_cases().size()
	var mail := G.unread_count()
	var s := UI.lbl("%d unread message%s  ·  %d open case%s" % [mail, "" if mail == 1 else "s", n_cases, "" if n_cases == 1 else "s"], UI.SMALL, Color(1, 1, 1, 0.5), "medium")
	_holder.add_child(s)
	_fade_in(s, 1.2)
	_holder.add_child(UI.spacer(0, true))
	var b := UI.btn("Clock in", func():
		Sfx.play("thud")
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.3)
		tw.tween_callback(queue_free), "custom", UI.BODY, [UI.MUSTARD, UI.NIGHT])
	_holder.add_child(b)
	_fade_in(b, 1.4)

# ---------------------------------------------------------------- ending

func setup_ending(d: Node) -> void:
	desk = d
	_base(Color("#0E1220"))
	# No story ending: consequences land in the mail and the Ledger. Here we just
	# recap the last week and stop where the content does.
	_week = Cal.week_of(int(G.state.day))
	_cards = [{"kind": "recap"}]
	_show_card()

## The same recap between weeks, with a way on to Monday.
func setup_week_recap(d: Node, week: int) -> void:
	desk = d
	_week = week
	_base(Color("#0E1220"))
	_build_recap()
	_holder.add_child(UI.btn("On to week %s" % WEEK_NAMES[week + 1], func():
		Sfx.play("thud")
		queue_free(), "custom", UI.BODY, [UI.MUSTARD, UI.NIGHT]))

func _show_card() -> void:
	_clear()
	if _i >= _cards.size():
		return
	var c: Dictionary = _cards[_i]
	if String(c.kind) != "recap":
		_holder.add_child(UI.spacer(0, true))
	match String(c.kind):
		"news":
			Sfx.play("news")
			var p := UI.panel(UI.tint(Color("#F3EEE3")), 4, 30)
			var v := UI.vbox(12)
			v.add_child(UI.lbl(c.title, UI.TINY, UI.INK2, "bold"))
			v.add_child(UI.sep(UI.INK))
			var parts: PackedStringArray = String(c.body).split("\n\n", false, 1)
			v.add_child(UI.lbl(parts[0], UI.H2, UI.INK, "serif"))
			if parts.size() > 1:
				v.add_child(UI.lbl(parts[1], UI.BODY, UI.INK))
			p.add_child(v)
			_holder.add_child(p)
			_fade_in(p)
		"email", "note":
			Sfx.play("mail")
			var cont: bool = c.get("from", "") == "continuity"
			var note: bool = c.kind == "note"
			var bg := UI.NIGHT if cont else (UI.tint(Color("#F7F0DC")) if note else UI.PANEL)
			var fg := Color("#EDEAE2") if cont else UI.INK
			var font := "mono" if cont else ("type" if note else "regular")
			var p := UI.panel(bg, 18, 30, Color("#FF8A7E") if cont else UI.LINE, 2)
			var v := UI.vbox(14)
			var h := UI.hbox(14)
			h.add_child(W.avatar(c.from, 56))
			var hv := UI.vbox(0)
			hv.add_child(UI.lbl(Data.customer(c.from).name, UI.SMALL, fg, "bold"))
			hv.add_child(UI.lbl(c.title, UI.SMALL, Color(fg, 0.7), font))
			h.add_child(hv)
			v.add_child(h)
			v.add_child(UI.rich(UI.esc(G.fill(String(c.body))), UI.BODY, fg, font))
			p.add_child(v)
			_holder.add_child(p)
			_fade_in(p)
		"epilogue":
			Sfx.play("thud")
			var t := UI.lbl(String(c.title).to_upper(), UI.H1, UI.MUSTARD, "display")
			_holder.add_child(t)
			_fade_in(t)
			var b := UI.lbl(c.body, UI.H2, Color("#F3EEE3"), "medium")
			_holder.add_child(b)
			_fade_in(b, 0.6)
		"recap":
			_build_recap()
	if String(c.kind) != "recap":
		_holder.add_child(UI.spacer(0, true))
		var nb := UI.btn("Continue", func():
			_i += 1
			_show_card(), "custom", UI.BODY, [Color("#F3EEE3"), UI.NIGHT])
		_holder.add_child(nb)

func _build_recap() -> void:
	var t := UI.lbl("END OF WEEK " + String(WEEK_NAMES[_week]).to_upper(), UI.H1, Color("#F3EEE3"), "display")
	_holder.add_child(t)
	_holder.add_child(UI.lbl("Just Following Orders  ·  %s – %s" % [Cal.fmt_day(_week * 7), Cal.fmt_day(_week * 7 + 4)], UI.SMALL, Color(1, 1, 1, 0.5), "mono"))
	var p := UI.panel(Color(1, 1, 1, 0.06), 16, 24)
	var v := UI.vbox(10)
	v.add_child(UI.lbl("WHAT YOU DID", UI.TINY, UI.MUSTARD, "black"))
	var mine: Array = G.state.cases.keys().filter(func(id): return Cal.week_of(int(G.case_def(id).arrive.day)) == _week)
	mine.sort_custom(func(a, b): return int(G.state.cases[a].t) < int(G.state.cases[b].t))
	for cid in mine:
		var c := G.case_def(cid)
		var ci := G.case_inst(cid)
		var what := ""
		match String(ci.state):
			"ordered", "closed":
				var pid: String = G.state.flags.get(cid + ".pid", "")
				what = Data.product(pid).get("name", "an order") if pid != "" else "an order that didn't fit"
				if pid == "":
					var pids: Array = G.state.flags.get(cid + ".pids", [])
					if not pids.is_empty():
						what = Data.product(pids[0]).name
			"declined": what = "Declined"
			"reported": what = "Forwarded to Delia"
			"expired": what = "Nothing arrived"
			_: what = "Unfinished"
		if what.length() > 60:
			what = what.substr(0, 58) + "…"
		if G.state.flags.has(cid + ".rated"):
			what = UI.stars_text(float(G.state.flags[cid + ".rated"])) + "  " + what
		var row := UI.vbox(0)
		row.add_child(UI.lbl(c.title + " · " + Data.customer(c.customer).name, UI.SMALL, Color("#F3EEE3"), "bold"))
		row.add_child(UI.lbl(what, UI.SMALL, Color(1, 1, 1, 0.65)))
		v.add_child(row)
	v.add_child(UI.sep())
	var w: Dictionary = G.state.wallet
	var moved := float(w.start_debt) - float(w.debt)
	v.add_child(UI.lbl("YOU STILL OWE PROVISION " + UI.money(float(w.debt)), UI.SMALL, UI.MUSTARD, "black"))
	v.add_child(UI.lbl("Unspent PAY: %s  ·  Things at Desk 4: %d" % [UI.money(G.cash()), G.desk_items().size()], UI.SMALL, Color(1, 1, 1, 0.65)))
	var paid := ("By the time the last parcel landed, you'd paid down %s." % UI.money(moved)) if moved >= 0 else ("By the time the last parcel landed, your balance had grown by %s." % UI.money(-moved))
	v.add_child(UI.lbl(paid, UI.SMALL, Color(1, 1, 1, 0.65)))
	p.add_child(v)
	# A full week is twenty-odd clients: let the list scroll.
	var sc := UI.scroll(p)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_holder.add_child(sc)
	if G.state.phase != "ending":
		return
	var tease := UI.lbl("That's your first four weeks. Desk 4 will still be here on Monday at 9:00 AM.\nSo will whatever Continuity has planned.", UI.SMALL, Color(1, 1, 1, 0.6), "medium")
	_holder.add_child(tease)
	var h := UI.hbox(12)
	var a := UI.btn("Title screen", func(): desk.to_title(), "custom", UI.BODY, [Color(1, 1, 1, 0.1), Color("#F3EEE3")])
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := UI.btn("Play again", func():
		G.delete_save()
		G.new_game()
		get_tree().reload_current_scene(), "custom", UI.BODY, [Color("#F3EEE3"), UI.NIGHT])
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(a)
	h.add_child(b)
	_holder.add_child(h)
	var site := UI.btn("KnotTheory Games  ·  knottheory.games", func(): OS.shell_open("https://knottheory.games"), "custom", UI.SMALL, [Color(0, 0, 0, 0), Color(1, 1, 1, 0.6)])
	_holder.add_child(site)
