extends Node
## Adverts and rewarded offers. All of them are fake and in-universe for now.
##
## The game asks for a video with watch(); a provider plays it and reports
## whether it finished. A real network would be another provider with the same
## play() method. Offer and perk state lives in G.state.ads, so it saves.

signal granted(placement: String)
signal dismissed(placement: String)
signal unavailable(placement: String)

const PERK_KEYS := ["overtime", "interest", "commission", "locker", "second_chance", "coupon_bargain", "coupon_whaat"]

var host: Node # the desk; videos play on its overlay
var provider: Object = FakeAds.new()
var _playing := false

# ---------------------------------------------------------------- schedule

## False when ads are kept outside the in-game working day. The paid unlock
## will switch this on; until then it's the platform rule in ads.json.
func daytime() -> bool:
	match String(G.settings.get("ad_schedule", "")): # test override, see Me > Settings
		"all_day": return true
		"after_hours": return false
	for f in cfg("schedule").get("after_hours_on", []):
		if OS.has_feature(f):
			return false
	return true

func cfg(key: String) -> Dictionary:
	return Data.ads.get(key, {})

func brand(id: String) -> Dictionary:
	return cfg("brands").get(id, {})

## Today's pick from a list: steady all day, different tomorrow.
func pick(list: Array, salt: int = 0) -> Variant:
	return list[(int(G.state.day) + salt) % list.size()]

func st() -> Dictionary:
	if not G.state.has("ads"):
		G.state["ads"] = {}
	var s: Dictionary = G.state.ads
	for k in ["offers", "perks", "hints", "seen"]:
		if not s.has(k):
			s[k] = [] if k == "offers" else {}
	return s

## True the first time it's asked about `key` on a given day.
func first_today(key: String) -> bool:
	var seen: Dictionary = st().seen
	if int(seen.get(key, -1)) == int(G.state.day):
		return false
	seen[key] = int(G.state.day)
	return true

func seen_today(key: String) -> bool:
	return int(st().seen.get(key, -1)) == int(G.state.day)

# ---------------------------------------------------------------- playing

## Play a video. on_done runs only if it was watched to the end. mode:
## "reward" (closing early earns nothing), "skip" or "forced" (no way out).
func watch(placement: String, brand_id: String, on_done: Callable = Callable(), mode: String = "reward") -> void:
	if _playing:
		return
	if provider == null or not provider.ready_for(self):
		unavailable.emit(placement)
		return
	_playing = true
	provider.play(self, brand_id, mode, func(finished: bool):
		_playing = false
		if finished:
			if on_done.is_valid():
				on_done.call()
			granted.emit(placement)
		else:
			dismissed.emit(placement))

# ---------------------------------------------------------------- offers

func offer_def(o: Dictionary) -> Dictionary:
	return cfg("offers").get(String(o.get("id", "")), {})

func offer(oid: String) -> Dictionary:
	for o in st().offers:
		if o.oid == oid:
			return o
	return {}

func offers_today() -> Array:
	return st().offers.filter(func(o): return int(o.day) == int(G.state.day))

## Called by G as time passes: maybe send one offer, at a natural break.
func tick(t: int) -> void:
	if not G.is_working() or not daytime():
		return
	var sch := cfg("schedule")
	var all: Array = st().offers
	var today := offers_today()
	# The evening review always keeps one of the day's offers.
	if today.size() >= int(sch.daily_cap) - 1 or today.any(func(o): return o.status == "open"):
		return
	if not all.is_empty() and t - int(all[-1].t) < int(sch.cooldown):
		return
	var m := int(G.state.minute)
	var moment := ""
	if Cal.weekday(int(G.state.day)) == 4 and m >= int(sch.relief_from) and not seen_today("m_friday") and _eligible("relief"):
		moment = "friday"
	elif m >= int(sch.lunch[0]) and m < int(sch.lunch[1]) and not seen_today("m_lunch"):
		moment = "lunch"
	elif m >= int(sch.morning_after) and m < int(sch.lunch[0]) and not seen_today("m_morning") and _delivered_since_yesterday(t):
		moment = "morning"
	if moment == "":
		return
	first_today("m_" + moment)
	var id := _choose(moment)
	if id == "":
		return
	var o := _new_offer(id, "chat", t)
	var d := offer_def(o)
	G.add_mail(d.from, text(o, "subject"), text(o, "body"), "offer", t, "offer_" + String(o.oid))

## The evening review's one offer, made the first time the review is shown.
func recap_offer() -> Dictionary:
	for o in offers_today():
		if o.where == "recap":
			return o
	if G.is_last_day() or offers_today().size() >= int(cfg("schedule").daily_cap):
		return {}
	var id := _choose("recap")
	return {} if id == "" else _new_offer(id, "recap", G.now())

func _new_offer(id: String, where: String, t: int) -> Dictionary:
	var all: Array = st().offers
	var o := {"oid": "a%d" % (all.size() + 1), "id": id, "day": int(G.state.day), "t": t, "where": where, "status": "open"}
	if id == "second_chance":
		o["deal"] = _missed_drop().id
	all.append(o)
	return o

func _delivered_since_yesterday(t: int) -> bool:
	var from := Cal.abs_time(int(G.state.day), 0) - 7 * 60
	return G.state.orders.any(func(o): return o.status == "delivered" and int(o.deliver_at) > from and int(o.deliver_at) <= t)

## An offer for this moment that would do something, and isn't the last one again.
func _choose(moment: String) -> String:
	var all: Array = st().offers
	var last_id := "" if all.is_empty() else String(all[-1].id)
	var ids: Array = []
	for id in cfg("offers"):
		if moment in cfg("offers")[id].moments and id != last_id and _eligible(id):
			ids.append(id)
	if "relief" in ids:
		return "relief"
	if ids.is_empty():
		return ""
	return pick(ids, all.size())

func _eligible(id: String) -> bool:
	match id:
		"interest":
			return perk("interest") == null and G.debt() > 0.0
		"locker":
			return perk("locker") == null and Cal.weekday(int(G.state.day)) < 4 and G.locker_used() >= 2
		"second_chance":
			return perk("second_chance") == null and not _missed_drop().is_empty() and not G.state.flags.get("credit.restricted", false)
		"relief":
			var need := G.pay_cfg("min_payment", 150) - float(G.state.wallet.get("paid_week", 0.0))
			var in_time: bool = Cal.weekday(int(G.state.day)) == 3 or (Cal.weekday(int(G.state.day)) == 4 and int(G.state.minute) < int(Data.balance.pay.min_due.minute))
			# Once a week.
			for o in st().offers:
				if o.id == "relief" and int(o.day) / 7 == int(G.state.day) / 7:
					return false
			return in_time and need > 0.0 and G.cash() < need and G.debt() > 0.0
	return perk(id) == null

## The latest collector drop that came and went without you.
func _missed_drop() -> Dictionary:
	var best := {}
	for d in Data.deals.get("deals", []):
		if d.kind == "collectible" and G.now() >= Cal.abs_time(int(d.day), int(d.end)) and not G.deal_bought(d.id):
			if best.is_empty() or Cal.abs_time(int(d.day), int(d.end)) > Cal.abs_time(int(best.day), int(best.end)):
				best = d
	return best

## An offer's subject, body, perk or done line, filled in.
func text(o: Dictionary, key: String) -> String:
	var d := offer_def(o)
	return _fill(String(d.get(key, "")), String(o.id), String(o.get("deal", "")))

func _fill(s: String, id: String, deal_id: String) -> String:
	var amount := float(cfg("offers")[id].amount)
	var shown := str(int(amount)) if id.begins_with("coupon") else UI.money(amount).trim_suffix(".00")
	var figure := ""
	if deal_id != "":
		figure = String(Data.product(G.deal(deal_id).pid).name).get_slice(": ", 1).get_slice(" (", 0)
	return s.replace("{amount}", shown).replace("{end}", Cal.fmt_clock(Cal.DAY_END + int(amount))).replace("{figure}", figure)

func status_line(o: Dictionary) -> String:
	return String(cfg("status").get(o.status, "")).replace("{price}", UI.money(float(offer_def(o).price)))

func watch_offer(oid: String) -> void:
	var o := offer(oid)
	if o.is_empty() or o.status != "open":
		return
	var brands: Array = offer_def(o).brands
	watch("offer." + String(o.id), brands[(int(o.day) + int(o.t)) % brands.size()], func(): _settle(o, "watched"))

func pay_offer(oid: String) -> void:
	var o := offer(oid)
	if o.is_empty() or o.status != "open" or float(offer_def(o).price) <= 0.0:
		return
	G.charge(text(o, "subject"), float(offer_def(o).price))
	_settle(o, "paid")

func decline_offer(oid: String) -> void:
	var o := offer(oid)
	if o.is_empty() or o.status != "open":
		return
	o.status = "declined"
	G.commit()

func _settle(o: Dictionary, how: String) -> void:
	if o.status != "open":
		return
	o.status = how
	_grant(o)
	G.commit()

# ---------------------------------------------------------------- perks

## The stored value of an active perk, or null.
func perk(id: String) -> Variant:
	var p: Dictionary = st().perks
	if not p.has(id):
		return null
	match id:
		"overtime", "interest", "second_chance": # today only
			return p[id] if int(p[id].day) == int(G.state.day) else null
		"locker": # this week
			return p[id] if int(p[id].day) / 7 == int(G.state.day) / 7 else null
	return p[id]

func _grant(o: Dictionary) -> void:
	var d := offer_def(o)
	if o.id == "relief":
		G.credit_payment(float(d.amount), "HR Wellness contribution")
		return
	var v := {"day": int(G.state.day), "amount": float(d.amount)}
	if o.has("deal"):
		v["deal"] = o.deal
	st().perks[o.id] = v

func use_up(id: String) -> void:
	st().perks.erase(id)

func perk_lines() -> Array:
	var out: Array = []
	for id in PERK_KEYS:
		var p = perk(id)
		if p != null:
			out.append(_fill(String(cfg("offers")[id].perk), id, String(p.get("deal", ""))))
	return out

## Share off at a vendor's next order (0.1 = 10%), or 0.
func coupon(rid: String) -> float:
	var p = perk("coupon_" + rid) if ("coupon_" + rid) in PERK_KEYS else null
	return 0.0 if p == null else float(p.amount) / 100.0

func end_day() -> void:
	for o in st().offers:
		if o.where == "chat" and o.status == "open":
			o.status = "lapsed"

func start_day() -> void:
	for o in st().offers:
		if o.status == "open":
			o.status = "lapsed"

# ---------------------------------------------------------------- WHAAT? early access

func deal_unlocked(d: Dictionary) -> bool:
	return st().seen.has("deal_" + String(d.id))

func watch_deal(d: Dictionary) -> void:
	watch("deal", "whaat", func():
		st().seen["deal_" + String(d.id)] = int(G.state.day)
		G.commit())

# ---------------------------------------------------------------- Tacky's hint

## "seen" (asked before, free to repeat), "free", "ad" or "" (not today).
func hint_mode(cid: String) -> String:
	if st().hints.has(cid):
		return "seen"
	if not seen_today("hint_free"):
		return "free"
	if daytime() and not seen_today("hint_ad"):
		return "ad"
	return ""

## on_hint gets the text. One free hint a day, then one more for a video.
func ask_hint(cid: String, on_hint: Callable) -> void:
	var mode := hint_mode(cid)
	if mode == "seen":
		on_hint.call(String(st().hints[cid]))
		return
	if mode == "":
		return
	var h := hint_for(cid)
	if h.kind == "none": # nothing to give, so nothing is used up
		on_hint.call(h.text)
		return
	var give := func():
		first_today("hint_" + mode)
		if h.kind == "shop":
			st().hints[cid] = h.text
		G.commit()
		on_hint.call(h.text)
	if mode == "free":
		give.call()
	else:
		watch("hint", pick(["standwell", "gristle", "turbotel"]), give)

## Points at the department that holds the best answer you can still afford,
## never at the product.
func hint_for(cid: String) -> Dictionary:
	var lines := cfg("tacky")
	var c := G.case_def(cid)
	var left := float(c.budget)
	var have: Array = []
	for o in G.case_orders(cid):
		left -= float(o.total)
		for it in o.items:
			have.append(it.pid)
	var best := {}
	for slot in c.slots:
		var fits: Dictionary = slot.fits
		if have.any(func(pid): return fits.has(pid)):
			continue
		if G.locker_items().any(func(e): return int(fits.get(e.pid, [0])[0]) == 5):
			return {"kind": "locker", "text": lines.locker}
		for pid in fits:
			var p := Data.product(pid)
			if int(fits[pid][0]) < 4 or not (p.retailer in Data.retailer_order):
				continue
			var qty := maxi(ceili(float(slot.get("need", 1)) / float(p.get("units", 1))), int(p.get("moq", 1)))
			var sub := float(p.price) * qty
			for in_time in [true, false]:
				var ship := _cheapest_ship(p, sub, G.case_deadline(cid), in_time)
				if ship < 0.0 or sub + ship > left + 0.005:
					continue
				# On time beats stars, stars beat price.
				var rank := (1000.0 if in_time else 0.0) + int(fits[pid][0]) * 100.0 - (sub + ship) * 0.01
				if best.is_empty() or rank > best.rank:
					best = {"rank": rank, "p": p, "in_time": in_time}
				break
		if not best.is_empty():
			break
	if best.is_empty():
		return {"kind": "none", "text": lines.none}
	var tip := String(lines.shop if best.in_time else lines.later)
	return {"kind": "shop", "text": tip.replace("{category}", best.p.category).replace("{vendor}", Data.retailers[best.p.retailer].name)}

func _cheapest_ship(p: Dictionary, sub: float, deadline: int, in_time: bool) -> float:
	var best := -1.0
	for sid in Data.ship_options_for(p.id):
		var q := Shipping.quote(Data.ship_option(p.retailer, sid), G.now(), "preview", sub)
		if in_time and (not q.available or int(q.latest) > deadline):
			continue
		if best < 0.0 or float(q.price) < best:
			best = float(q.price)
	return best
