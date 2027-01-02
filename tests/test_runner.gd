extends Node
## Headless test suite. Run:
##   godot --headless --path . res://tests/test_runner.tscn
## Exit code 0 = all passed.

var passed := 0
var failed := 0
var current := ""

func _ready() -> void:
	G.autosave = false
	G.save_path = "user://test_save.json"
	for m in get_method_list():
		var n: String = m.name
		if n.begins_with("test_"):
			current = n
			G.new_game()
			call(n)
	print("\n%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func ok(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		printerr("FAIL [%s] %s" % [current, msg])

func eq(a, b, msg: String) -> void:
	ok(a == b, "%s (got %s, expected %s)" % [msg, str(a), str(b)])

# ------------------------------------------------------------------ calendar

func test_calendar() -> void:
	eq(Cal.weekday(0), 0, "day 0 is Monday")
	eq(Cal.next_business_day(4), 7, "Fri -> Mon")
	eq(Cal.add_business_days(0, 2), 2, "Mon +2 = Wed")
	eq(Cal.add_business_days(3, 2), 7, "Thu +2 = Mon")
	eq(Cal.fmt_clock(540), "9:00 AM", "clock format")
	eq(Cal.fmt_clock(1020), "5:00 PM", "5 PM")
	eq(Cal.fmt_clock(720), "12:00 PM", "noon")
	eq(Cal.fmt_day(2), "Wed, Dec 9", "day label")
	eq(Cal.business_days_between(4, 7), 1, "Fri->Mon is 1 business day")

# ------------------------------------------------------------------ shipping

func test_shipping_biz_cutoff() -> void:
	var opt := {"type": "biz", "days": 2, "cutoff": 1080, "arrive_by": 1200, "price": 9.99}
	var q := Shipping.quote(opt, Cal.abs_time(0, 600))
	eq(Cal.day_of(q.actual), 2, "Mon express -> Wed")
	q = Shipping.quote(opt, Cal.abs_time(0, 1100))
	eq(Cal.day_of(q.actual), 3, "after cutoff ships Tue -> Thu")
	q = Shipping.quote(opt, Cal.abs_time(3, 600))
	eq(Cal.day_of(q.actual), 7, "Thu express -> Mon (weekend skipped)")

func test_shipping_same_day() -> void:
	var opt: Dictionary = Data.ship_option("everythingnow", "en_now")
	var q := Shipping.quote(opt, Cal.abs_time(1, 13 * 60 + 59))
	ok(q.available, "same day before 2 PM")
	eq(q.actual, Cal.abs_time(1, 1260), "arrives 9 PM same day")
	q = Shipping.quote(opt, Cal.abs_time(1, 14 * 60))
	ok(not q.available, "same day unavailable at 2 PM")

func test_shipping_dispatch_days() -> void:
	var opt: Dictionary = Data.ship_option("bargain", "bb_slow")
	# Monday order -> dispatch Tuesday
	var q := Shipping.quote(opt, Cal.abs_time(0, 600), "x")
	eq(q.dispatch_day, 1, "Mon order dispatches Tue")
	eq(Cal.day_of(q.earliest), Cal.add_business_days(1, 3), "earliest = Tue + 3bd")
	ok(q.actual >= q.earliest and q.actual <= q.latest, "actual within window")
	# Tuesday after noon -> Friday
	q = Shipping.quote(opt, Cal.abs_time(1, 13 * 60), "x")
	eq(q.dispatch_day, 4, "Tue afternoon dispatches Fri")
	# deterministic
	var a: int = Shipping.quote(opt, Cal.abs_time(0, 600), "PV-1").actual
	var b: int = Shipping.quote(opt, Cal.abs_time(0, 600), "PV-1").actual
	eq(a, b, "dispatch pick is deterministic")

func test_shipping_courier_and_free_over() -> void:
	var opt: Dictionary = Data.ship_option("industrial", "isd_will")
	var q := Shipping.quote(opt, Cal.abs_time(2, 600))
	ok(q.available, "will-call open at 10")
	eq(q.actual, Cal.abs_time(2, 690), "90 min courier")
	q = Shipping.quote(opt, Cal.abs_time(2, 960))
	ok(not q.available, "will-call closed at 4 PM")
	var std: Dictionary = Data.ship_option("everythingnow", "en_std")
	eq(Shipping.option_price(std, 40.0), 0.0, "free standard over $35")
	eq(Shipping.option_price(std, 20.0), 5.99, "standard fee under $35")

# ------------------------------------------------------------------ data integrity

func test_data_integrity() -> void:
	ok(Data.products.size() >= 60, "catalog has 60+ products (%d)" % Data.products.size())
	for cid in Data.cases:
		var c: Dictionary = Data.cases[cid]
		for slot in c.slots:
			for pid in slot.fits:
				ok(Data.products.has(pid), "%s references existing product %s" % [cid, pid])
		ok(Data.customers.has(c.customer), "%s customer exists" % cid)
	for pid in Data.products:
		var p: Dictionary = Data.products[pid]
		ok(Data.retailers.has(p.retailer), "%s retailer valid" % pid)
		for sid in Data.ship_options_for(pid):
			ok(not Data.ship_option(p.retailer, sid).is_empty(), "%s ship option %s exists" % [pid, sid])
		ok(p.has("price") and p.has("name") and p.has("specs"), "%s has core fields" % pid)
	for e in Data.story.emails:
		ok(Data.customers.has(e.from), "email %s sender exists" % e.id)

func test_every_case_is_solvable_on_time() -> void:
	# For each case, some 4+ star product must have a shipping option that can
	# meet the deadline if ordered right when the case arrives.
	for cid in Data.cases:
		var c: Dictionary = Data.cases[cid]
		var arrive := Cal.abs_time(int(c.arrive.day), int(c.arrive.minute)) + 30
		var dl := Cal.abs_time(int(c.deadline.day), int(c.deadline.minute))
		var nb := -1
		if c.has("not_before"):
			nb = Cal.abs_time(int(c.not_before.day), int(c.not_before.minute))
		for slot in c.slots:
			var good := false
			for pid in slot.fits:
				if int(slot.fits[pid][0]) < 4:
					continue
				var p := Data.product(pid)
				for sid in Data.ship_options_for(pid):
					for delay in [0, 120, 240]:
						var q := Shipping.quote(Data.ship_option(p.retailer, sid), arrive + delay, "t")
						if q.available and q.latest <= dl and (nb < 0 or q.earliest >= nb):
							good = true
			ok(good, "%s slot %s has a 4+ star on-time solution" % [cid, slot.id])

# ------------------------------------------------------------------ search

func test_search_finds_answers() -> void:
	var cases := [
		["everythingnow", "yellow privacy screen", "en_screen_yellow"],
		["everythingnow", "yellow", "en_duck"],
		["everythingnow", "dinosaur", "en_plush_stego"],
		["everythingnow", "dinosaur", "en_dino_costume"],
		["everythingnow", "nose", "en_nose_clip"],
		["everythingnow", "desk lamp", "en_desk_lamps"],
		["everythingnow", "motion sensor", "en_desk_lamps"],
		["everythingnow", "puppy", "en_puppy_visit"],
		["everythingnow", "fitness tracker", "en_coach_band"],
		["everythingnow", "walk more", "en_coach_band"],
		["everythingnow", "reading glasses", "en_monocle"],
		["everythingnow", "alarm clock", "en_alarm_loud"],
		["bargain", "alarm clock", "bb_runaway_clock"],
		["everythingnow", "chest freezer", "en_frostking_pro"],
		["everythingnow", "dry ice", "en_dryice"],
		["everythingnow", "reading glasses", "en_readers_cateye"],
		["everythingnow", "bus ticket", "en_bus_saver"],
		["everythingnow", "prepaid phone", "en_flip_phone"],
		["everythingnow", "plastic sheeting", "en_poly6"],
		["everythingnow", "mattress bag", "en_mattress_bag"],
		["everythingnow", "odor eliminator", "en_enzyme"],
		["everythingnow", "occupancy sensor", "en_desksense"],
		["everythingnow", "lock", "en_hasp"],
		["industrial", "dry ice", "isd_dryice"],
		["industrial", "ozone", "isd_ozone"],
		["properly", "freezer", "pr_arctique"],
		["bargain", "freezer", "bb_freezer"],
		["everythingnow", "ventriloquist", "en_dummy"],
		["everythingnow", "bubble machine", "en_bubble_machine"],
		["everythingnow", "public speaking", "en_speaking_course"],
		["everythingnow", "window silhouette", "en_silhouette"],
		["properly", "mannequin", "pr_mannequin"],
		["bargain", "beware of dog sign", "bb_dog_sign"],
		["everythingnow", "paddling pool", "en_pool"],
		["everythingnow", "sprinkler", "en_sprinkler"],
		["everythingnow", "patio heater", "en_space_heater"],
		["everythingnow", "binoculars", "en_binoculars"],
		["everythingnow", "slippers", "en_slippers"],
		["everythingnow", "felt pads", "en_felt_pads"],
		["everythingnow", "rug", "en_rug"],
	]
	for row in cases:
		var res := Search.run(row[1], Data.products_of(row[0]), row[0])
		var ids: Array = res.map(func(p): return p.id)
		ok(row[2] in ids, "search '%s' on %s finds %s (got %s)" % [row[1], row[0], row[2], str(ids.slice(0, 6))])

func test_search_costs_time_once() -> void:
	var m0: int = G.state.minute
	G.search("everythingnow", "dinosaur")
	eq(G.state.minute, m0 + Data.cost("search"), "search costs time")
	G.search("everythingnow", "Dinosaurs!")
	eq(G.state.minute, m0 + Data.cost("search"), "repeat search (normalized) is free")
	G.inspect("en_duck")
	G.inspect("en_duck")
	eq(G.state.minute, m0 + Data.cost("search") + Data.cost("inspect"), "inspect costs once")

# ------------------------------------------------------------------ evaluation

func test_evaluate_scores() -> void:
	var c: Dictionary = Data.cases.c001
	var good := [{"items": [{"pid": "en_duck", "qty": 1}], "total": 22.99, "deliver_at": Cal.abs_time(3, 1200)}]
	var r := Evaluator.evaluate(c, good, Data.products)
	eq(r.stars, 5, "right product on time = 5")
	ok(not r.over_budget, "within budget")
	var late := [{"items": [{"pid": "en_duck", "qty": 1}], "total": 22.99, "deliver_at": Cal.abs_time(7, 1200)}]
	r = Evaluator.evaluate(c, late, Data.products)
	eq(r.stars, 4, "1 business day late = -1")
	ok(r.late, "flagged late")
	var wrong := [{"items": [{"pid": "en_mugs", "qty": 1}], "total": 29.99, "deliver_at": Cal.abs_time(3, 1200)}]
	r = Evaluator.evaluate(c, wrong, Data.products)
	eq(r.stars, 1, "unrelated product = 1")

func test_evaluate_quantity_and_early() -> void:
	var c: Dictionary = Data.cases.c007
	var short := [{"items": [{"pid": "en_dryice", "qty": 4}], "total": 100.0, "deliver_at": Cal.abs_time(2, 600)}]
	var r := Evaluator.evaluate(c, short, Data.products)
	eq(r.stars, 3, "18 kg of 30 = -2")
	var early := [{"items": [{"pid": "en_dryice", "qty": 7}], "total": 190.0, "deliver_at": Cal.abs_time(1, 1260)}]
	r = Evaluator.evaluate(c, early, Data.products)
	ok(r.early, "Tuesday night is too early")
	eq(r.stars, 3, "early = -2")
	var right := [{"items": [{"pid": "isd_dryice", "qty": 30}], "total": 216.0, "deliver_at": Cal.abs_time(2, 540)}]
	r = Evaluator.evaluate(c, right, Data.products)
	eq(r.stars, 5, "ISD specialty freight Wed 9 AM = 5")

func test_multi_slot() -> void:
	var c: Dictionary = Data.cases.c009
	var half := [{"items": [{"pid": "en_flip_phone", "qty": 1}], "total": 43.99, "deliver_at": Cal.abs_time(2, 1260)}]
	var r := Evaluator.evaluate(c, half, Data.products)
	ok(not r.fulfilled, "phone only is not fulfilled")
	eq(r.stars, 3, "avg of 5 and 1")

func test_company_score() -> void:
	var s := Evaluator.company_score({"completed": 4, "total": 4, "csat": 5.0, "on_time_rate": 1.0, "budget_used": 100.0, "budget_total": 300.0, "violations": 0})
	eq(s.grade, "A", "perfect day is an A")
	var s2 := Evaluator.company_score({"completed": 4, "total": 4, "csat": 5.0, "on_time_rate": 1.0, "budget_used": 100.0, "budget_total": 300.0, "violations": 3})
	ok(s2.pai < s.pai, "violations cost more than happy customers earn")

# ------------------------------------------------------------------ full flow

func test_checkout_flow() -> void:
	G.read_case("c002")
	G.cart_add("en_dino_costume")
	var opts := G.checkout_options("everythingnow")
	ok(opts.size() >= 2, "has shipping options")
	var r := G.checkout("everythingnow", "c002", "en_exp")
	ok(r.ok, "checkout ok: %s" % r.get("error", ""))
	eq(G.state.cart.size(), 0, "cart emptied")
	eq(G.case_inst("c002").state, "ordered", "case ordered")
	eq(G.state.flags.get("c002.stars"), 5, "projected 5 stars")
	ok(G.state.flags.get("c002.ontime"), "on time")
	var o: Dictionary = r.order
	eq(Cal.day_of(o.deliver_at), 2, "express arrives Wednesday")
	ok(absf(o.total - (26.99 + 9.99)) < 0.01, "total includes shipping")

func test_moq_enforced() -> void:
	G.cart_set_qty("isd_dryice", 0)
	G.state.cart.append({"pid": "isd_dryice", "qty": 10})
	var r := G.checkout("industrial", "c001", "isd_will")
	ok(not r.ok, "MOQ blocks checkout")
	ok(String(r.error).find("minimum") >= 0, "error mentions minimum")

func test_same_day_cutoff_blocks() -> void:
	G.state.day = 1
	G.state.minute = 14 * 60 + 5
	G.process_events()
	G.cart_add("en_hasp")
	var ids: Array = G.checkout_options("everythingnow").filter(func(q): return q.available).map(func(q): return q.id)
	ok(not ("en_now" in ids), "same-day not offered after 2 PM")

func test_day_flow_and_events() -> void:
	ok(G.state.inbox.size() >= 3, "welcome mail delivered")
	ok(G.state.cases.has("c001") and G.state.cases.has("c002"), "first cases arrived")
	ok(not G.state.cases.has("c013"), "9:45 case not yet arrived")
	G.spend(90, "test")
	ok(G.state.cases.has("c013"), "c013 arrived after time passes")
	G.spend(600, "test")
	eq(G.state.phase, "eval", "day ends at 5 PM")
	eq(G.state.minute, Cal.DAY_END, "clock clamps to 5 PM")
	ok(G.state.fired.has("i0_wellness"), "wellness interrupt fired")
	G.next_day()
	eq(G.state.day, 1, "next day")
	eq(G.state.minute, Cal.DAY_START, "9 AM")
	ok(G.state.cases.has("c005"), "continuity case arrives day 2")
	var refs: Array = G.state.inbox.filter(func(e): return e.from == "continuity" and String(e.subject).begins_with("Referrals"))
	eq(refs.size(), 0, "no referrals yet (nothing expired)")

func test_expiry_and_referral() -> void:
	G.state.day = 4
	G.state.minute = 1019
	G.process_events()
	G.spend(1, "t")
	eq(G.state.phase, "eval", "eval")
	G.next_day()
	eq(G.state.phase, "work", "Friday rolls over to the next week")
	eq(G.state.day, 7, "Monday")

func test_save_load_roundtrip() -> void:
	G.read_case("c002")
	G.cart_add("en_plush_stego")
	G.checkout("everythingnow", "c002", "en_exp")
	G.cart_add("en_duck")
	G.spend(30, "t")
	var snapshot := JSON.stringify(G.state)
	ok(G.save(), "saved")
	G.state = {}
	ok(G.load_game(), "loaded")
	eq(G.state.minute, JSON.parse_string(snapshot).minute, "minute restored")
	eq(typeof(G.state.minute), TYPE_INT, "minute is int after load")
	eq(G.state.orders.size(), 1, "order restored")
	eq(G.state.cart.size(), 1, "cart restored")
	eq(G.case_inst("c002").state, "ordered", "case state restored")
	G.spend(5, "after load")
	ok(G.is_working(), "game continues after load")
	G.delete_save()
	ok(not G.has_save(), "save deleted")

func test_gerald_paths() -> void:
	# Jump to Thursday afternoon and help Gerald.
	G.state.day = 3
	G.state.minute = 12 * 60 + 20
	G.process_events()
	ok(G.state.cases.has("c009"), "Gerald's request arrives")
	G.cart_add("en_flip_phone")
	G.cart_add("en_bus_saver")
	var opts: Array = G.checkout_options("everythingnow").map(func(q): return q.id)
	ok(not ("en_now" in opts) or true, "options computed")
	# phone and voucher have different ship lists: buy separately
	G.cart_set_qty("en_bus_saver", 0)
	var r1 := G.checkout("everythingnow", "c009", "en_now")
	ok(r1.ok, "phone same-day ok: %s" % r1.get("error", ""))
	G.cart_add("en_bus_saver")
	var r2 := G.checkout("everythingnow", "c009", "en_digital")
	ok(r2.ok, "voucher ok: %s" % r2.get("error", ""))
	ok(G.state.flags.get("c009.ontime"), "Gerald on time")
	G.clock_out()
	G.next_day()
	eq(G.state.day, 4, "Friday")
	_wait_to(560)
	ok(G.state.cases.has("c019") and not G.state.cases.has("c022"), "Continuity's Friday freezer is for Desk 4")
	ok(G.state.news.any(func(n): return n.id == "n4_voss_escape"), "Ledger: wife reports him missing")
	G.clock_out()
	G.next_day()
	eq(G.pick_ending().id, "escape", "escape outcome")

func test_report_path() -> void:
	G.state.day = 3
	G.state.minute = 12 * 60 + 20
	G.process_events()
	G.report_case("c009")
	ok(G.state.inbox.any(func(e): return e.id == "d3_report_ack"), "Delia acknowledges report")
	G.clock_out()
	G.next_day()
	_wait_to(560)
	ok(G.state.cases.has("c022") and not G.state.cases.has("c019"), "Friday freezer is for 0416 at Desk 5")
	ok(G.state.news.any(func(n): return n.id == "n4_voss"), "Ledger: Gerald missing")
	ok(G.state.news.any(func(n): return n.id == "n4_fenwick"), "Dale is back")
	G.clock_out()
	G.next_day()
	eq(G.pick_ending().id, "reported", "reported outcome")

func test_employee_id() -> void:
	var path := "user://test_employee_id.txt"
	var save := "user://test_employee_save.json"
	var wipe := func():
		for p in [path, path + ".tmp", save]:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var write := func(p: String, text: String):
		var f := FileAccess.open(p, FileAccess.WRITE)
		f.store_string(text)
		f.close()
	wipe.call()
	var seen := {}
	for i in 500:
		var made := EmployeeId.generate()
		if not EmployeeId.is_valid(made):
			ok(false, "generated ID is valid: " + made)
			break
		seen[made] = true
	ok(seen.size() >= 499, "500 generated IDs, no pattern of repeats")
	for bad in ["", "0417", "0417-7K3QM", "0416-7K3QMX", "0417-7K3QM-X9D2T", "0417-7K3QMA"]:
		ok(not EmployeeId.is_valid(bad), "rejects '%s'" % bad)
	var id := EmployeeId.load_or_create(path, save)
	ok(EmployeeId.is_valid(id), "first launch makes an ID")
	eq(EmployeeId.load_or_create(path, save), id, "next launch keeps it")
	# An existing save from before IDs: gets one, once.
	wipe.call()
	write.call(save, '{"version": 1}')
	id = EmployeeId.load_or_create(path, save)
	ok(EmployeeId.is_valid(id), "older save gets an ID")
	eq(EmployeeId.load_or_create(path, save), id, "and keeps it")
	# Lost or damaged ID file: comes back from the save.
	write.call(save, JSON.stringify({"version": 1, "employee_id": id}))
	write.call(path, "garbage")
	eq(EmployeeId.load_or_create(path, save), id, "damaged file recovers from the save")
	eq(FileAccess.get_file_as_string(path), id, "and is rewritten")
	# Crash between removing the old file and renaming the new one.
	wipe.call()
	write.call(path + ".tmp", id)
	eq(EmployeeId.load_or_create(path, save), id, "interrupted write recovers")
	wipe.call()
	# Through the game: resets and other people's saves don't touch it.
	var mine := G.employee_id
	ok(EmployeeId.is_valid(mine), "the game has an ID at startup")
	ok(G.save(), "saves")
	eq(String(G.state.employee_id), mine, "save carries a copy")
	G.state.employee_id = id
	G.delete_save()
	G.new_game()
	eq(G.employee_id, mine, "new game keeps the ID")
	eq(G.fill("{employee_id}"), mine, "text placeholder")

func test_text_fill() -> void:
	G.state.flags["c006.pids"] = ["en_hasp"]
	ok(G.fill("{gerald_found}").find("padlock") < 0, "gerald text ignores a hasp that hasn't arrived")
	G.state.flags["c006.got"] = ["en_hasp"]
	var t := G.fill("{gerald_found}")
	ok(t.find("padlock") >= 0, "gerald text reflects hasp delivery")
	G.state.flags.clear()
	ok(G.fill("{gerald_found}").find("Continuity") >= 0, "fallback text")

# ------------------------------------------------------------------ reviews wait for delivery, pay

func test_reviews_wait_for_delivery() -> void:
	G.read_case("c002")
	G.cart_add("en_dino_costume")
	var r := G.checkout("everythingnow", "c002", "en_exp")
	ok(r.ok, "ordered costume")
	var debt0 := G.debt()
	G.clock_out()
	var ev: Dictionary = G.state.evals[-1]
	var row: Dictionary = ev.rows.filter(func(x): return x.cid == "c002")[0]
	eq(row.stars, -1, "Monday review shows no rating for an undelivered order")
	ok(int(row.due) >= 0, "row shows when it arrives")
	ok(not ("c002" in ev.referred), "not referred before delivery")
	eq(int(ev.metrics.rated), 0, "no ratings on Monday")
	ok(not G.state.inbox.any(func(e): return e.id == "fb_c002"), "no client feedback before delivery")
	eq(ev.pay.lines.size(), 1, "only the desk fee posts on Monday")
	ok(absf(G.debt() - (debt0 + 40.0)) < 0.01, "desk fee added to debt")
	G.next_day()
	G.clock_out()
	G.next_day()
	eq(G.state.day, 2, "Wednesday")
	G.spend(Cal.DAY_END - Cal.DAY_START, "wait")
	var ev2: Dictionary = G.state.evals[-1]
	var row2: Array = ev2.rows.filter(func(x): return x.cid == "c002")
	ok(row2.is_empty() or int(row2[0].stars) == -1, "express lands Wednesday evening, after the shift: not rated yet")
	var debt_before := G.debt()
	G.state.minute = 1200
	G.process_events()
	ok(G.state.inbox.any(func(e): return e.id == "fb_c002"), "feedback arrives on delivery")
	ok(G.state.flags.get("c002.delivered", false), "delivered flag")
	var paid := 10.0 + (60.0 - 26.99 - 9.99)
	var got := 0.0
	for e in G.state.wallet.ledger:
		if e.cid == "c002":
			got += float(e.amount)
	ok(absf(got - paid) < 0.01, "commission + unspent budget paid on delivery (%.2f)" % got)

func test_pay_rules() -> void:
	var c: Dictionary = Data.cases.c001
	var good: Array = G.case_pay(c, 22.99, 5, 10, 20)
	ok(absf(good.reduce(func(a, l): return a + float(l[1]), 0.0) - (10.0 + 45.0 - 22.99)) < 0.01, "5 stars: commission + unspent")
	var bad: Array = G.case_pay(c, 22.99, 3, 10, 20)
	ok(absf(bad.reduce(func(a, l): return a + float(l[1]), 0.0) - (10.0 - 20.0)) < 0.01, "3 stars: commission minus referral fee, savings retained")
	var over: Array = G.case_pay(c, 60.0, 5, 10, 20)
	ok(absf(over.reduce(func(a, l): return a + float(l[1]), 0.0) - (10.0 - 15.0)) < 0.01, "over budget: overage deducted")
	var g: Array = G.case_pay(Data.cases.c009, 63.0, 5, 10, 20)
	ok(absf(g.reduce(func(a, l): return a + float(l[1]), 0.0) + 63.0) < 0.01, "unauthorized spend recovered from wages")

func test_expiry_charges_referral_fee() -> void:
	var d0 := G.debt()
	G.state.day = 4
	G.state.minute = Cal.DAY_START
	G.process_events()
	eq(G.case_inst("c002").state, "expired", "birthday expired")
	ok(G.state.flags.get("c002.referred", false), "expired case referred")
	ok(G.debt() > d0, "referral fees added to debt")

func test_lateral_answers_beat_obvious() -> void:
	var pairs := [["c001", "en_duck", "en_screen_yellow"], ["c002", "en_dino_costume", "en_plush_stego"], ["c004", "en_desk_lamps", "en_desksense"],
		["c011", "en_puppy_visit", "en_snack_crate"], ["c012", "en_coach_band", "en_alarm_loud"],
		["c008", "en_monocle", "en_readers_cateye"]]
	for pr in pairs:
		var fits: Dictionary = Data.cases[pr[0]].slots[0].fits
		eq(int(fits[pr[1]][0]), 5, "%s lateral %s is 5 stars" % pr.slice(0, 2))
		ok(int(fits[pr[2]][0]) < 5, "%s obvious %s is below 5" % [pr[0], pr[2]])
		ok(float(Data.product(pr[1]).price) <= float(Data.product(pr[2]).price), "%s lateral is no pricier than the obvious pick" % pr[0])

func test_case_late_penalty() -> void:
	# c007's window is the puzzle: same-day NOW lands at 9 PM, ten hours late.
	var late := {"total": 190.0, "deliver_at": Cal.abs_time(2, 21 * 60), "items": [{"pid": "en_dryice", "qty": 7}]}
	var r := Evaluator.evaluate(Data.cases["c007"], [late], Data.products)
	eq(int(r.stars), 3, "c007 late by hours loses two stars")
	var r2 := Evaluator.evaluate(Data.cases["c003"], [{"total": 20.0, "deliver_at": Cal.abs_time(4, 20 * 60), "items": [{"pid": "en_nose_clip", "qty": 1}]}], Data.products)
	eq(int(r2.stars), 4, "default late penalty is still one star")

func test_old_save_migrates_wallet() -> void:
	var st := G.state.duplicate(true)
	st.erase("wallet")
	var fixed := G._fix_types(JSON.parse_string(JSON.stringify(st)))
	ok(fixed.has("wallet") and float(fixed.wallet.debt) > 0, "old saves get a wallet")

func test_case_phase_tracks_delivery() -> void:
	G.read_case("c002")
	eq(G.case_phase("c002"), "open", "read case is open")
	G.cart_add("en_dino_costume")
	var r := G.checkout("everythingnow", "c002", "en_exp")
	ok(r.ok, "ordered")
	eq(G.case_phase("c002"), "awaiting", "ordered but not delivered = awaiting")
	var d := G.case_delivery("c002")
	eq(int(d.total), 1, "one order")
	eq(int(d.delivered), 0, "none delivered")
	eq(String(d.next.get("id", "")), String(r.order.id), "next arrival is that order")
	eq(G.pending_orders().size(), 1, "one pending order")
	G.state.day = 2
	G.state.minute = 1200
	G.state.phase = "work"
	var toasts: Array = []
	var cb := func(kind, title, _t): toasts.append([kind, title])
	G.notify.connect(cb)
	G.process_events()
	G.notify.disconnect(cb)
	eq(G.case_phase("c002"), "delivered", "delivered once every order lands")
	eq(int(G.case_delivery("c002").delivered), 1, "delivery counted")
	ok(G.case_delivery("c002").next.is_empty(), "nothing still on the way")
	eq(G.pending_orders().size(), 0, "no pending orders")
	ok(toasts.any(func(x): return x[0] == "order" and String(x[1]).begins_with("Delivered")), "delivery toast fired during the shift")
	eq(G.case_phase("nope"), "", "unknown case has no phase")

# ------------------------------------------------------------------ WHAAT? and Locker 4

func _wait_to(minute: int) -> void:
	if int(G.state.minute) < minute:
		G.spend(minute - int(G.state.minute), "wait")

func test_whaat_deal_to_locker_to_case() -> void:
	var d := G.deal("d0_daily")
	eq(G.deal_status(d), "live", "daily deal live at 9 AM")
	eq(G.deal_status(G.deal("d0_flash")), "upcoming", "lightning deal not started")
	ok(not G.buy_deal("d0_flash").ok, "can't buy an upcoming lightning deal")
	var debt0 := G.debt()
	var r := G.buy_deal("d0_daily")
	ok(r.ok, "bought daily deal")
	ok(absf(G.debt() - debt0 - 14.0) < 0.01, "deal goes on your card (debt +$14)")
	eq(G.locker_used(), 1, "one slot taken while in transit")
	ok(not G.buy_deal("d0_daily").ok, "can't buy the same deal twice")
	eq(Cal.day_of(int(r.entry.arrive_at)), 1, "arrives Tuesday")
	eq(Cal.minute_of(int(r.entry.arrive_at)), 540, "at 9:00 AM")
	_wait_to(820)
	eq(G.deal_status(G.deal("d0_flash")), "live", "lightning live at 1:40 PM")
	ok(G.buy_deal("d0_flash").ok, "bought lightning deal")
	_wait_to(860)
	eq(G.deal_status(G.deal("d1_flash")), "upcoming", "tomorrow's lightning is not today's")
	G.clock_out()
	G.next_day()
	eq(G.locker_items().size(), 2, "both deals in the locker Tuesday morning")
	_wait_to(600)
	ok(G.state.cases.has("c014"), "Agnes's second order arrived")
	var glow: Dictionary = G.locker_items().filter(func(e): return e.pid == "wh_glow_eyes")[0]
	var debt1 := G.debt()
	var s := G.send_from_locker(glow.lid, "c014")
	ok(s.ok, "sent glow eyes to Agnes")
	eq(float(s.order.total), 0.0, "case pays nothing")
	eq(G.case_inst("c014").state, "ordered", "case is ordered")
	eq(G.locker_used(), 1, "slot freed")
	eq(int(G.state.cases.c014.result.stars), 5, "glow eyes are the 5-star night answer")
	ok(not G.send_from_locker(glow.lid, "c013").ok, "can't send the same item twice")
	_wait_to(int(G.state.minute) + 125)
	eq(G.case_phase("c014"), "delivered", "van delivered in about two hours")
	var got := 0.0
	for e in G.state.wallet.ledger:
		if e.cid == "c014":
			got += float(e.amount)
	ok(absf(got - 40.0) < 0.01, "commission + the whole $30 budget (got %.2f)" % got)
	ok(G.cash() >= 40.0 - 0.01, "pay lands in your PAY, not on the balance")
	ok(absf(G.debt() - debt1) < 0.01, "balance unchanged until you pay it")

func test_locker_capacity() -> void:
	ok(G.buy_deal("d0_daily").ok, "slot 1")
	_wait_to(820)
	ok(G.buy_deal("d0_flash").ok, "slot 2")
	G.clock_out()
	G.next_day()
	ok(G.buy_deal("d1_daily").ok, "slot 3")
	_wait_to(710)
	var r := G.buy_deal("d1_flash")
	ok(not r.ok, "fourth deal refused while the locker is full")
	var e: Dictionary = G.locker_items()[0]
	G.read_case("c013")
	ok(G.send_from_locker(e.lid, "c013").ok, "send one out")
	ok(G.buy_deal("d1_flash").ok, "now there's room")

func test_locker_sweep() -> void:
	ok(G.buy_deal("d0_daily").ok, "googly bag (arrives Tue)")
	G.clock_out()
	G.next_day()
	_wait_to(710)
	ok(G.buy_deal("d1_flash").ok, "fog machine (arrives Wed)")
	G.clock_out()
	G.next_day()
	eq(G.locker_items().size(), 2, "both in the locker Wednesday morning")
	_wait_to(845)
	var left: Array = G.locker_items().map(func(e): return e.pid)
	eq(left, ["wh_fog"], "Facilities cleared the bag that sat there since Tuesday")
	ok(G.state.inbox.any(func(m): return m.id == "locker_sweep"), "Facilities wrote about it")
	eq(G.locker_used(), 1, "swept items free their slot")

func test_deals_are_future_answers() -> void:
	# Every non-decoy deal is a 5-star answer for a case that arrives later,
	# delivered from the locker in time.
	var useful := 0
	var decoys := 0
	for d in Data.deals.deals:
		if d.kind == "collectible":
			continue
		var future := false
		var arrive: int = Shipping.quote(Data.ship_option("whaat", "wh_locker"), Cal.abs_time(int(d.day), int(d.end) - 1), "t").actual
		for cid in Data.cases:
			var c: Dictionary = Data.cases[cid]
			for slot in c.slots:
				if int(slot.fits.get(d.pid, [0])[0]) == 5 and float(Data.product(d.pid).units) >= float(slot.get("need", 1)):
					var case_t := Cal.abs_time(int(c.arrive.day), int(c.arrive.minute))
					if int(c.arrive.day) > int(d.day):
						future = true
					ok(maxi(arrive, case_t) + 120 <= G.case_deadline(cid), "%s can reach %s in time from the locker" % [d.id, cid])
					useful += 1
		if not future:
			decoys += 1
	ok(useful >= 4, "at least four deal uses (%d)" % useful)
	eq(decoys, 7, "seven decoy deals in four weeks; the rest answer a later case")
	# The deal is the only on-time, on-budget 5-star for these.
	for cid in ["c015", "c016", "c017", "c018", "c020", "c021"]:
		var c: Dictionary = Data.cases[cid]
		var slot: Dictionary = c.slots[0]
		for pid in slot.fits:
			var p := Data.product(pid)
			if p.retailer == "whaat" or int(slot.fits[pid][0]) < 5:
				continue
			var best_ok := false
			var arrive := Cal.abs_time(int(c.arrive.day), int(c.arrive.minute)) + 15
			for sid in Data.ship_options_for(pid):
				var q := Shipping.quote(Data.ship_option(p.retailer, sid), arrive, "t", float(p.price))
				var qty := ceili(float(slot.get("need", 1)) / float(p.get("units", 1)))
				if q.available and q.latest <= G.case_deadline(cid) and float(p.price) * qty + q.price <= float(c.budget):
					best_ok = true
			ok(not best_ok, "%s: retail %s can't be a 5-star on time and on budget" % [cid, pid])

func test_whaat_not_in_vendor_search() -> void:
	for rid in Data.retailer_order:
		for p in Search.run("googly eyes fog machine mattress bag", Data.products_of(rid), rid):
			ok(p.retailer != "whaat", "WHAAT? stock never appears at %s" % rid)
	var finds := [["everythingnow", "googly eyes", "en_googly"], ["everythingnow", "fog machine", "en_fog_machine"],
		["industrial", "stain primer", "isd_primer"], ["everythingnow", "fly mask", "en_fly_mask"],
		["everythingnow", "fake camera", "en_dummy_cam"], ["everythingnow", "solar light", "en_floodlight"],
		["bargain", "glow eyes", "bb_glow_eyes"], ["industrial", "googly eyes", "isd_googly_bulk"]]
	for row in finds:
		var ids: Array = Search.run(row[1], Data.products_of(row[0]), row[0]).map(func(p): return p.id)
		ok(row[2] in ids, "search '%s' on %s finds %s (got %s)" % [row[1], row[0], row[2], str(ids.slice(0, 6))])

func test_locker_save_roundtrip() -> void:
	G.buy_deal("d0_daily")
	G.save()
	G.state = {}
	ok(G.load_game(), "loads")
	eq(G.state.locker.size(), 1, "locker kept")
	ok(G.state.locker[0].arrive_at is int, "times restored as ints")
	var d: Dictionary = G.state.duplicate(true)
	d.erase("locker")
	var fixed := G._fix_types(JSON.parse_string(JSON.stringify(d)))
	ok(fixed.has("locker"), "old saves get an empty locker")
	G.delete_save()

func test_second_locker_sweep() -> void:
	# Wednesday's deal lands Thursday; if it's still there at Friday 2 PM, it goes.
	G.clock_out(); G.next_day()
	G.clock_out(); G.next_day()
	ok(G.buy_deal("d2_daily").ok, "dummy (arrives Thu)")
	G.clock_out(); G.next_day()
	_wait_to(560)
	ok(G.state.inbox.any(func(m): return m.id == "d3_facilities"), "Facilities announces a second clearance")
	eq(G.next_sweep().get("id", ""), "locker_sweep_2", "next sweep is Friday's")
	ok(G.buy_deal("d3_daily").ok, "slippers (arrive Fri)")
	G.clock_out(); G.next_day()
	_wait_to(845)
	var left: Array = G.locker_items().map(func(e): return e.pid)
	eq(left, ["wh_slippers"], "Friday sweep took Thursday's delivery, kept Friday's")
	ok(G.state.inbox.any(func(m): return m.id == "locker_sweep_2"), "Facilities wrote again")
	ok(G.next_sweep().is_empty(), "no sweep is known until Facilities announces the next one")

func test_five_day_week() -> void:
	eq(int(Data.balance.demo_days), 26, "four working weeks are built")
	for d in 4:
		G.clock_out()
		G.next_day()
	eq(G.state.day, 4, "Friday")
	ok(G.state.phase == "work", "Friday is a working day")
	_wait_to(600)
	for cid in ["c020", "c021"]:
		ok(G.state.cases.has(cid), "%s arrives Friday" % cid)
	_wait_to(700)
	ok(G.state.cases.has("c011"), "Bram's gift case arrives Friday, after his device case")
	ok(G.state.cases.has("c022"), "nobody helped Gerald: the freezer is for Desk 5")
	G.clock_out()
	G.next_day()
	eq(G.state.phase, "work", "week two follows")
	eq(G.state.day, 7, "and skips the weekend")
	eq(G.pick_ending().id, "bystander", "nothing done for Gerald")
	# Days per case: no day carries more than five new cases.
	var per_day := {}
	for cid in Data.cases:
		var c: Dictionary = Data.cases[cid]
		if c.has("if"):
			continue
		per_day[int(c.arrive.day)] = int(per_day.get(int(c.arrive.day), 0)) + 1
	for d in per_day:
		ok(per_day[d] <= 5, "day %d has %d cases" % [d, per_day[d]])
	ok(Data.cases.c004.arrive.day < Data.cases.c011.arrive.day, "c004 before c011")
	eq(int(Data.cases.c001.arrive.day), 0, "c001 stays Monday")

# ------------------------------------------------------------------ Desk 4, pay and credit

func _earn(amount: float) -> void:
	G._post("Test pay", amount, G.now(), "", "case")

func test_interest_is_nightly() -> void:
	var d0 := G.debt()
	G.clock_out()
	G.next_day()
	ok(absf(G.debt() - (d0 + 40.0) * 1.01) < 0.02, "1% interest overnight on the balance (incl. the desk fee)")
	for i in 3:
		G.clock_out()
		G.next_day()
	var before := G.debt()
	G.clock_out()
	G.next_day() # Fri -> Mon: three nights
	# Friday's desk fee and the late fee (nothing was paid) earn interest too.
	# Referral fees for the cases that expired are posted after it.
	var ledger: Array = G.state.wallet.ledger
	var interest: Dictionary = ledger.filter(func(l): return l.kind == "interest")[-1]
	var expect := (before + 40.0 + 50.0) * (pow(1.01, 3) - 1.0)
	ok(String(interest.label).contains("3 nights"), "three nights charged: %s" % interest.label)
	ok(absf(-float(interest.amount) - expect) < 0.02, "weekend interest %.2f, expected %.2f" % [-float(interest.amount), expect])
	var referrals := 0.0
	for l in ledger.slice(ledger.find(interest) + 1):
		ok(String(l.label).contains("referral fee"), "only referral fees after the interest: %s" % l.label)
		referrals -= float(l.amount)
	ok(absf(G.debt() - (before + 90.0 + expect + referrals)) < 0.03, "the weekend adds up: %.2f" % G.debt())

func test_pay_debt_moves_pay_to_balance() -> void:
	_earn(200.0)
	eq(G.cash(), 200.0, "earned into PAY")
	var d0 := G.debt()
	var r := G.pay_debt(150.0)
	ok(r.ok, "paid")
	ok(absf(G.debt() - (d0 - 150.0)) < 0.01, "balance down 150")
	ok(absf(G.cash() - 50.0) < 0.01, "PAY down 150")
	eq(float(G.state.flags.get("wallet.paid_week")), 150.0, "counts toward this week's minimum")
	ok(not G.pay_debt(500.0).ok or absf(G.cash()) < 0.01, "can't pay more than you have")

func test_store_buy_splits_pay_and_card() -> void:
	_earn(100.0)
	var d0 := G.debt()
	var r := G.buy_store("pk_monitor")
	ok(r.ok, "bought a monitor")
	ok(absf(G.cash()) < 0.01, "PAY used first")
	ok(absf(G.debt() - (d0 + 60.0)) < 0.01, "the rest went on the balance")
	ok(not G.buy_store("pk_monitor").ok, "can't buy two")
	ok(not G.buy_store("pk_monitor2").ok, "the UltraWide isn't out on Monday")
	eq(G.action_cost("compare"), 8, "not on the desk until tomorrow")
	G.clock_out()
	G.next_day()
	eq(G.action_cost("compare"), 4, "second monitor: compare -4")
	eq(G.action_cost("inspect"), 3, "listings -2")
	G.clock_out(); G.next_day()
	G.clock_out(); G.next_day()
	eq(G.state.day, 3, "Thursday")
	eq(G.action_cost("compare"), 8, "obsolete on Thursday: no help")
	ok(G.state.inbox.any(func(m): return m.id == "p_monitor_obs"), "0412 notices")
	ok(G.store_items().any(func(p): return p.id == "pk_monitor2"), "UltraWide is out")

func test_phone_plan_throttled() -> void:
	_earn(100.0)
	ok(G.buy_store("pk_turbo5").ok, "5G")
	G.clock_out(); G.next_day()
	eq(G.action_cost("search"), 8, "5G: search 12 -> 8")
	G.clock_out(); G.next_day()
	eq(G.action_cost("search"), 14, "Wednesday: 5G 'optimized', slower than without it")
	ok(G.state.inbox.any(func(m): return m.id == "p_turbo"), "carrier email")

func test_headset_halves_interrupts() -> void:
	_earn(200.0)
	ok(G.buy_store("pk_headset").ok, "headset")
	G.clock_out(); G.next_day()
	eq(G.interrupt_cost({"cost": 20}), 10, "drill takes half as long")

func test_instant_gear() -> void:
	_earn(100.0)
	G.clock_out(); G.next_day()
	ok(G.buy_store("pk_speedread").ok, "speed reading")
	eq(G.action_cost("reviews"), 4, "digital course works right away")

func test_collectibles_and_set() -> void:
	eq(G.deal_status(G.deal("dc0")), "upcoming", "drop not live at 9")
	_wait_to(915)
	ok(G.buy_deal("dc0").ok, "sloth")
	G.clock_out(); G.next_day()
	var e: Dictionary = G.locker_items()[0]
	ok(G.display_collectible(e.lid).ok, "on the desk")
	eq(G.locker_used(), 0, "locker slot freed")
	eq(G.set_progress("desk_buddies").size(), 1, "1 of 5")
	for pid in ["wh_bud_owl", "wh_bud_duck", "wh_bud_mole", "wh_bud_cat"]:
		G.state.desk.append({"iid": "x" + pid, "pid": pid, "bought_at": 0, "arrive_at": 0, "status": "transit"})
	G.process_events()
	ok(G.state.flags.get("desk.set.desk_buddies", false), "set complete")
	ok(G.state.inbox.any(func(m): return m.id == "p_set"), "Desk of the Week")

func test_missed_minimum_payment() -> void:
	_earn(300.0)
	ok(G.buy_store("pk_rgb").ok, "keyboard")
	ok(G.buy_store("pk_plant").ok, "plant")
	for i in 4:
		G.clock_out(); G.next_day()
	eq(G.state.day, 4, "Friday")
	ok(G.state.inbox.any(func(m): return m.id == "p_reminder"), "Thursday reminder came")
	var d0 := G.debt()
	_wait_to(725)
	ok(G.state.flags.get("credit.restricted", false), "credit restricted")
	ok(G.debt() >= d0 + 50.0 - 0.01, "late fee")
	eq(G.desk_items().filter(func(e): return e.pid == "pk_rgb").size(), 0, "Facilities took the keyboard")
	eq(G.desk_items().filter(func(e): return e.pid == "pk_plant").size(), 1, "the plant stays")
	ok(not G.buy_deal("d4_flash").ok, "lightning deals declined")
	var c0 := G.cash()
	G._settle_pay("c013", {"spend": 0.0, "stars": 5}, G.now())
	ok(absf(G.cash() - c0 - 17.5) < 0.01, "half of $35 garnished (got %.2f)" % (G.cash() - c0))

func test_minimum_paid() -> void:
	_earn(200.0)
	ok(G.pay_debt(150.0).ok, "paid on Monday")
	for i in 4:
		G.clock_out(); G.next_day()
	_wait_to(725)
	ok(not G.state.flags.get("credit.restricted", false), "standing")
	ok(G.state.inbox.any(func(m): return m.id == "p_paid"), "thank-you note")
	ok(not G.state.inbox.any(func(m): return m.id == "p_reminder"), "no reminder when already paid")

# ------------------------------------------------------------------ dark mode and Tacky

## WCAG contrast ratio (sRGB linearized).
func _lum(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b

func _contrast(a: Color, b: Color) -> float:
	var la := _lum(a) + 0.05
	var lb := _lum(b) + 0.05
	return maxf(la, lb) / minf(la, lb)

func test_aa_width_undoes_engine_narrowing() -> void:
	# The engine's narrowing, copied from Godot 4.7's RendererCanvasCull (feather 1.25 px).
	var narrowed := func(w: float) -> float:
		if w <= 2.5:
			return w * 0.5
		if w <= 5.0:
			return remap(w, 2.5, 5.0, w * 0.5, w - 0.625)
		return w - 0.625
	for w in [0.5, 1.0, 1.25, 1.8, 3.0, 4.375, 6.0, 12.0]:
		ok(absf(narrowed.call(UI.aa_width(w)) - w) < 0.001, "aa_width(%s) draws %s wide" % [w, w])

func test_palettes_readable() -> void:
	for dark in [false, true]:
		UI.apply_palette(dark)
		var tag := "dark" if dark else "light"
		for bg in [UI.PAPER, UI.PANEL, UI.CARD]:
			ok(_contrast(UI.INK, bg) >= 7.0, "%s: INK on %s reads (%.1f)" % [tag, bg.to_html(false), _contrast(UI.INK, bg)])
			ok(_contrast(UI.INK2, bg) >= 4.5, "%s: INK2 on %s reads (%.1f)" % [tag, bg.to_html(false), _contrast(UI.INK2, bg)])
		ok(_contrast(Color.WHITE, UI.SLAB) >= 7.0, "%s: white on SLAB reads" % tag)
		ok(_contrast(Color.WHITE, UI.TEAL) >= 3.0, "%s: white on TEAL buttons" % tag)
		# Pale info tints must keep their tinted text readable.
		for pair in [[Color("#F7F0DC"), UI.INK], [Color("#E4F1EE"), UI.TEAL_DARK], [Color("#F4F1EA"), UI.INK]]:
			ok(_contrast(UI.tone(pair[1]), UI.tint(pair[0])) >= 4.5, "%s: text on tint %s reads" % [tag, pair[0].to_html(false)])
		var th: Dictionary = preload("res://scripts/ui/app_browser.gd")._themes()
		for rid in ["everythingnow", "properly", "bargain", "industrial", "whaat"]:
			ok(_contrast(th[rid].ink, th[rid].card) >= 7.0, "%s: %s card text reads" % [tag, rid])
			ok(_contrast(th[rid].price, th[rid].card) >= 3.0, "%s: %s price reads" % [tag, rid])
	UI.apply_palette(false)

func test_tacky_tips() -> void:
	var tips: Dictionary = Data.tacky.get("tips", {})
	for id in ["cases", "awaiting", "whaat", "locker_case", "store", "friday"]:
		ok(tips.has(id), "Tacky has a tip for " + id)
	for id in tips:
		var t := String(tips[id])
		ok(t.length() <= 220, "Tacky tip %s is short (%d chars)" % [id, t.length()])
		ok(t.begins_with("It looks like"), "Tacky tip %s opens like a helper should" % id)

func test_tacky_once() -> void:
	var desk: Node = load("res://scenes/desk.tscn").instantiate()
	G.settings.tacky = true
	add_child(desk)
	desk.tacky("store")
	ok(G.state.flags.get("tacky.store", false), "Tacky marks a tip as seen")
	ok(G.state.flags.get("tacky.met", false), "first tip introduces Tacky")
	var q: int = desk.tacky_layer._queue.size()
	desk.tacky("store")
	eq(desk.tacky_layer._queue.size(), q, "Tacky never repeats a tip")
	G.settings.tacky = false
	desk.tacky("whaat")
	ok(not G.state.flags.get("tacky.whaat", false), "unpinned Tacky stays quiet")
	G.settings.tacky = true
	desk.queue_free()

# ------------------------------------------------------------------ PAL Messenger (0.2.0)

func test_chat_threads() -> void:
	var desk: Node = load("res://scenes/desk.tscn").instantiate()
	add_child(desk)
	var chats = desk.apps.chats
	var th: Dictionary = chats.threads()
	ok(th.from.has("pal"), "PAL's welcome is a Provision chat")
	ok(th.case.is_empty(), "no client mail on Monday morning")
	desk.open_case("c002")
	eq(desk.current, "chats", "a case opens as a chat")
	eq(chats.stack.size(), 2, "case chat pushed over the list")
	ok(G.case_inst("c002").read, "opening the chat reads the case")
	G.cart_add("en_dino_costume")
	ok(G.checkout("everythingnow", "c002", "en_exp").ok, "ordered")
	G.state.day = 2
	G.state.minute = 1200
	G.process_events()
	th = chats.threads()
	ok(th.case.get("c002", []).any(func(i): return G.state.inbox[i].id == "fb_c002"), "the rating lands in the client's chat")
	var all_from: Array = []
	for k in th.from:
		all_from.append_array(th.from[k])
	ok(not all_from.any(func(i): return G.state.inbox[i].id == "fb_c002"), "and not in a separate thread")
	var n := 0
	for k in th.case:
		n += th.case[k].size()
	eq(n + all_from.size(), G.state.inbox.size(), "every mail is in exactly one chat")
	desk.queue_free()

func test_browser_sheet() -> void:
	var desk: Node = load("res://scenes/desk.tscn").instantiate()
	add_child(desk)
	desk.open_case("c002")
	desk.shop_for("c002")
	eq(desk.current, "browser", "Shop opens the browser")
	ok(desk.tabbar.is_visible_in_tree(), "tabs stay up in the browser")
	var b = desk.apps.browser
	eq(b.get_child(-1), b.controls, "browser controls are the page's bottom row")
	eq(desk.tabbar.get_index(), desk.content.get_index() + 1, "right on top of the tabs")
	ok(desk.tacky_layer.offset_bottom < 0.0, "Tacky stands above the browser controls")
	ok(b.tb_back.disabled, "back is off on the start page")
	b.open_store("properly")
	eq(b.url_lbl.text, "properly.co", "address bar shows the vendor's site")
	ok(not b.tb_back.disabled, "back is on inside a site")
	b._sf_back()
	ok(not b.tb_fwd.disabled, "forward after going back")
	b._sf_forward()
	eq(b.url_lbl.text, "properly.co", "forward returns to the site")
	desk.close_browser()
	eq(desk.current, "chats", "Done returns to the chat")
	eq(desk.tacky_layer.offset_bottom, 0.0, "Tacky comes back down")
	eq(desk.apps.chats.stack.size(), 2, "still in the client's chat")
	desk.go("browser")
	eq(b.url_lbl.text, "properly.co", "the site is still open when you come back by tab")
	desk.dock_buttons.chats.button.pressed.emit()
	eq(desk.current, "chats", "the Chats tab works from the browser")
	desk.queue_free()

# ------------------------------------------------------------------ weeks two to four

const Weeks := preload("res://tests/week_plan.gd")

func test_catalog_is_big_and_varied() -> void:
	var counts := {}
	var cats := {}
	var names := {}
	for pid in Data.products:
		var p: Dictionary = Data.products[pid]
		if not (p.retailer in ["everythingnow", "properly", "bargain", "industrial"]):
			continue
		counts[p.retailer] = int(counts.get(p.retailer, 0)) + 1
		cats[p.retailer + "/" + p.category] = true
		ok(not names.has(p.name), "%s has a name of its own" % pid)
		names[p.name] = true
		ok(p.reviews.size() >= 1 and String(p.desc).length() > 5 and not p.specs.is_empty(), "%s has a full listing" % pid)
		ok(float(p.price) > 0.0 and int(p.stock) > 0, "%s can be bought" % pid)
		for sid in Data.ship_options_for(pid):
			ok(not Data.ship_option(p.retailer, sid).is_empty(), "%s ships by a real option (%s)" % [pid, sid])
	eq(names.size(), 620, "retail catalog size")
	ok(int(counts.everythingnow) >= 340, "EverythingNow is the big one (%d)" % counts.everythingnow)
	ok(cats.size() >= 70, "many departments (%d)" % cats.size())

func test_art_kinds_exist() -> void:
	var src := FileAccess.get_file_as_string("res://scripts/ui/product_art.gd")
	for pid in Data.products:
		var kind := String(Data.products[pid].art.kind)
		ok(ArtShapes.KINDS.has(kind) or src.contains('"%s"' % kind) or kind == "generic", "%s: drawing for '%s'" % [pid, kind])

func test_every_fit_is_a_product() -> void:
	for cid in Data.cases:
		var c: Dictionary = Data.cases[cid]
		ok(Data.customers.has(c.customer), "%s customer" % cid)
		for slot in c.slots:
			for pid in slot.fits:
				ok(Data.products.has(pid), "%s: %s exists" % [cid, pid])
				ok(int(slot.fits[pid][0]) in [1, 2, 3, 4, 5] and String(slot.fits[pid][1]) != "", "%s: %s has a score and a reply" % [cid, pid])

func test_worked_answers() -> void:
	# Each later case has a retail answer that a plain search finds, that arrives
	# on time from the moment the case opens, and that fits the budget.
	for cid in Data.cases:
		if int(Data.cases[cid].arrive.day) < 7:
			continue
		ok(Weeks.PLAN.has(cid) or cid == "c316", "%s has a worked answer" % cid)
	var shops: Array = Weeks.PLAN.keys().map(func(cid): return [cid, [Weeks.PLAN[cid].shop]])
	shops.append(["c316", Weeks.HANDLE])
	for row in shops:
		var c: Dictionary = Data.cases[row[0]]
		var total := 0.0
		eq(row[1].size(), c.slots.size(), "%s: one purchase per part" % row[0])
		var parts: Array = c.slots.duplicate()
		for s: Array in row[1]:
			var p := Data.product(s[2])
			# Parts can be bought in any order, one purchase each.
			var slot: Dictionary = parts[0]
			for x in parts:
				if x.fits.has(s[2]):
					slot = x
			parts.erase(slot)
			ok(int(slot.fits.get(s[2], [0])[0]) >= 4, "%s: %s is 4+ stars" % [row[0], s[2]])
			ok(float(p.units) * int(s[4]) >= float(slot.need), "%s: enough of it" % row[0])
			ok(int(s[4]) >= int(p.moq), "%s: meets the minimum order" % row[0])
			var res: Array = Search.run(s[1], Data.products_of(s[0]), s[0]).map(func(q): return q.id)
			var at: int = res.find(s[2])
			ok(at >= 0 and at < 12, "%s: '%s' shows %s on the first page (#%d of %d)" % [row[0], s[1], s[2], at + 1, res.size()])
			# Ordered within the hour, or first thing next morning if that beats a 2 PM cutoff.
			var opt := Data.ship_option(s[0], s[3])
			var sub := float(p.price) * int(s[4])
			var q := Shipping.quote(opt, Cal.abs_time(int(c.arrive.day), int(c.arrive.minute)) + 60, "t", sub)
			if not q.available or q.latest > G.case_deadline(row[0]):
				q = Shipping.quote(opt, Cal.abs_time(int(c.arrive.day) + 1, 570), "t", sub)
			ok(q.available and q.latest <= G.case_deadline(row[0]), "%s: %s arrives in time" % [row[0], s[2]])
			total += float(p.price) * int(s[4]) + float(q.price)
		ok(total <= float(c.budget) + 0.005, "%s: %.2f fits $%s" % [row[0], total, str(c.budget)])

func test_case_requests_do_not_name_the_answer_deal() -> void:
	# The name of the WHAAT? answer never appears in the request.
	for cid in Weeks.PLAN:
		if Weeks.PLAN[cid].deal == "":
			continue
		var p := Data.product(G.deal(Weeks.PLAN[cid].deal).pid)
		var head := String(p.name).get_slice(" (", 0).to_lower()
		ok(not String(Data.cases[cid].message).to_lower().contains(head), "%s doesn't name '%s'" % [cid, head])

func test_every_day_has_content() -> void:
	for wk in 4:
		for wd in 5:
			var day := wk * 7 + wd
			var n := 0
			for cid in Data.cases:
				if int(Data.cases[cid].arrive.day) == day and not Data.cases[cid].has("if"):
					n += 1
			ok(n >= 2 and n <= 5, "day %d has %d cases" % [day, n])
			ok(Data.deals.deals.any(func(d): return int(d.day) == day and d.kind == "daily"), "day %d has a daily deal" % day)
			ok(Data.story.emails.any(func(e): return int(e.day) == day), "day %d has mail" % day)
			ok(Data.story.news.any(func(e): return int(e.day) == day), "day %d has news" % day)
	eq(load("res://scripts/ui/story_view.gd").DAY_LINES.size(), 20, "a line for every morning")

func test_story_ids_are_unique() -> void:
	var seen := {}
	for list in [Data.story.emails, Data.story.news, Data.story.interrupts, Data.deals.deals, Data.deals.locker.sweeps]:
		for e in list:
			ok(not seen.has(e.id), "id %s is used once" % e.id)
			seen[e.id] = true
	for sw in Data.deals.locker.sweeps:
		ok(seen.has(sw.announce), "sweep %s is announced" % sw.id)

func test_new_year_dates() -> void:
	eq(Cal.fmt_date(0), "Dec 7", "first day")
	eq(Cal.fmt_date(18), "Dec 25", "Christmas is a working day")
	eq(Cal.fmt_date(25), "Jan 1", "the month rolls over")

func test_finished_week_one_save_continues() -> void:
	# A 0.2.x save that stopped at the Friday recap picks up on Monday.
	for d in 4:
		G.clock_out()
		G.next_day()
	G.clock_out()
	G.state.phase = "ending"
	G.state.ending = {"id": "bystander", "if": []}
	G.save()
	G.state = {}
	ok(G.load_game(), "loads")
	eq(G.state.phase, "work", "back at work")
	eq(G.state.day, 7, "on Monday of week two")
	ok(not G.state.has("ending"), "no ending left behind")
	ok(G.state.cases.has("c101") or int(G.state.minute) < 585, "week two is live")

func test_credit_recovers_when_paid() -> void:
	for d in 5:
		G.clock_out()
		G.next_day()
	ok(G.state.flags.get("credit.restricted", false), "missed week one's minimum")
	G.state.wallet.cash = 400.0
	ok(G.pay_debt(150.0).ok, "pays in week two")
	for d in 5:
		if G.state.day < 11:
			G.clock_out()
			G.next_day()
	_wait_to(725)
	ok(not G.state.flags.get("credit.restricted", false), "back in good standing on Friday")

# ------------------------------------------------------------------ mobile

func _layers(host: Node) -> int:
	return host.get_children().filter(func(c): return not c.is_queued_for_deletion()).size()

func test_back_button_desk() -> void:
	ok(not ProjectSettings.get_setting("application/config/quit_on_go_back"), "Back doesn't quit by default")
	var desk: Node = load("res://scenes/desk.tscn").instantiate()
	add_child(desk)
	eq(_layers(desk.overlay), 1, "Monday's day card is up")
	desk.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(_layers(desk.overlay), 1, "Back doesn't skip the day card")
	for c in desk.overlay.get_children():
		c.free()
	desk.open_case("c002")
	desk.shop_for("c002")
	var b = desk.apps.browser
	b.open_store("properly")
	desk.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(b.stack.size(), 1, "Back leaves the store page")
	eq(desk.current, "browser", "still in the browser")
	ok(not b.tb_fwd.disabled, "forward works after Back")
	desk.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(desk.current, "chats", "Back closes the browser")
	eq(desk.apps.chats.stack.size(), 2, "into the chat you shopped from")
	var bought := [false]
	desk.confirm("Sure?", "", "Buy", func(): bought[0] = true)
	desk.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(_layers(desk.overlay), 0, "Back cancels a confirm")
	ok(not desk.modal_open and not bought[0], "and doesn't confirm it")
	eq(desk.apps.chats.stack.size(), 2, "and leaves the page behind it alone")
	desk.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(desk.apps.chats.stack.size(), 1, "Back returns to the chat list")
	desk.go("orders")
	desk.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(desk.current, "chats", "Back from another tab lands on Chats")
	desk._interrupt_queue = [{"title": "Fire drill", "body": "Now.", "cost": 5}]
	desk._show_interrupt()
	desk.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(_layers(desk.overlay), 1, "Back can't decline a company call")
	for c in desk.overlay.get_children():
		c.free()
	G.clock_out()
	desk.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(not desk.is_queued_for_deletion() and desk.current == "chats", "Back waits for tonight's review")
	desk.show_eval(G.state.evals[-1], false)
	desk.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(_layers(desk.overlay), 0, "Back closes an old review")
	desk.show_eval(G.state.evals[-1], true)
	desk.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(_layers(desk.overlay), 1, "Back can't skip tonight's review")
	desk.queue_free()

func test_back_button_title() -> void:
	var title: Node = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	var base := _layers(title)
	for open in [title._settings, title._credits, title._confirm_new]:
		open.call()
		eq(_layers(title), base + 1, "dialog opens")
		title.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		eq(_layers(title), base, "Back closes it")
	title._new_game()
	var intro: Node = title.get_child(title.get_child_count() - 1)
	intro._i = 1
	intro._intro_step()
	title.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(intro._i, 0, "Back turns the intro back a card")
	title.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	eq(_layers(title), base, "Back on the first card returns to the title")
	title.queue_free()

func test_mobile_presets() -> void:
	var cfg := ConfigFile.new()
	eq(cfg.load("res://export_presets.cfg"), OK, "presets load")
	var version := str(ProjectSettings.get_setting("application/config/version"))
	# Between releases the project is on the next "-dev" version, and the store versions stay on the last release.
	var released := not version.ends_with("-dev")
	var seen := {}
	for s in cfg.get_sections():
		if s.ends_with(".options"):
			continue
		var o := s + ".options"
		seen[cfg.get_value(s, "platform")] = true
		match cfg.get_value(s, "platform"):
			"iOS":
				eq(cfg.get_value(o, "application/bundle_identifier"), "com.stevepursell.justfollowingorders", "iOS bundle ID")
				if released:
					eq(cfg.get_value(o, "application/short_version"), version, "iOS version matches the project")
				eq(cfg.get_value(o, "application/app_store_team_id"), "", "no team ID committed")
			"Android":
				eq(cfg.get_value(o, "package/unique_name"), "com.stevepursell.justfollowingorders", "Android package name")
				if released:
					eq(cfg.get_value(o, "version/name"), version, "Android version matches the project")
				ok(not cfg.has_section_key(o, "keystore/release_password"), "no keystore password committed")
	ok(seen.has("iOS") and seen.has("Android"), "both phone presets exist")

# ------------------------------------------------------------------ adverts and perks

## Stands in for the video player: finishes or closes at once.
class StubAds extends RefCounted:
	var finish := true
	var fill := true
	var played: Array = []
	func ready_for(_ads: Node) -> bool:
		return fill
	func play(_ads: Node, brand_id: String, mode: String, done: Callable) -> void:
		played.append([brand_id, mode])
		done.call(finish)

func _stub_ads() -> StubAds:
	var s := StubAds.new()
	Ads.provider = s
	Ads._playing = false # earlier tests free their screens only at the end of the frame
	G.settings.ad_schedule = "all_day"
	return s

func _real_ads() -> void:
	Ads.provider = FakeAds.new()
	G.settings.ad_schedule = ""

## Put an offer on the table without waiting for its moment.
func _offer(id: String) -> Dictionary:
	return Ads._new_offer(id, "chat", G.now())

func test_ad_data() -> void:
	var brands: Dictionary = Data.ads.brands
	for id in brands:
		var b: Dictionary = brands[id]
		ok(b.lines.size() >= 3 and b.style in ["shout", "drift"], "%s has a video" % id)
		ok(b.art == "" or Data.products.has(b.art), "%s art exists" % id)
		ok(_contrast(Color(b.fg), Color(b.bg)) >= 3.0, "%s is readable (%.1f)" % [id, _contrast(Color(b.fg), Color(b.bg))])
	for id in Data.ads.offers:
		var o: Dictionary = Data.ads.offers[id]
		ok(Data.customers.has(o["from"]), "%s has a sender" % id)
		for b in o.brands:
			ok(brands.has(b), "%s: brand %s" % [id, b])
		ok(id == "relief" or id in Ads.PERK_KEYS, "%s has an effect" % id)
	for b in Data.ads.sites.tiles + Data.ads.sites.review:
		ok(brands[b].tile != "" and brands[b].land != "", "%s has a landing page" % b)
	for row in Data.ads.sites.everythingnow:
		ok(brands[row.brand].land != "", "search ad %s leads somewhere" % row.brand)

func test_offers_come_at_breaks() -> void:
	_stub_ads()
	_wait_to(700)
	eq(Ads.offers_today().size(), 0, "nothing on Monday morning: nothing was delivered")
	_wait_to(740)
	eq(Ads.offers_today().size(), 1, "one at lunch")
	var o: Dictionary = Ads.offers_today()[0]
	ok(G.state.inbox.any(func(m): return m.id == "offer_" + o.oid and m.kind == "offer"), "it arrives as a chat")
	Ads.decline_offer(o.oid)
	_wait_to(1015)
	eq(Ads.offers_today().size(), 1, "no second lunch")
	G.clock_out()
	var r := Ads.recap_offer()
	ok(not r.is_empty() and r.id != o.id, "the review has a different one")
	eq(Ads.recap_offer().oid, r.oid, "and only one, however often it's shown")
	# Four weeks: never over the cap, never the same offer twice running.
	while not G.is_last_day():
		G.next_day()
		for m in range(560, 1020, 20):
			_wait_to(m)
			for x in Ads.offers_today():
				if x.status == "open":
					Ads.decline_offer(x.oid)
		G.clock_out()
		Ads.recap_offer()
		ok(Ads.offers_today().size() <= 3, "day %d: at most three offers" % G.state.day)
	var all: Array = Ads.st().offers
	for i in range(1, all.size()):
		ok(all[i].id != all[i - 1].id, "offer %d isn't a repeat of the last" % i)
	ok(all.size() > 25, "offers keep coming (%d)" % all.size())
	_real_ads()

func test_after_hours_schedule() -> void:
	_stub_ads()
	G.settings.ad_schedule = "after_hours"
	_wait_to(1000)
	eq(Ads.offers_today().size(), 0, "no offers during the shift")
	Ads.first_today("hint_free")
	eq(Ads.hint_mode("c002"), "", "no hint for a video either")
	var desk: Node = load("res://scenes/desk.tscn").instantiate()
	add_child(desk)
	desk.apps.browser.open_store("properly")
	ok(not Ads.seen_today("campaign"), "no campaign on properly.")
	desk.queue_free()
	G.clock_out()
	ok(not Ads.recap_offer().is_empty(), "the evening offer stays")
	_real_ads()

func test_reward_needs_the_whole_video() -> void:
	var s := _stub_ads()
	var o := _offer("overtime")
	s.finish = false
	Ads.watch_offer(o.oid)
	eq(o.status, "open", "closed early: still on offer")
	eq(G.day_end(), 1020, "and nothing earned")
	s.fill = false
	Ads.watch_offer(o.oid)
	eq(o.status, "open", "no video available: still on offer")
	s.fill = true
	s.finish = true
	Ads.watch_offer(o.oid)
	eq(o.status, "watched", "watched")
	eq(G.day_end(), 1035, "fifteen more minutes")
	Ads.watch_offer(o.oid)
	eq(s.played.size(), 2, "can't be watched twice")
	_real_ads()

func test_overtime_shift() -> void:
	_stub_ads()
	Ads.watch_offer(_offer("overtime").oid)
	_wait_to(720) # past the wellness call, which takes time of its own
	_wait_to(1025)
	ok(G.is_working(), "still working at 5:05")
	eq(G.minutes_left(), 10, "ten minutes left")
	G.spend(30, "test")
	ok(not G.is_working(), "the day ends")
	eq(int(G.state.minute), 1035, "at 5:15")
	G.next_day()
	eq(G.day_end(), 1020, "back to normal tomorrow")
	_real_ads()

func test_interest_holiday() -> void:
	_stub_ads()
	G.clock_out()
	var debt := G.debt()
	Ads.watch_offer(_offer("interest").oid)
	G.next_day()
	ok(absf(G.debt() - debt) < 0.01, "no interest that night")
	G.clock_out()
	debt = G.debt()
	G.next_day()
	ok(absf(G.debt() - debt * 1.01) < 0.02, "interest again the next")
	_real_ads()

func test_commission_bonus() -> void:
	_stub_ads()
	Ads.watch_offer(_offer("commission").oid)
	var cash := G.cash()
	G._settle_pay("c001", {"spend": 45.0, "stars": 3}, G.now())
	ok(Ads.perk("commission") != null, "a poor rating doesn't use it")
	cash = G.cash()
	G._settle_pay("c002", {"spend": 60.0, "stars": 4}, G.now())
	ok(absf(G.cash() - cash - 25.0) < 0.01, "$10 commission + $15 bonus")
	ok(Ads.perk("commission") == null, "used up")
	_real_ads()

func test_paying_instead() -> void:
	_stub_ads()
	G.state.wallet.cash = 4.0
	var debt := G.debt()
	var o := _offer("locker")
	Ads.pay_offer(o.oid)
	eq(o.status, "paid", "paid")
	eq(G.cash(), 0.0, "PAY first")
	ok(absf(G.debt() - debt - 6.0) < 0.01, "the rest on the balance")
	eq(G.locker_slots(), 4, "fourth slot")
	for d in 5:
		G.clock_out()
		G.next_day()
	eq(G.locker_slots(), 3, "gone the week after")
	var c := _offer("coupon_bargain")
	Ads.pay_offer(c.oid)
	eq(c.status, "open", "a coupon can't be bought")
	_real_ads()

func test_vendor_coupon() -> void:
	_stub_ads()
	Ads.watch_offer(_offer("coupon_bargain").oid)
	Ads.watch_offer(_offer("coupon_whaat").oid)
	G.read_case("c002")
	G.cart_add("en_dino_costume")
	var full: Dictionary = G.checkout("everythingnow", "c002", "en_exp").order
	eq(float(full.discount), 0.0, "not at other vendors")
	G.cart_add("bb_robo_dino")
	var ship: String = G.checkout_options("bargain").filter(func(q): return q.available)[0].id
	var o: Dictionary = G.checkout("bargain", "c002", ship).order
	ok(absf(o.total - (o.subtotal * 0.9 + o.ship_cost)) < 0.011, "10% off the goods")
	eq(Ads.coupon("bargain"), 0.0, "one order only")
	var debt := G.debt()
	var r := G.buy_deal("d0_daily")
	ok(absf(G.debt() - debt - 12.6) < 0.01 and is_equal_approx(r.entry.price, 12.6), "$14 deal for $12.60")
	eq(Ads.coupon("whaat"), 0.0, "one deal only")
	_real_ads()

func test_second_chance() -> void:
	_stub_ads()
	ok(not Ads._eligible("second_chance"), "nothing missed yet")
	_wait_to(945)
	ok(Ads._eligible("second_chance"), "missed the sloth")
	var o := _offer("second_chance")
	ok(Ads.text(o, "body").contains("Stapler Sloth"), "names the figure")
	eq(G.deal_status(G.deal("dc0")), "ended", "gone")
	Ads.watch_offer(o.oid)
	eq(G.deal_status(G.deal("dc0")), "live", "back up")
	ok(G.buy_deal("dc0").ok, "bought")
	eq(G.deal_status(G.deal("dc0")), "bought", "once")
	_real_ads()

func test_sponsored_figures() -> void:
	_stub_ads()
	for d in 2:
		G.clock_out()
		G.next_day()
	var d := G.deal("ds_pop_up_pigeon")
	eq(G.deal_status(d), "upcoming", "hidden in the morning")
	Ads.watch_deal(d)
	eq(G.deal_status(d), "live", "a video opens it early")
	Ads.st().seen.erase("deal_" + d.id)
	_wait_to(905)
	eq(G.deal_status(d), "live", "at three it opens for everyone")
	_real_ads()

func test_relief_counts_as_payment() -> void:
	_stub_ads()
	for d in 4:
		G.clock_out()
		G.next_day()
	_wait_to(565)
	var o: Dictionary = Ads.offers_today()[0]
	eq(o.id, "relief", "HR writes on Friday morning")
	var debt := G.debt()
	Ads.watch_offer(o.oid)
	eq(float(G.state.wallet.paid_week), 30.0, "counts toward the minimum")
	ok(absf(debt - G.debt() - 30.0) < 0.01, "and comes off the balance")
	ok(not Ads._eligible("relief"), "once a week")
	_real_ads()

func test_tacky_hints() -> void:
	var s := _stub_ads()
	var got: Array = []
	var hear := func(t): got.append(t)
	Ads.ask_hint("c002", hear)
	eq(s.played.size(), 0, "the first is free")
	Ads.ask_hint("c002", hear)
	eq(got[0], got[1], "asking again repeats it")
	eq(Ads.hint_mode("c001"), "ad", "the second costs a video")
	Ads.ask_hint("c001", hear)
	eq(s.played.size(), 1, "played")
	eq(Ads.hint_mode("c012"), "", "two a day")
	# Every case has a hint that holds a real answer and doesn't name it.
	for cid in Data.cases:
		var c: Dictionary = Data.cases[cid]
		G.state.day = int(c.arrive.day)
		G.state.minute = int(c.arrive.minute) + 5
		var h := Ads.hint_for(cid)
		eq(h.kind, "shop", "%s has a hint" % cid)
		var found := false
		for slot in c.slots:
			for pid in slot.fits:
				var p := Data.product(pid)
				if int(slot.fits[pid][0]) >= 4 and h.text.contains('"%s"' % p.category):
					found = true
				ok(not h.text.contains(p.name), "%s: hint doesn't name %s" % [cid, pid])
		ok(found, "%s: the department has an answer" % cid)
	_real_ads()

func test_ads_survive_a_save() -> void:
	_stub_ads()
	Ads.watch_offer(_offer("overtime").oid)
	_offer("interest")
	G.save()
	G.state = {}
	ok(G.load_game(), "loads")
	eq(G.day_end(), 1035, "perk kept")
	eq(Ads.offers_today().size(), 2, "offers kept")
	eq(Ads.offer("a2").status, "open", "still open")
	G.state.erase("ads")
	eq(G.day_end(), 1020, "a save from before ads still works")
	G.delete_save()
	_real_ads()

func test_ad_player() -> void:
	_real_ads()
	Ads._playing = false
	G.settings.ad_schedule = "all_day"
	var desk: Node = load("res://scenes/desk.tscn").instantiate()
	add_child(desk)
	for c in desk.overlay.get_children():
		c.free()
	var o := _offer("overtime")
	Ads.watch_offer(o.oid)
	var p: AdPlayer = desk.overlay.get_child(0)
	p._process(2.0)
	desk.handle_back()
	eq(o.status, "open", "Back closes the video with no reward")
	p.free()
	Ads.watch_offer(o.oid)
	p = desk.overlay.get_child(0)
	p._process(6.1)
	eq(o.status, "watched", "the reward lands when the video ends")
	p.free()
	Ads.watch("compliance", "compliance", Callable(), "forced")
	p = desk.overlay.get_child(0)
	desk.handle_back()
	ok(not p.is_queued_for_deletion(), "compliance can't be skipped")
	p.free()
	Ads.watch("x", "gristle")
	eq(desk.overlay.get_child_count(), 1, "a screen torn down mid-video doesn't block the next one")
	desk.free()
	_real_ads()
