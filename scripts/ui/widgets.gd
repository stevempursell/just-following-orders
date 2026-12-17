class_name W
extends RefCounted
## Composite widgets shared by several apps.

static func avatar(who: String, sz: int = 64) -> PanelContainer:
	var c := Data.customer(who)
	var p := PanelContainer.new()
	var b := UI.box(Color(c.get("color", "#777777")), sz / 2)
	p.add_theme_stylebox_override("panel", b)
	p.custom_minimum_size = Vector2(sz, sz)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var name_: String = c.get("name", "?")
	var initials := ""
	for part in name_.replace(".", "").split(" ", false):
		if part[0] >= "A" and part[0] <= "Z" or (part[0] >= "0" and part[0] <= "9"):
			initials += part[0]
	if who == "continuity":
		initials = "C"
	initials = initials.substr(0, 2)
	var l := UI.lbl(initials, int(sz * 0.36), Color.WHITE, "black", false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func due_text(cid: String) -> String:
	var dl := G.case_deadline(cid)
	var c := G.case_def(cid)
	var t := "Due " + Cal.fmt_eta(dl, G.now()).replace(" by ", " ")
	if c.has("not_before"):
		var nb: Dictionary = c.not_before
		t = "Arrive %s %s–%s" % [Cal.fmt_day(int(nb.day)), Cal.fmt_clock(int(nb.minute)).replace(":00", ""), Cal.fmt_clock(int(c.deadline.minute)).replace(":00", "")]
	return t

static func status_chip(state: String) -> PanelContainer:
	match state:
		"new": return UI.chip("NEW", UI.CORAL)
		"open": return UI.chip("OPEN", UI.with_alpha(UI.INK, 0.1), UI.INK)
		"ordered": return UI.chip("ORDERED", UI.with_alpha(UI.TEAL, 0.15), UI.TEAL_DARK)
		"declined": return UI.chip("DECLINED", UI.with_alpha(UI.INK2, 0.15), UI.INK2)
		"expired": return UI.chip("EXPIRED", UI.with_alpha(UI.CORAL, 0.15), UI.CORAL)
		"reported": return UI.chip("FORWARDED", UI.with_alpha(UI.INK2, 0.15), UI.INK2)
	return UI.chip(state.to_upper(), UI.LINE, UI.INK)

## Case chip that tells "still on the way" apart from "landed and rated".
static func case_chip(cid: String) -> PanelContainer:
	match G.case_phase(cid):
		"awaiting":
			var d := G.case_delivery(cid)
			var t := "AWAITING DELIVERY"
			if int(d.total) > 1:
				t += " · %d/%d IN" % [d.delivered, d.total]
			return UI.chip(t, UI.with_alpha(UI.MUSTARD, 0.35), UI.INK)
		"delivered":
			return UI.chip("DELIVERED", UI.GREEN)
	return status_chip(String(G.case_inst(cid).get("state", "")))

## Chip for one order's shipping status.
static func order_chip(o: Dictionary) -> PanelContainer:
	match String(o.status):
		"delivered": return UI.chip("DELIVERED", UI.GREEN)
		"shipped": return UI.chip("IN TRANSIT", Color("#2F8FCE"))
	return UI.chip("PROCESSING", UI.with_alpha(UI.INK, 0.12), UI.INK)

## When an order lands (or landed), in the shortest honest form.
static func order_when(o: Dictionary) -> String:
	if o.status == "delivered":
		return "Delivered " + Cal.fmt_abs(int(o.deliver_at))
	if o.earliest == o.latest:
		return "Arrives " + Cal.fmt_abs(int(o.deliver_at))
	return "Window %s – %s" % [Cal.fmt_day(Cal.day_of(int(o.earliest))), Cal.fmt_day(Cal.day_of(int(o.latest)))]

## The compact "working on" strip shown in Browser and Cart.
static func case_strip(cid: String, on_tap: Callable) -> Control:
	var c := G.case_def(cid)
	var v := UI.vbox(4)
	var top := UI.hbox(8)
	top.add_child(UI.lbl("WORKING ON", UI.TINY, Color(1, 1, 1, 0.6), "bold", false))
	top.add_child(UI.lbl(c.title, UI.SMALL, Color.WHITE, "bold", false))
	top.add_child(UI.spacer())
	top.add_child(UI.lbl("%s · %s" % [UI.money(float(c.budget)), due_text(cid)], UI.TINY, Color(1, 1, 1, 0.85), "medium", false))
	v.add_child(top)
	var notes := " · ".join(PackedStringArray(c.get("notes", [])))
	if G.case_inst(cid).get("read", false):
		v.add_child(UI.lbl(notes, UI.TINY, Color(1, 1, 1, 0.8)))
	return UI.tappable(v, on_tap, UI.SLAB, Color.TRANSPARENT, 0, 14)

static func stepper(value: int, minv: int, on_change: Callable) -> HBoxContainer:
	var h := UI.hbox(6)
	var minus := UI.btn("−", func(): on_change.call(value - 1), "secondary", UI.H2)
	minus.custom_minimum_size = Vector2(64, 64)
	minus.disabled = value <= minv and minv > 1
	var plus := UI.btn("+", func(): on_change.call(value + 1), "secondary", UI.H2)
	plus.custom_minimum_size = Vector2(64, 64)
	var l := UI.lbl(str(value), UI.H2, UI.INK, "bold", false)
	l.custom_minimum_size = Vector2(56, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(minus)
	h.add_child(l)
	h.add_child(plus)
	return h

static func kv(k: String, v: String, vcolor: Color = UI.INK, kind: String = "medium") -> HBoxContainer:
	var h := UI.hbox(12)
	var a := UI.lbl(k, UI.SMALL, UI.INK2, "regular", false)
	a.custom_minimum_size.x = 200
	h.add_child(a)
	var b := UI.lbl(v, UI.SMALL, vcolor, kind)
	h.add_child(b)
	return h
