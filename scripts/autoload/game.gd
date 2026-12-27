extends Node
## Game state, rules and persistence. UI calls into this; it never mutates
## state directly. Everything here is headless-testable.

signal changed
signal notify(kind: String, title: String, text: String)
signal time_spent(minutes: int, reason: String)
signal interrupt(data: Dictionary)
signal day_over

const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.json"
const EMPLOYEE_ID_PATH := "user://employee_id.txt"
const SAVE_VERSION := 1

var state: Dictionary = {}
var settings := {"sfx": 0.8, "music": 0.6, "text_scale": 1.0, "reduce_motion": false, "theme": "system", "tacky": true, "ad_schedule": ""}
var autosave := true
var save_path := SAVE_PATH
## The player's own ID. Kept outside the save, so a new game never changes it.
var employee_id := ""

func _ready() -> void:
	load_settings()
	employee_id = EmployeeId.load_or_create(EMPLOYEE_ID_PATH, save_path)
	apply_theme()
	get_tree().set_auto_accept_quit(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not state.is_empty():
			save()
		save_settings()
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not state.is_empty():
			save()

# ---------------------------------------------------------------- lifecycle

func new_game() -> void:
	state = {
		"version": SAVE_VERSION,
		"day": 0,
		"minute": Cal.DAY_START,
		"phase": "work", # work | eval | ending
		"flags": {},
		"cases": {},
		"inbox": [],
		"news": [],
		"orders": [],
		"cart": [],
		"seen": {"inspect": {}, "reviews": {}, "search": {}, "compare": {}},
		"fired": {}, # ids of emails/news/interrupts already delivered
		"daylog": {},
		"evals": [],
		"order_seq": 1040,
		"pending_interrupts": [],
		"intro_seen": false,
		"wallet": new_wallet(),
		"locker": [], # WHAAT? purchases: {lid, pid, deal, price, bought_at, arrive_at, status, cid}
		"desk": [], # Desk 4: {iid, pid, bought_at, arrive_at, status: transit|desk|confiscated}
	}
	state.flags["wallet.paid_week"] = 0
	process_events()
	_save_if()
	changed.emit()

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func save() -> bool:
	if state.is_empty():
		return false
	state["employee_id"] = employee_id # a spare copy, in case the ID file is lost
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(state))
	f.close()
	# Atomic-ish replace so a crash mid-write never corrupts the save.
	var dir := DirAccess.open(save_path.get_base_dir())
	if dir == null:
		return false
	if FileAccess.file_exists(save_path):
		dir.remove(save_path.get_file())
	return dir.rename(tmp.get_file(), save_path.get_file()) == OK

func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary) or int(d.get("version", 0)) != SAVE_VERSION:
		return false
	state = _fix_types(d)
	# A save that stopped where an older build's content ended picks up on Monday.
	if state.get("phase", "") == "ending" and not is_last_day():
		state.phase = "eval"
		state.erase("ending")
		next_day()
	changed.emit()
	return true

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

## Associate pay: a debt you start with, paid down by per-case commission and
## whatever budget you didn't spend. Everything settles when the client's
## rating arrives (on delivery), never at checkout.
func new_wallet() -> Dictionary:
	var pay: Dictionary = Data.balance.get("pay", {})
	var debt := float(pay.get("start_debt", 4800))
	return {"debt": debt, "start_debt": debt, "cash": 0.0, "paid_week": 0.0, "ledger": [
		{"t": Cal.abs_time(0, Cal.DAY_START), "label": "Onboarding advance (training, headset, chair)", "amount": -float(pay.get("onboarding", 1950)), "cid": "", "kind": "opening"},
		{"t": Cal.abs_time(0, Cal.DAY_START), "label": "Balance transferred from Desk 4 (Associate 0416)", "amount": -(debt - float(pay.get("onboarding", 1950))), "cid": "", "kind": "opening"},
	]}

## JSON turns every number into float; restore ints where the code expects them.
func _fix_types(d: Dictionary) -> Dictionary:
	if not d.has("wallet"):
		d["wallet"] = new_wallet() # saves from before pay existed
	for e in d.wallet.ledger:
		e.t = int(e.t)
	for k in ["day", "minute", "order_seq"]:
		d[k] = int(d[k])
	for o in d.orders:
		for k in ["placed_at", "deliver_at", "earliest", "latest"]:
			o[k] = int(o[k])
		for it in o.items:
			it.qty = int(it.qty)
	for e in d.inbox:
		e.t = int(e.t)
	for n in d.news:
		n.t = int(n.t)
	for it in d.cart:
		it.qty = int(it.qty)
	for cid in d.cases:
		d.cases[cid].t = int(d.cases[cid].t)
	if not d.has("locker"):
		d["locker"] = [] # saves from before Locker 4
	if not d.has("desk"):
		d["desk"] = [] # saves from before Desk 4 items
	if not d.wallet.has("cash"):
		d.wallet["cash"] = 0.0
		d.wallet["paid_week"] = 0.0
	for e in d.desk:
		for k in ["bought_at", "arrive_at"]:
			e[k] = int(e[k])
	for e in d.locker:
		for k in ["bought_at", "arrive_at"]:
			e[k] = int(e[k])
	return d

func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if d is Dictionary:
			settings.merge(d, true)

## Swap the UI palette to match the theme setting. Callers rebuild their screens.
func apply_theme() -> void:
	UI.apply_palette(UI.wants_dark(String(settings.get("theme", "system"))))

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))

func _save_if() -> void:
	if autosave:
		save()

## Save and tell the UI after something outside this file changed the state.
func commit() -> void:
	_save_if()
	changed.emit()

# ---------------------------------------------------------------- time

func now() -> int:
	return Cal.abs_time(state.day, state.minute)

## When today's shift ends: 5 PM, or later with approved overtime.
func day_end() -> int:
	var ot = Ads.perk("overtime")
	return Cal.DAY_END + (int(ot.amount) if ot != null else 0)

func minutes_left() -> int:
	return maxi(0, day_end() - int(state.minute))

func is_working() -> bool:
	return state.get("phase", "") == "work"

## Spend in-game minutes on an action. Returns false if the day is over.
func spend(minutes: int, reason: String = "") -> bool:
	if not is_working():
		return false
	if minutes <= 0:
		return true
	state.minute = mini(int(state.minute) + minutes, day_end())
	time_spent.emit(minutes, reason)
	process_events()
	if state.minute >= day_end() and is_working():
		end_day()
	_save_if()
	changed.emit()
	return true

func _cost_once(kind: String, key: String, action: String, reason: String) -> int:
	var seen: Dictionary = state.seen[kind]
	if seen.has(key):
		return 0
	seen[key] = true
	var c := action_cost(action)
	spend(c, reason)
	return c

# ---------------------------------------------------------------- events

func process_events() -> void:
	var t := now()
	var flags: Dictionary = state.flags
	# Deliveries first, so text written at arrival sees what has landed.
	_process_deliveries(t)
	_process_desk(t)
	_process_credit(t)
	# Cases arriving
	for cid in Data.cases:
		if state.cases.has(cid):
			continue
		var c: Dictionary = Data.cases[cid]
		if Cal.abs_time(int(c.arrive.day), int(c.arrive.minute)) <= t and Cond.check(c.get("if"), flags):
			state.cases[cid] = {"state": "new", "t": Cal.abs_time(int(c.arrive.day), int(c.arrive.minute)), "read": false, "orders": [], "result": {}}
			_set_flag(cid + ".state", "new")
			# Freeze the request text: {vars} reflect what had arrived when it was written.
			state.cases[cid]["msg"] = fill(String(c.message))
			if state.day == int(c.arrive.day) and t > state.cases[cid].t - 1:
				notify.emit("case", "New case: " + c.title, Data.customer(c.customer).name)
	# Emails
	for e in Data.story.get("emails", []):
		if state.fired.has(e.id):
			continue
		if e.has("trigger"):
			if Cond.truthy(flags.get(e.trigger)):
				_deliver_email(e, t)
			continue
		var et := Cal.abs_time(int(e.day), int(e.minute))
		if et <= t and Cond.check(e.get("if"), flags):
			_deliver_email(e, et)
		elif et <= t and int(e.day) < int(state.day):
			state.fired[e.id] = "skipped"
	# News
	for n in Data.story.get("news", []):
		if state.fired.has(n.id):
			continue
		var nt := Cal.abs_time(int(n.day), int(n.minute))
		if nt <= t:
			if Cond.check(n.get("if"), flags):
				state.fired[n.id] = true
				state.news.append({"id": n.id, "t": nt, "headline": n.headline, "body": n.body, "read": false})
				if int(n.day) == int(state.day):
					notify.emit("news", "Oakhaven Ledger", n.headline)
			elif int(n.day) < int(state.day):
				state.fired[n.id] = "skipped"
	# Interrupts (only during work, only on their day)
	for it in Data.story.get("interrupts", []):
		if state.fired.has(it.id):
			continue
		if int(it.day) != int(state.day):
			if int(it.day) < int(state.day):
				state.fired[it.id] = "skipped"
			continue
		if int(state.minute) >= int(it.minute) and is_working():
			state.fired[it.id] = true
			state.minute = mini(int(state.minute) + interrupt_cost(it), day_end())
			interrupt.emit(it)
	# Deliveries
	_process_deliveries(t)
	_process_locker(t)
	# Expiry of unfulfilled cases past their deadline
	for cid in state.cases:
		var ci: Dictionary = state.cases[cid]
		if ci.state in ["new", "open"]:
			var c: Dictionary = Data.cases[cid]
			var dl := Cal.abs_time(int(c.deadline.day), int(c.deadline.minute))
			if t > dl:
				_expire_case(cid)
	Ads.tick(t)

func _deliver_email(e: Dictionary, t: int) -> void:
	state.fired[e.id] = true
	var cust := Data.customer(e.from)
	state.inbox.append({
		"id": e.id, "from": e.from, "from_name": cust.name, "kind": e.get("kind", "company"),
		"subject": fill(e.subject), "body": fill(e.body), "t": t, "read": false,
	})
	if Cal.day_of(t) == int(state.day):
		notify.emit("mail", cust.name, fill(e.subject))

func add_mail(from: String, subject: String, body: String, kind: String, t: int, id: String = "") -> void:
	var cust := Data.customer(from)
	state.inbox.append({"id": id if id != "" else "m%d" % state.inbox.size(), "from": from, "from_name": cust.name,
		"kind": kind, "subject": subject, "body": body, "t": t, "read": false})
	if Cal.day_of(t) == int(state.day) and is_working():
		notify.emit("mail", cust.name, subject)

## Replace {employee_id}, and {var} placeholders using story.vars (conditional text blocks).
func fill(text: String) -> String:
	text = text.replace("{employee_id}", employee_id)
	var vars: Dictionary = Data.story.get("vars", {})
	for k in vars:
		var tag: String = "{" + k + "}"
		if text.find(tag) < 0:
			continue
		var parts: Array = []
		for line in vars[k].get("lines", []):
			if Cond.check(line.get("if"), state.flags):
				parts.append(line.text)
		var s := "\n\n".join(PackedStringArray(parts)) if not parts.is_empty() else String(vars[k].get("fallback", ""))
		text = text.replace(tag, s)
	return text

func _set_flag(k: String, v) -> void:
	state.flags[k] = v

func _process_deliveries(t: int) -> void:
	for o in state.orders:
		if o.status != "delivered" and int(o.deliver_at) <= t:
			o.status = "delivered"
			var cid: String = o.case
			var got: Array = state.flags.get(cid + ".got", [])
			for it in o.get("items", []):
				if not (it.pid in got):
					got.append(it.pid)
			_set_flag(cid + ".got", got)
			if Cal.day_of(int(o.deliver_at)) == int(state.day) and is_working():
				notify.emit("order", "Delivered: " + String(case_def(cid).get("title", cid)), "%s · %s" % [o.id, o.ship_to])
			var all_done := true
			for oid in state.cases[cid].orders:
				var oo := get_order(oid)
				if oo.status != "delivered":
					all_done = false
			if all_done and not state.cases[cid].get("feedback_sent", false):
				state.cases[cid]["feedback_sent"] = true
				_send_feedback(cid, int(o.deliver_at))
		elif o.status == "processing" and t >= int(o.placed_at) + 60:
			o.status = "shipped"

func _send_feedback(cid: String, t: int) -> void:
	var c: Dictionary = Data.cases[cid]
	var res: Dictionary = state.cases[cid].result
	var stars := int(res.get("stars", 1))
	var body := "\n\n".join(PackedStringArray(res.get("lines", [])))
	body += "\n\nRating: " + "★".repeat(stars) + "☆".repeat(5 - stars)
	if stars < 4 and c.kind != "continuity" and c.kind != "unverified":
		body += "\n\n[Provision] This case has been referred to Client Continuity."
	var subj: String = "Re: " + c.subject
	add_mail(c.customer, subj, body, "feedback", t, "fb_" + cid)
	_set_flag(cid + ".delivered", true)
	_set_flag(cid + ".rated", stars)
	_log("rated", cid)
	if stars < 4 and c.kind != "continuity" and c.kind != "unverified":
		_set_flag(cid + ".referred", true)
	_settle_pay(cid, res, t)

# ---------------------------------------------------------------- pay

func pay_cfg(key: String, def: float) -> float:
	return float(Data.balance.get("pay", {}).get(key, def))

func debt() -> float:
	return float(state.get("wallet", {}).get("debt", 0.0))

func cash() -> float:
	return float(state.get("wallet", {}).get("cash", 0.0))

func _post(label: String, amount: float, t: int, cid: String = "", kind: String = "") -> void:
	if is_zero_approx(amount):
		return
	var w: Dictionary = state.wallet
	w.ledger.append({"t": t, "label": label, "amount": amount, "cid": cid, "kind": kind})
	# Case pay lands in your PAY; fees, interest and anything on your card go on the balance.
	if kind == "case" or kind == "garnish":
		w.cash = float(w.get("cash", 0.0)) + amount
		if float(w.cash) < 0.0:
			w.debt = float(w.debt) - float(w.cash)
			w.cash = 0.0
	else:
		w.debt = float(w.debt) - amount

## What this case would pay you, given what's been spent and the rating.
## Used both for settlement and for the checkout preview.
static func case_pay(c: Dictionary, spend: float, stars: int, commission: float, fee: float) -> Array:
	var out: Array = []
	var budget := float(c.get("budget", 0))
	if c.get("unauthorized", false):
		out.append(["Unauthorized purchase recovered from wages", -spend])
		return out
	out.append(["Commission", commission])
	if spend > budget + 0.005:
		out.append(["Over budget: difference deducted", -(spend - budget)])
	elif stars >= 4:
		out.append(["Unspent budget (yours to keep)", budget - spend])
	elif c.kind != "continuity":
		out.append(["Unspent budget retained (rated below 4★)", 0.0])
		out.append(["Continuity referral fee", -fee])
	return out

func _settle_pay(cid: String, res: Dictionary, t: int) -> void:
	var c := case_def(cid)
	var lines := case_pay(c, float(res.get("spend", 0.0)), int(res.get("stars", 1)), pay_cfg("commission", 10), pay_cfg("referral_fee", 20))
	var net := 0.0
	for l in lines:
		_post("%s: %s" % [c.title, l[0]], float(l[1]), t, cid, "case")
		net += float(l[1])
	var bonus = Ads.perk("commission")
	if bonus != null and int(res.get("stars", 1)) >= 4 and not c.get("unauthorized", false):
		_post("%s: Partner bonus" % c.title, float(bonus.amount), t, cid, "case")
		net += float(bonus.amount)
		Ads.use_up("commission")
	if net > 0.0 and state.flags.get("credit.garnish", false):
		var g := snappedf(net * pay_cfg("garnish", 0.5), 0.01)
		_post("Garnished from pay (missed minimum payment)", -g, t, cid, "garnish")
		_post("Garnishment applied to your balance", g, t, cid, "payment")
		net -= g
	if Cal.day_of(t) == int(state.day) and is_working():
		notify.emit("pay", ("Pay +" if net >= 0 else "Pay −") + UI.money(absf(net)), c.title + " · client rated it")


# ---------------------------------------------------------------- cases

func case_def(cid: String) -> Dictionary:
	return Data.cases.get(cid, {})

func case_inst(cid: String) -> Dictionary:
	return state.cases.get(cid, {})

func case_deadline(cid: String) -> int:
	var c := case_def(cid)
	return Cal.abs_time(int(c.deadline.day), int(c.deadline.minute))

func open_cases() -> Array:
	var out: Array = []
	for cid in state.cases:
		if state.cases[cid].state in ["new", "open"]:
			out.append(cid)
	out.sort_custom(func(a, b): return case_deadline(a) < case_deadline(b))
	return out

func all_cases_sorted() -> Array:
	var out: Array = state.cases.keys()
	var rank := {"new": 0, "open": 0, "ordered": 2, "closed": 3, "reported": 4, "declined": 5, "expired": 6}
	out.sort_custom(func(a, b):
		var ra: int = rank.get(state.cases[a].state, 9)
		var rb: int = rank.get(state.cases[b].state, 9)
		if ra != rb:
			return ra < rb
		return case_deadline(a) < case_deadline(b))
	return out

func read_case(cid: String) -> void:
	var ci := case_inst(cid)
	if ci.is_empty():
		return
	if not ci.read:
		ci.read = true
		if ci.state == "new":
			ci.state = "open"
			_set_flag(cid + ".state", "open")
		spend(action_cost("read_case"), "Read case")
		changed.emit()

func decline_case(cid: String) -> void:
	var ci := case_inst(cid)
	if ci.is_empty() or not (ci.state in ["new", "open"]):
		return
	ci.state = "declined"
	_set_flag(cid + ".state", "declined")
	_log("declined", cid)
	var c := case_def(cid)
	if c.get("company", false):
		_set_flag(cid + ".stars", 5) # someone else does it
	else:
		_set_flag(cid + ".stars", 1)
	spend(action_cost("decline"), "Declined case")
	process_events()
	_save_if()
	changed.emit()

func report_case(cid: String) -> void:
	var ci := case_inst(cid)
	if ci.is_empty() or not (ci.state in ["new", "open"]):
		return
	ci.state = "reported"
	_set_flag(cid + ".state", "reported")
	_set_flag(cid + ".reported", true)
	_log("reported", cid)
	spend(action_cost("report"), "Forwarded to management")
	process_events()
	_save_if()
	changed.emit()

func _expire_case(cid: String) -> void:
	var ci := case_inst(cid)
	ci.state = "expired"
	_set_flag(cid + ".state", "expired")
	_set_flag(cid + ".stars", 1)
	_log("expired", cid)
	var c := case_def(cid)
	add_mail(c.customer, "Re: " + c.subject, String(c.get("expire_fb", "Nothing arrived.")) + "\n\nRating: ★☆☆☆☆", "feedback", case_deadline(cid), "exp_" + cid)
	if not c.get("company", false) and c.kind != "unverified":
		_set_flag(cid + ".referred", true)
		_post(c.title + ": Continuity referral fee (expired)", -pay_cfg("referral_fee", 20), case_deadline(cid), cid, "case")

func _log(kind: String, cid: String) -> void:
	var key := str(state.day)
	if not state.daylog.has(key):
		state.daylog[key] = {"ordered": [], "declined": [], "expired": [], "reported": [], "rated": []}
	if not state.daylog[key].has(kind):
		state.daylog[key][kind] = []
	var arr: Array = state.daylog[key][kind]
	if not (cid in arr):
		arr.append(cid)

# ---------------------------------------------------------------- browsing

func search(retailer_id: String, query: String) -> Array:
	var key := retailer_id + "|" + " ".join(Search.tokenize(query))
	_cost_once("search", key, "search", "Searched " + Data.retailers[retailer_id].name)
	return Search.run(query, Data.products_of(retailer_id), retailer_id)

func browse_category(retailer_id: String, category: String) -> Array:
	_cost_once("search", retailer_id + "|cat:" + category, "browse_category", "Browsed " + category)
	return Data.products_of(retailer_id).filter(func(p): return p.get("category", "") == category)

func categories(retailer_id: String) -> Array:
	var cats: Array = []
	for p in Data.products_of(retailer_id):
		var c: String = p.get("category", "")
		if c != "" and not (c in cats):
			cats.append(c)
	cats.sort()
	return cats

func inspect(pid: String) -> void:
	_cost_once("inspect", pid, "inspect", "Inspected listing")

func read_reviews(pid: String) -> void:
	_cost_once("reviews", pid, "reviews", "Read reviews")

func has_inspected(pid: String) -> bool:
	return state.seen.inspect.has(pid)

func has_read_reviews(pid: String) -> bool:
	return state.seen.reviews.has(pid)

func compare(pids: Array) -> void:
	var s := pids.duplicate()
	s.sort()
	_cost_once("compare", ",".join(PackedStringArray(s)), "compare", "Compared products")

# ---------------------------------------------------------------- cart

func cart_add(pid: String, qty: int = 1) -> void:
	var p := Data.product(pid)
	for it in state.cart:
		if it.pid == pid:
			it.qty += qty
			changed.emit()
			_save_if()
			return
	state.cart.append({"pid": pid, "qty": maxi(qty, int(p.get("moq", 1)))})
	changed.emit()
	_save_if()

func cart_set_qty(pid: String, qty: int) -> void:
	for it in state.cart:
		if it.pid == pid:
			if qty <= 0:
				state.cart.erase(it)
			else:
				it.qty = qty
			break
	changed.emit()
	_save_if()

func cart_count() -> int:
	var n := 0
	for it in state.cart:
		n += int(it.qty)
	return n

func cart_items(retailer_id: String) -> Array:
	return state.cart.filter(func(it): return Data.product(it.pid).retailer == retailer_id)

func cart_retailers() -> Array:
	var out: Array = []
	for r in Data.retailer_order:
		if not cart_items(r).is_empty():
			out.append(r)
	return out

func subtotal(items: Array) -> float:
	var s := 0.0
	for it in items:
		s += float(Data.product(it.pid).price) * int(it.qty)
	return s

## Digital items (only instant delivery) are fulfilled separately, so they never
## block a physical shipment choice.
func is_digital(pid: String) -> bool:
	var p := Data.product(pid)
	for sid in Data.ship_options_for(pid):
		if String(Data.ship_option(p.retailer, sid).get("type", "")) != "instant":
			return false
	return true

func _physical(items: Array) -> Array:
	return items.filter(func(it): return not is_digital(it.pid))

## Shipping options valid for every physical item in a retailer cart
## (or the digital option when the cart is all digital).
func checkout_options(retailer_id: String) -> Array:
	var all := cart_items(retailer_id)
	if all.is_empty():
		return []
	var items := _physical(all)
	if items.is_empty():
		items = all
	var common: Array = Data.ship_options_for(items[0].pid).duplicate()
	for it in items:
		var opts := Data.ship_options_for(it.pid)
		common = common.filter(func(o): return o in opts)
	var sub := subtotal(items)
	var out: Array = []
	for oid in common:
		var opt := Data.ship_option(retailer_id, oid)
		var q := Shipping.quote(opt, now(), "preview", sub)
		q["id"] = oid
		q["name"] = opt.name
		out.append(q)
	return out

func checkout_problems(retailer_id: String) -> Array:
	var probs: Array = []
	for it in cart_items(retailer_id):
		var p := Data.product(it.pid)
		var moq := int(p.get("moq", 1))
		if int(it.qty) < moq:
			probs.append("%s: minimum order quantity is %d." % [p.name, moq])
	return probs

## Place an order. Returns {ok, error, order}.
func checkout(retailer_id: String, cid: String, ship_id: String) -> Dictionary:
	if not is_working():
		return {"ok": false, "error": "Your shift is over."}
	var items := cart_items(retailer_id)
	if items.is_empty():
		return {"ok": false, "error": "Cart is empty."}
	var probs := checkout_problems(retailer_id)
	if not probs.is_empty():
		return {"ok": false, "error": probs[0]}
	var ci := case_inst(cid)
	if ci.is_empty() or not (ci.state in ["new", "open", "ordered"]):
		return {"ok": false, "error": "Choose an open case to charge this to."}
	if not (ship_id in checkout_options(retailer_id).map(func(q): return q.id)):
		return {"ok": false, "error": "That shipping method isn't available for these items."}
	if minutes_left() < action_cost("checkout"):
		return {"ok": false, "error": "Not enough time left today to complete checkout."}
	# Checkout takes time; the order timestamp is when you finish.
	spend(action_cost("checkout"), "Checkout")
	var t := now()
	var physical := _physical(items)
	var digital: Array = items.filter(func(it): return is_digital(it.pid))
	var off := Ads.coupon(retailer_id)
	var groups: Array = []
	if physical.is_empty():
		groups.append([digital, ship_id])
	else:
		groups.append([physical, ship_id])
		if not digital.is_empty():
			groups.append([digital, Data.ship_options_for(digital[0].pid)[0]])
	# Validate availability before creating anything.
	for g in groups:
		var q0 := Shipping.quote(Data.ship_option(retailer_id, g[1]), t, "check", subtotal(g[0]))
		if not q0.available:
			return {"ok": false, "error": q0.reason}
	var order := {}
	for g in groups:
		order = _make_order(retailer_id, cid, g[0], g[1], t, off)
		for it in g[0]:
			state.cart.erase(it)
		ci.orders.append(order.id)
	if off > 0.0:
		Ads.use_up("coupon_" + retailer_id)
	ci.state = "ordered"
	_set_flag(cid + ".state", "ordered")
	var pids: Array = state.flags.get(cid + ".pids", [])
	for it in items:
		if not (it.pid in pids):
			pids.append(it.pid)
	_set_flag(cid + ".pids", pids)
	_log("ordered", cid)
	reevaluate(cid)
	process_events()
	_save_if()
	changed.emit()
	return {"ok": true, "order": order}

func _make_order(retailer_id: String, cid: String, items: Array, ship_id: String, t: int, off: float = 0.0) -> Dictionary:
	var opt := Data.ship_option(retailer_id, ship_id)
	var sub := subtotal(items)
	state.order_seq += 1
	var oid := "PV-%d" % state.order_seq
	var q := Shipping.quote(opt, t, oid, sub)
	var discount := snappedf(sub * off, 0.01)
	var order := {
		"id": oid, "retailer": retailer_id, "case": cid,
		"items": items.map(func(it): return {"pid": it.pid, "qty": int(it.qty), "price": float(Data.product(it.pid).price)}),
		"ship": ship_id, "ship_name": opt.name, "ship_cost": q.price, "subtotal": sub, "discount": discount, "total": sub - discount + q.price,
		"placed_at": t, "earliest": q.earliest, "latest": q.latest, "deliver_at": q.actual,
		"status": "processing", "ship_to": case_def(cid).get("ship_to", ""),
	}
	state.orders.append(order)
	return order

func get_order(oid: String) -> Dictionary:
	for o in state.orders:
		if o.id == oid:
			return o
	return {}

func case_orders(cid: String) -> Array:
	return case_inst(cid).get("orders", []).map(func(oid): return get_order(oid))

## Where an ordered case stands: "awaiting" while any of its orders is still
## on the way, "delivered" once every order has landed (that is also when the
## client rates it). Other case states pass through unchanged.
func case_phase(cid: String) -> String:
	var ci := case_inst(cid)
	if ci.is_empty():
		return ""
	if ci.state != "ordered":
		return String(ci.state)
	for o in case_orders(cid):
		if o.status != "delivered":
			return "awaiting"
	return "delivered"

## {"total", "delivered", "next"}: order counts for a case and the undelivered
## order with the earliest promised arrival ({} if none). Uses the promised
## window, never the hidden actual delivery time.
func case_delivery(cid: String) -> Dictionary:
	var total := 0
	var done := 0
	var nxt: Dictionary = {}
	for o in case_orders(cid):
		total += 1
		if o.status == "delivered":
			done += 1
		elif nxt.is_empty() or int(o.earliest) < int(nxt.earliest):
			nxt = o
	return {"total": total, "delivered": done, "next": nxt}

func pending_orders() -> Array:
	return state.orders.filter(func(o): return o.status != "delivered")

## Projected evaluation: computed from what's been ordered and when it will land.
func reevaluate(cid: String) -> Dictionary:
	var res := Evaluator.evaluate(case_def(cid), case_orders(cid), Data.products)
	state.cases[cid].result = res
	_set_flag(cid + ".stars", res.stars)
	_set_flag(cid + ".ontime", res.fulfilled and not res.late and not res.early)
	if not res.best_pids.is_empty():
		_set_flag(cid + ".pid", res.best_pids[0])
	return res

# ---------------------------------------------------------------- day flow

func clock_out() -> void:
	if is_working():
		end_day()
		_save_if()
		changed.emit()

func end_day() -> void:
	state.phase = "eval"
	# Clocking out before noon on Friday doesn't get you out of the payment.
	_process_credit(Cal.abs_time(int(state.day), day_end()))
	Ads.end_day()
	var fee := pay_cfg("desk_fee", 40)
	_post("Desk 4 daily lease (chair, headset, ProvisionOS seat)", -fee, now(), "", "fee")
	var ev := build_eval(int(state.day))
	state.evals.append(ev)
	state.wallet["eval_idx"] = state.wallet.ledger.size()
	day_over.emit()

## End-of-day review. Clients rate a case only when it is delivered, so the
## review covers what was ordered today (spend, compliance) and what was
## rated today (satisfaction, on-time, referrals), which are rarely the same cases.
func build_eval(day: int) -> Dictionary:
	var log: Dictionary = state.daylog.get(str(day), {})
	var l_ordered: Array = log.get("ordered", [])
	var l_declined: Array = log.get("declined", [])
	var l_expired: Array = log.get("expired", [])
	var l_reported: Array = log.get("reported", [])
	var l_rated: Array = log.get("rated", [])
	var rows: Array = []
	var total := 0
	var completed := 0
	var stars_sum := 0.0
	var stars_n := 0
	var ontime_n := 0
	var spend_sum := 0.0
	var budget_sum := 0.0
	var violations := 0
	var notes: Array = []
	var referred: Array = []
	var continuity := 0
	var outstanding: Array = []
	var in_transit := 0
	for cid in state.cases:
		var ci: Dictionary = state.cases[cid]
		var c := case_def(cid)
		var arrived_day := Cal.day_of(int(ci.t))
		if arrived_day > day:
			continue
		var ordered_today: bool = cid in l_ordered
		var rated_today: bool = cid in l_rated
		var touched_today: bool = ordered_today or rated_today or cid in l_declined or cid in l_expired or cid in l_reported
		var active: bool = ci.state in ["new", "open"]
		if not touched_today and not active:
			continue
		total += 1
		var row := {"cid": cid, "title": c.title, "customer": Data.customer(c.customer).name, "state": ci.state, "stars": -1, "spend": 0.0, "budget": float(c.budget), "ontime": null, "kind": c.kind, "due": -1}
		var r: Dictionary = ci.result
		if ordered_today or rated_today:
			completed += 1
			row.spend = float(r.get("spend", 0.0))
		if ordered_today:
			spend_sum += float(r.spend)
			budget_sum += float(c.budget)
			if r.over_budget:
				violations += 1
				if not ("over_budget" in notes):
					notes.append("over_budget")
			if c.get("unauthorized", false):
				violations += 2
				notes.append("unauthorized")
		if rated_today:
			row.stars = int(r.stars)
			row.ontime = not r.late and not r.early
			stars_sum += r.stars
			stars_n += 1
			if row.ontime:
				ontime_n += 1
			if c.kind == "continuity" and r.stars >= 4:
				continuity += 1
				if not ("continuity_good" in notes):
					notes.append("continuity_good")
			if r.stars < 4 and c.kind != "continuity" and c.kind != "unverified":
				referred.append(cid)
		elif ordered_today:
			in_transit += 1
			row.due = int(r.get("delivered_at", -1))
		elif cid in l_declined or cid in l_expired:
			if c.get("company", false):
				violations += 1
				notes.append("declined_company")
			elif c.kind != "unverified":
				referred.append(cid)
		elif cid in l_reported:
			completed += 1
		elif active:
			outstanding.append(cid)
		rows.append(row)
	var m := {"completed": completed, "total": total, "csat": (stars_sum / stars_n) if stars_n > 0 else -1.0,
		"on_time_rate": (float(ontime_n) / stars_n) if stars_n > 0 else -1.0,
		"budget_used": spend_sum, "budget_total": budget_sum, "violations": violations, "continuity": continuity,
		"rated": stars_n, "in_transit": in_transit}
	var score := Evaluator.company_score(m)
	if not referred.is_empty():
		notes.append("referred")
	if stars_n == 0 and in_transit > 0:
		notes.append("in_transit")
	var lines: Array = Data.story.get("eval", {}).get(score.grade, ["..."])
	var comment: String = lines[day % lines.size()]
	for n in notes:
		var extra = Data.story.get("eval", {}).get(n)
		if extra:
			comment += "\n\n" + String(extra)
	var w: Dictionary = state.get("wallet", {})
	var ledger: Array = w.get("ledger", [])
	var pay_lines: Array = ledger.slice(int(w.get("eval_idx", 0))).filter(func(e): return e.get("kind", "") != "opening")
	var net := 0.0
	for e in pay_lines:
		net += float(e.amount)
	var pay := {"lines": pay_lines.duplicate(true), "net": net, "debt": float(w.get("debt", 0.0))}
	return {"day": day, "rows": rows, "metrics": m, "score": score, "referred": referred, "outstanding": outstanding, "comment": comment, "notes": notes, "pay": pay}

func is_last_day() -> bool:
	return int(state.day) >= int(Data.balance.get("demo_days", 26)) - 1

func next_day() -> void:
	if state.phase != "eval":
		return
	if is_last_day():
		state.phase = "ending"
		state.ending = pick_ending()
		# Epilogue: let every parcel that's already on its way arrive, so the
		# clients get to rate them and the pay settles. Open cases don't expire.
		_process_deliveries(Cal.abs_time(int(state.day) + 10, 0))
		_save_if()
		changed.emit()
		return
	# Overnight: process everything up to the next morning.
	var refs: Array = state.evals[-1].referred
	var old_day := int(state.day)
	var holiday: bool = Ads.perk("interest") != null
	state.day = int(state.day) + 1
	while not Cal.is_business_day(state.day):
		state.day += 1
	_charge_interest(int(state.day) - old_day - (1 if holiday else 0))
	Ads.start_day()
	if int(state.day) / 7 != old_day / 7:
		state.wallet["paid_week"] = 0.0
		_set_flag("wallet.paid_week", 0)
	for e in state.desk:
		var pk := perk(e.pid)
		if int(pk.get("obsolete_day", -1)) >= 0 and old_day < int(pk.obsolete_day) and int(state.day) >= int(pk.obsolete_day) and e.status == "desk":
			_set_flag("gear.obsolete." + String(e.pid), true)
	state.minute = Cal.DAY_START
	state.phase = "work"
	if not refs.is_empty():
		var body := "The following cases fell below the satisfaction threshold and have been referred:\n\n"
		for cid in refs:
			var c := case_def(cid)
			body += "  %s  %s (%s)\n" % [c.number, c.title, Data.customer(c.customer).name]
		body += "\nContinuity will restore satisfaction. No further action is required from you.\nPlease do not follow up.\n\n— C."
		add_mail("continuity", "Referrals: %d case(s)" % refs.size(), body, "continuity", now() - 1, "ref_%d" % state.day)
	process_events()
	_save_if()
	changed.emit()

func pick_ending() -> Dictionary:
	for e in Data.story.get("endings", []):
		if Cond.check(e.get("if"), state.flags):
			return e
	return Data.story.endings[-1]

# ---------------------------------------------------------------- WHAAT? and Locker 4
## WHAAT? sells one daily deal and one lightning deal per day. It isn't an
## approved vendor, so deals go on your own card (added to what you owe) and
## ship overnight to Locker 4. From the locker you can send an item to any open
## case; it costs the case nothing, so the whole budget is yours at 4★+.

func locker_cfg() -> Dictionary:
	return Data.deals.get("locker", {})

func locker_slots() -> int:
	return int(locker_cfg().get("slots", 3)) + (1 if Ads.perk("locker") != null else 0)

func deals_on(day: int) -> Array:
	return Data.deals.get("deals", []).filter(func(d): return int(d.day) == day)

## A missed drop that WHAAT? has put back up for today, or {}.
func reopened_deal() -> Dictionary:
	var p = Ads.perk("second_chance")
	return {} if p == null else deal(String(p.deal))

## What a deal costs you now, with any partner coupon.
func deal_price(d: Dictionary) -> float:
	return snappedf(float(d.price) * (1.0 - Ads.coupon("whaat")), 0.01)

func deal(id: String) -> Dictionary:
	for d in Data.deals.get("deals", []):
		if d.id == id:
			return d
	return {}

func deal_bought(id: String) -> bool:
	return state.locker.any(func(e): return e.deal == id)

## upcoming | live | ended | bought
func deal_status(d: Dictionary) -> String:
	if deal_bought(d.id):
		return "bought"
	if reopened_deal().get("id", "") == d.id:
		return "live"
	var t := now()
	if t < Cal.abs_time(int(d.day), int(d.start)):
		if d.get("watch", false) and int(d.day) == int(state.day) and Ads.deal_unlocked(d):
			return "live"
		return "upcoming"
	if t >= Cal.abs_time(int(d.day), int(d.end)):
		return "ended"
	return "live"

## Items taking a locker slot: on the way, or sitting in it.
func locker_used() -> int:
	return state.locker.filter(func(e): return e.status in ["transit", "in"]).size()

func locker_free() -> int:
	return maxi(0, locker_slots() - locker_used())

func locker_items() -> Array:
	return state.locker.filter(func(e): return e.status == "in")

func locker_entry(lid: String) -> Dictionary:
	for e in state.locker:
		if e.lid == lid:
			return e
	return {}

## First visit to WHAAT? each day costs a little time.
func browse_deals() -> void:
	_cost_once("search", "whaat|%d" % int(state.day), "browse_deals", "Browsed WHAAT?")

func buy_deal(id: String) -> Dictionary:
	var d := deal(id)
	if d.is_empty():
		return {"ok": false, "error": "That deal doesn't exist."}
	if not is_working():
		return {"ok": false, "error": "Your shift is over."}
	match deal_status(d):
		"bought": return {"ok": false, "error": "You already bought this."}
		"upcoming": return {"ok": false, "error": "This deal hasn't started."}
		"ended": return {"ok": false, "error": "This deal has ended."}
	if d.kind != "daily" and state.flags.get("credit.restricted", false):
		return {"ok": false, "error": "Card declined. Your Associate Credit tier is RESTRICTED: no lightning deals."}
	if locker_free() <= 0:
		return {"ok": false, "error": "Locker 4 is full. Send something out first."}
	spend(action_cost("buy_deal"), "Bought a WHAAT? deal")
	var t := now()
	var p := Data.product(d.pid)
	var q := Shipping.quote(Data.ship_option("whaat", "wh_locker"), t, "wh")
	var price := deal_price(d)
	Ads.use_up("coupon_whaat")
	var e := {"lid": "L%d" % (state.locker.size() + 1), "pid": d.pid, "deal": d.id, "price": price,
		"bought_at": t, "arrive_at": q.actual, "status": "transit", "cid": ""}
	state.locker.append(e)
	_post("WHAAT? on your card: " + String(p.get("name", d.pid)).get_slice(" (", 0), -price, t, "", "personal")
	_set_flag("deal." + d.id, true)
	_set_flag("locker.has." + d.pid, true)
	_save_if()
	changed.emit()
	return {"ok": true, "entry": e}

func _process_locker(t: int) -> void:
	for e in state.locker:
		if e.status == "transit" and int(e.arrive_at) <= t:
			e.status = "in"
			if Cal.day_of(int(e.arrive_at)) == int(state.day) and is_working():
				notify.emit("order", "In Locker 4", String(Data.product(e.pid).get("name", e.pid)).get_slice(" (", 0))
	# Lightning deals announce themselves.
	for d in deals_on(int(state.day)):
		var key: String = "deal_" + String(d.id)
		if state.fired.has(key) or d.kind == "daily" or deal_bought(d.id):
			continue
		if t >= Cal.abs_time(int(d.day), int(d.start)):
			state.fired[key] = true
			if t < Cal.abs_time(int(d.day), int(d.end)) and is_working():
				notify.emit("deal", "WHAAT? COLLECTOR DROP" if d.kind == "collectible" else "WHAAT? LIGHTNING DEAL", "%s · %s · ends %s" % [String(Data.product(d.pid).name).get_slice(" (", 0), UI.money(float(d.price)), Cal.fmt_clock(int(d.end))])
	# Facilities clears the locker: anything delivered before a sweep day goes.
	for sw in locker_sweeps():
		_run_sweep(sw, t)

## Scheduled Facilities clearances of Locker 4, oldest first.
func locker_sweeps() -> Array:
	var cfg := locker_cfg()
	if cfg.has("sweeps"):
		return cfg.sweeps
	if cfg.has("sweep"):
		var one: Dictionary = cfg.sweep.duplicate()
		one["id"] = "locker_sweep"
		return [one]
	return []

## The next clearance that Facilities has announced and not yet done, or {}.
func next_sweep() -> Dictionary:
	for sw in locker_sweeps():
		if state.fired.has(String(sw.id)):
			continue
		if sw.has("announce") and not state.fired.has(String(sw.announce)):
			return {}
		return sw
	return {}

func _run_sweep(sw: Dictionary, t: int) -> void:
	var sid := String(sw.get("id", "locker_sweep"))
	if state.fired.has(sid):
		return
	var st := Cal.abs_time(int(sw.day), int(sw.minute))
	if t < st:
		return
	state.fired[sid] = true
	var gone: Array = []
	for e in state.locker:
		if e.status == "in" and Cal.day_of(int(e.arrive_at)) < int(sw.day):
			e.status = "swept"
			gone.append(String(Data.product(e.pid).name).get_slice(" (", 0))
	var body := "Locker 4 was cleared at %s as scheduled.\n\n" % Cal.fmt_clock(int(sw.minute))
	if gone.is_empty():
		body += "Nothing in it had been there since before today. Everything delivered today has been noted.\n\nFacilities"
	else:
		body += "Disposed of:\n" + "\n".join(PackedStringArray(gone.map(func(n): return "  • " + n))) + "\n\nPolicy 7. No refunds are possible, as the items were not Provision property. Neither, technically, is the locker.\n\nFacilities"
	_set_flag("locker.swept", int(state.flags.get("locker.swept", 0)) + gone.size())
	add_mail("facilities", "Locker 4 cleared", body, "company", st, sid)

## Send a locker item to a case's client by Provision van. The case pays nothing.
func send_from_locker(lid: String, cid: String) -> Dictionary:
	var e := locker_entry(lid)
	if e.is_empty() or e.status != "in":
		return {"ok": false, "error": "That isn't in Locker 4."}
	if not is_working():
		return {"ok": false, "error": "Your shift is over."}
	var ci := case_inst(cid)
	if ci.is_empty() or not (ci.state in ["new", "open", "ordered"]):
		return {"ok": false, "error": "Choose an open case to send this to."}
	if minutes_left() < action_cost("locker_send"):
		return {"ok": false, "error": "Not enough time left today to pack it up."}
	spend(action_cost("locker_send"), "Packed a parcel from Locker 4")
	var t := now()
	state.order_seq += 1
	var mins := int(locker_cfg().get("handoff_minutes", 120))
	var order := {
		"id": "PV-%d" % state.order_seq, "retailer": "locker", "case": cid,
		"items": [{"pid": e.pid, "qty": 1, "price": 0.0}],
		"ship": "lk_van", "ship_name": Data.ship_option("locker", "lk_van").get("name", "Provision van"), "ship_cost": 0.0, "subtotal": 0.0, "total": 0.0,
		"placed_at": t, "earliest": t + mins, "latest": t + mins, "deliver_at": t + mins,
		"status": "processing", "ship_to": case_def(cid).get("ship_to", ""),
	}
	state.orders.append(order)
	e.status = "used"
	e.cid = cid
	ci.orders.append(order.id)
	ci.state = "ordered"
	_set_flag(cid + ".state", "ordered")
	var pids: Array = state.flags.get(cid + ".pids", [])
	if not (e.pid in pids):
		pids.append(e.pid)
	_set_flag(cid + ".pids", pids)
	_set_flag(cid + ".from_locker", true)
	_log("ordered", cid)
	reevaluate(cid)
	process_events()
	_save_if()
	changed.emit()
	return {"ok": true, "order": order}

# ---------------------------------------------------------------- inbox helpers

func unread_count() -> int:
	var n := 0
	for e in state.inbox:
		if not e.read:
			n += 1
	return n

func new_case_count() -> int:
	var n := 0
	for cid in state.cases:
		if state.cases[cid].state == "new":
			n += 1
	return n

func mark_read(idx: int) -> void:
	if idx >= 0 and idx < state.inbox.size() and not state.inbox[idx].read:
		state.inbox[idx].read = true
		_save_if()
		changed.emit()

func read_news(idx: int) -> void:
	if idx >= 0 and idx < state.news.size() and not state.news[idx].read:
		state.news[idx].read = true
		spend(action_cost("read_news"), "Read the news")

func unread_news() -> int:
	return state.news.filter(func(n): return not n.read).size()

# ---------------------------------------------------------------- Desk 4, pay and credit
## Your PAY can go toward your balance or into things for Desk 4. Gear makes
## actions faster until a newer version makes it obsolete; décor does nothing
## but look nice. The balance gains interest every night and wants a minimum
## payment every Friday by noon.

func perk(pid: String) -> Dictionary:
	return Data.product(pid).get("perk", {})

func desk_items() -> Array:
	return state.get("desk", []).filter(func(e): return e.status == "desk")

func owns(pid: String) -> bool:
	return state.get("desk", []).any(func(e): return e.pid == pid and e.status in ["transit", "desk"])

func gear_active(e: Dictionary) -> bool:
	var pk := perk(e.pid)
	return e.status == "desk" and pk.get("kind", "") == "gear" and (int(pk.get("obsolete_day", -1)) < 0 or int(state.day) < int(pk.obsolete_day))

func gear_obsolete(e: Dictionary) -> bool:
	var pk := perk(e.pid)
	return e.status == "desk" and int(pk.get("obsolete_day", -1)) >= 0 and int(state.day) >= int(pk.obsolete_day)

## Minutes an action takes at Desk 4 today, after gear (never below 1).
func action_cost(action: String) -> int:
	var base := Data.cost(action)
	if base <= 0 or state.is_empty():
		return base
	var c := base
	for e in state.get("desk", []):
		if e.status != "desk":
			continue
		var pk := perk(e.pid)
		if gear_active(e):
			c += int(pk.get("effects", {}).get(action, 0))
		elif gear_obsolete(e):
			c += int(pk.get("obsolete_effects", {}).get(action, 0))
	return maxi(1, c)

func interrupt_cost(it: Dictionary) -> int:
	var m := 1.0
	for e in desk_items():
		if gear_active(e):
			m *= float(perk(e.pid).get("interrupt_mult", 1.0))
	return maxi(1, int(round(float(it.cost) * m)))

func store_items() -> Array:
	var out: Array = []
	for pid in Data.products:
		var p: Dictionary = Data.products[pid]
		if p.retailer == "perks" and int(p.perk.get("release_day", 0)) <= int(state.day):
			out.append(p)
	out.sort_custom(func(a, b): return [a.perk.kind != "gear", -float(a.price)] < [b.perk.kind != "gear", -float(b.price)])
	return out

## How a store purchase would be paid: from PAY first, the rest on the balance.
func store_split(price: float) -> Dictionary:
	var from_pay := minf(cash(), price)
	return {"pay": from_pay, "card": price - from_pay}

## Charge yourself for something: PAY first, the rest on the balance.
func charge(label: String, amount: float) -> void:
	var split := store_split(amount)
	_post(label, -float(split.pay), now(), "", "garnish")
	_post(label + " (on your balance)", -float(split.card), now(), "", "personal")

## Someone else pays toward this week's minimum.
func credit_payment(amount: float, label: String) -> void:
	_post(label, amount, now(), "", "payment")
	state.wallet.paid_week = float(state.wallet.get("paid_week", 0.0)) + amount
	_set_flag("wallet.paid_week", float(state.wallet.paid_week))

func buy_store(pid: String) -> Dictionary:
	var p := Data.product(pid)
	if p.is_empty() or p.get("retailer", "") != "perks":
		return {"ok": false, "error": "That isn't in the Associate Store."}
	if not is_working():
		return {"ok": false, "error": "Your shift is over."}
	if int(p.perk.get("release_day", 0)) > int(state.day):
		return {"ok": false, "error": "Not out yet."}
	if owns(pid):
		return {"ok": false, "error": "You already have one."}
	spend(action_cost("store_buy"), "Bought something for Desk 4")
	var t := now()
	var split := store_split(float(p.price))
	var short := String(p.name).get_slice(" (", 0)
	if split.pay > 0.0:
		_post("Associate Store: " + short, -split.pay, t, "", "garnish")
	if split.card > 0.0:
		_post("Associate Store on your balance: " + short, -split.card, t, "", "personal")
	var at: int = t if p.perk.get("instant", false) else int(Shipping.quote(Data.ship_option("perks", "pk_desk"), t, "pk").actual)
	var e := {"iid": "D%d" % (state.desk.size() + 1), "pid": pid, "bought_at": t, "arrive_at": at, "status": "transit"}
	state.desk.append(e)
	_process_desk(t)
	_save_if()
	changed.emit()
	return {"ok": true, "entry": e, "split": split}

## Pay some of your PAY toward the balance.
func pay_debt(amount: float) -> Dictionary:
	amount = snappedf(minf(amount, minf(cash(), debt())), 0.01)
	if amount <= 0.0:
		return {"ok": false, "error": "Nothing to pay with." if cash() <= 0.0 else "Nothing owed."}
	if not is_working():
		return {"ok": false, "error": "Payroll is closed after five."}
	spend(action_cost("pay_debt"), "Paid toward your balance")
	var w: Dictionary = state.wallet
	w.ledger.append({"t": now(), "label": "Payment toward your balance", "amount": amount, "cid": "", "kind": "payment"})
	w.cash = float(w.cash) - amount
	w.debt = float(w.debt) - amount
	w.paid_week = float(w.get("paid_week", 0.0)) + amount
	_set_flag("wallet.paid_week", float(w.paid_week))
	_save_if()
	changed.emit()
	return {"ok": true, "amount": amount}

## Put a collectible from Locker 4 on the desk (frees the locker slot).
func display_collectible(lid: String) -> Dictionary:
	var e := locker_entry(lid)
	if e.is_empty() or e.status != "in":
		return {"ok": false, "error": "That isn't in Locker 4."}
	if not Data.product(e.pid).has("collectible"):
		return {"ok": false, "error": "That's for a client."}
	if not is_working():
		return {"ok": false, "error": "Your shift is over."}
	spend(action_cost("display"), "Put a Desk Buddy on Desk 4")
	e.status = "desk"
	state.desk.append({"iid": "D%d" % (state.desk.size() + 1), "pid": e.pid, "bought_at": int(e.bought_at), "arrive_at": now(), "status": "transit"})
	_process_desk(now())
	_save_if()
	changed.emit()
	return {"ok": true}

func set_progress(set_id: String) -> Array:
	var pids: Array = Data.deals.get("sets", {}).get(set_id, {}).get("pids", [])
	return pids.filter(func(pid): return desk_items().any(func(e): return e.pid == pid))

func _process_desk(t: int) -> void:
	for e in state.get("desk", []):
		if e.status == "transit" and int(e.arrive_at) <= t:
			e.status = "desk"
			_set_flag("desk.has." + String(e.pid), true)
			if Cal.day_of(int(e.arrive_at)) == int(state.day) and is_working() and not Data.product(e.pid).has("collectible"):
				notify.emit("order", "At Desk 4", String(Data.product(e.pid).get("name", e.pid)).get_slice(" (", 0))
	var vanity := desk_items().filter(func(e): return perk(e.pid).get("kind", "") == "vanity" or Data.product(e.pid).has("collectible")).size()
	if vanity >= 3:
		_set_flag("desk.vanity3", true)
	for sid in Data.deals.get("sets", {}):
		if set_progress(sid).size() == Data.deals.sets[sid].pids.size():
			_set_flag("desk.set_complete", true)
			_set_flag("desk.set." + String(sid), true)

func _charge_interest(nights: int) -> void:
	var rate := pay_cfg("interest_nightly", 0.0)
	if rate <= 0.0 or nights <= 0 or debt() <= 0.0:
		return
	var amt := snappedf(debt() * (pow(1.0 + rate, nights) - 1.0), 0.01)
	_post("Interest (%d night%s at %s%%)" % [nights, "" if nights == 1 else "s", str(rate * 100.0)], -amt, Cal.abs_time(int(state.day), 0), "", "interest")

## Friday noon: has this week's minimum payment been made?
func _process_credit(t: int) -> void:
	var due: Dictionary = Data.balance.get("pay", {}).get("min_due", {})
	if due.is_empty():
		return
	var week := int(state.day) / 7
	var key := "min_payment_w%d" % week
	if state.fired.has(key):
		return
	var dt := Cal.abs_time(week * 7 + int(due.day), int(due.minute))
	if t < dt:
		return
	state.fired[key] = true
	var need := pay_cfg("min_payment", 150)
	if float(state.wallet.get("paid_week", 0.0)) + 0.005 >= need:
		var first: bool = not state.flags.has("credit.paid_min")
		_set_flag("credit.paid_min", true)
		if state.flags.get("credit.restricted", false):
			# One good Friday buys back the tier. It never buys back the fee.
			_set_flag("credit.restricted", false)
			_set_flag("credit.garnish", false)
			add_mail("payroll", "Associate Credit tier: STANDARD", "Associate 0417,\n\nThis week's minimum payment was received on time. The garnishment has ended and your Associate Credit tier has been restored to STANDARD. Your card will work again.\n\nWe never doubted you. We did write it down, though.\n\nPayroll & Associate Credit", "company", dt, key)
		elif not first:
			add_mail("payroll", "Payment received", "Associate 0417,\n\nYour minimum payment for this week has been received. Interest continues to accrue. So does our regard.\n\nPayroll & Associate Credit", "company", dt, key)
		return
	_set_flag("credit.missed", int(state.flags.get("credit.missed", 0)) + 1)
	_set_flag("credit.restricted", true)
	_set_flag("credit.garnish", true)
	var fee := pay_cfg("late_fee", 50)
	_post("Late fee: minimum payment missed", -fee, dt, "", "fee")
	# Facilities reviews the desk: the priciest piece of décor goes.
	var decor := desk_items().filter(func(e): return perk(e.pid).get("kind", "") == "vanity" or Data.product(e.pid).has("collectible"))
	decor.sort_custom(func(a, b): return float(Data.product(a.pid).price) > float(Data.product(b.pid).price))
	var taken := ""
	if not decor.is_empty():
		decor[0].status = "confiscated"
		taken = String(Data.product(decor[0].pid).name).get_slice(" (", 0)
		_set_flag("desk.confiscated", taken)
	var body := "Associate 0417,\n\nYour minimum payment of %s was due at %s today. We received %s.\n\nThe following has been applied:\n  • Late fee: %s, added to your balance\n  • Garnishment: %d%% of your earnings now go straight to your balance\n  • Associate Credit tier: RESTRICTED. Your card will be declined for lightning deals and collector drops.\n" % [UI.money(need), Cal.fmt_clock(int(due.minute)), UI.money(float(state.wallet.get("paid_week", 0.0))), UI.money(fee), int(pay_cfg("garnish", 0.5) * 100)]
	if taken != "":
		body += "  • Facilities has removed non-compliant décor from Desk 4: %s. It is being held. Ask about it and it will be held longer.\n" % taken
	body += "\nWe're here to help you succeed.\n\nPayroll & Associate Credit"
	add_mail("payroll", "Minimum payment missed", body, "company", dt, key)
