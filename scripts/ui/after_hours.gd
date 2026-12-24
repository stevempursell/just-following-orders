class_name AfterHours
extends VBoxContainer
## The end of the evening review: one advert, and one rewarded offer if the
## day still has room for it. Ads stay here whatever the schedule says.

var _offer: Dictionary

static func build() -> AfterHours:
	var a := AfterHours.new()
	a.add_theme_constant_override("separation", 14)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a._offer = Ads.recap_offer()
	G.commit() # keep the offer if the app closes here
	a._fill()
	G.changed.connect(a._fill)
	return a

func _fill() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_child(UI.lbl("AFTER HOURS", UI.TINY, UI.INK2, "black"))
	if not _offer.is_empty():
		var p := UI.panel(UI.PANEL, 18, 22, UI.LINE, 2)
		var v := UI.vbox(12)
		var who := String(Ads.offer_def(_offer).from)
		var h := UI.hbox(12)
		h.add_child(W.avatar(who, 52))
		var hv := UI.vbox(0)
		hv.add_child(UI.lbl(Data.customer(who).name, UI.TINY, UI.INK2, "bold"))
		hv.add_child(UI.lbl(Ads.text(_offer, "subject"), UI.SMALL, UI.INK, "bold"))
		h.add_child(hv)
		v.add_child(h)
		if _offer.status == "open":
			v.add_child(UI.lbl(Ads.text(_offer, "body"), UI.SMALL, UI.INK))
			v.add_child(OfferCard.buttons(_offer))
		else:
			v.add_child(UI.lbl(OfferCard.outcome(_offer), UI.SMALL, UI.INK))
			if _offer.status == "paid":
				v.add_child(UI.lbl("%s  Your PAY is now %s." % [Ads.status_line(_offer), UI.money(G.cash())], UI.TINY, UI.INK2))
		p.add_child(v)
		add_child(p)
	var b := Ads.brand(Ads.pick(Ads.cfg("sites").review))
	var fg := Color(b.fg)
	var ap := UI.panel(Color(b.bg), 18, 22)
	var av := UI.vbox(6)
	av.add_child(UI.lbl("SPONSORED", UI.TINY, Color(fg, 0.7), "bold"))
	av.add_child(UI.lbl(b.name, UI.H2, fg, b.font))
	av.add_child(UI.lbl(b.tile, UI.SMALL, fg, "medium"))
	ap.add_child(av)
	add_child(ap)
