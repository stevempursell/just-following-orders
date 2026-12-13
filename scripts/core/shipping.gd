class_name Shipping
extends RefCounted
## Fulfillment rules. Each retailer defines shipping options in data/retailers.json.
## quote() returns a Dictionary:
##   available: bool, reason: String, price: float,
##   earliest: int, latest: int (absolute minutes), actual: int

static func option_price(opt: Dictionary, subtotal: float) -> float:
	var p := float(opt.get("price", 0.0))
	if opt.has("free_over") and subtotal >= float(opt["free_over"]):
		return 0.0
	return p

static func quote(opt: Dictionary, order_t: int, seed_key: String = "", subtotal: float = 0.0) -> Dictionary:
	var day := Cal.day_of(order_t)
	var minute := Cal.minute_of(order_t)
	var r := {"available": true, "reason": "", "price": option_price(opt, subtotal), "earliest": 0, "latest": 0, "actual": 0}
	var arrive := int(opt.get("arrive_by", 20 * 60))
	match String(opt.get("type", "biz")):
		"biz":
			var cutoff := int(opt.get("cutoff", 24 * 60))
			var ship_day := day
			if not Cal.is_business_day(day) or minute >= cutoff:
				ship_day = Cal.next_business_day(day)
			var d := Cal.add_business_days(ship_day, int(opt.get("days", 3)))
			r.earliest = Cal.abs_time(d, arrive)
			r.latest = r.earliest
		"same_day":
			var cutoff := int(opt.get("cutoff", 14 * 60))
			if not Cal.is_business_day(day) or minute >= cutoff:
				r.available = false
				r.reason = "Order by %s for same-day delivery" % Cal.fmt_clock(cutoff)
			r.earliest = Cal.abs_time(day, arrive)
			r.latest = r.earliest
		"dispatch":
			var cutoff := int(opt.get("cutoff", 12 * 60))
			var wds: Array[int] = []
			for w in opt.get("dispatch_weekdays", [1, 4]):
				wds.append(int(w))
			var d := day
			if not (Cal.weekday(d) in wds and minute < cutoff):
				d += 1
				while not (Cal.weekday(d) in wds):
					d += 1
			var e := Cal.add_business_days(d, int(opt.get("transit_min", 2)))
			var l := Cal.add_business_days(d, int(opt.get("transit_max", 5)))
			r.earliest = Cal.abs_time(e, arrive)
			r.latest = Cal.abs_time(l, arrive)
			r["dispatch_day"] = d
		"courier":
			var open := int(opt.get("open", 8 * 60))
			var close := int(opt.get("close", 16 * 60))
			if not Cal.is_business_day(day) or minute < open or minute >= close:
				r.available = false
				r.reason = "Will-call desk open %s to %s, weekdays" % [Cal.fmt_clock(open), Cal.fmt_clock(close)]
			r.earliest = order_t + int(opt.get("minutes", 90))
			r.latest = r.earliest
		"instant":
			r.earliest = order_t + int(opt.get("minutes", 5))
			r.latest = r.earliest
		_:
			r.available = false
			r.reason = "Unknown shipping type"
	r.actual = pick_actual(r.earliest, r.latest, seed_key)
	return r

## Deterministic pick inside a delivery window (whole days), so a given order
## always resolves the same way and saves/tests are reproducible.
static func pick_actual(earliest: int, latest: int, seed_key: String) -> int:
	if latest <= earliest:
		return earliest
	var ed := Cal.day_of(earliest)
	var ld := Cal.day_of(latest)
	var days: Array[int] = []
	var d := ed
	while d <= ld:
		if Cal.is_business_day(d):
			days.append(d)
		d += 1
	if days.is_empty():
		return earliest
	var h := absi(hash(seed_key))
	return Cal.abs_time(days[h % days.size()], Cal.minute_of(earliest))

static func window_label(q: Dictionary, now: int) -> String:
	if q.earliest == q.latest:
		return Cal.fmt_eta(q.earliest, now)
	return "%s – %s" % [Cal.fmt_day(Cal.day_of(q.earliest)), Cal.fmt_day(Cal.day_of(q.latest))]
