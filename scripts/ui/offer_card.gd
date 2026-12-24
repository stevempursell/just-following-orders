class_name OfferCard
extends RefCounted
## The three answers to a rewarded offer, always the same size: watch, pay, no.

static func buttons(o: Dictionary) -> Control:
	var h := UI.hbox(10)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var oid := String(o.oid)
	var price := float(Ads.offer_def(o).price)
	var acts := [["Watch ad", func(): Ads.watch_offer(oid)]]
	if price > 0.0:
		acts.append(["Pay " + UI.money(price).trim_suffix(".00"), func(): Ads.pay_offer(oid)])
	acts.append(["No thanks", func(): Ads.decline_offer(oid)])
	for a in acts:
		var b := UI.btn(a[0], a[1], "secondary", UI.SMALL)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = 1.0
		b.clip_text = true
		h.add_child(b)
	return h

## What came of it, once it's answered.
static func outcome(o: Dictionary) -> String:
	if o.status in ["watched", "paid"]:
		return Ads.text(o, "done")
	return Ads.status_line(o)
