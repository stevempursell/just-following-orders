extends Node
## Full four-week playthrough driven through the real UI (desk + apps).
## Usage: xvfb-run godot --path . res://tests/playthrough.tscn -- [route]
## route: escape (default) | report | bystander | sloppy
## Saves screenshots of key screens to /tmp/play/<route>_*.png and prints a log.

const Weeks := preload("res://tests/week_plan.gd")

var desk: Node
var route := "escape"
var out := "/tmp/play"
var errors := 0
var tomorrow: Array = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		route = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	G.save_path = "user://play_%s.json" % route
	G.delete_save()
	G.new_game()
	desk = load("res://scenes/desk.tscn").instantiate()
	add_child(desk)
	await _frames(3)
	_close_overlays()
	await _play()
	print("ROUTE %s DONE errors=%d" % [route, errors])
	get_tree().quit(1 if errors > 0 else 0)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _close_overlays() -> void:
	for c in desk.overlay.get_children():
		c.queue_free()
	desk.modal_open = false
	desk._interrupt_queue.clear()

func shot(name: String) -> void:
	await _frames(3)
	await get_tree().create_timer(1.2).timeout
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, route, name])

func log_(t: String) -> void:
	print("[%s %s] %s" % [Cal.fmt_day(G.state.day), Cal.fmt_clock(G.state.minute), t])

func check(cond: bool, msg: String) -> void:
	if not cond:
		errors += 1
		printerr("CHECK FAILED: " + msg)

func wait_until(minute: int) -> void:
	if G.state.minute < minute:
		G.spend(minute - G.state.minute, "waiting")
		_close_overlays()

## Find and buy a product through the UI, like a player would.
func buy(cid: String, rid: String, query: String, pids: Array, ship: String, qty: Dictionary = {}, reviews: bool = true) -> void:
	if not G.state.cases.has(cid):
		check(false, "case %s not arrived" % cid)
		return
	desk.open_case(cid)
	await _frames(1)
	# A human looks around more than this bot does: one extra search and two extra listings.
	G.spend(Data.cost("search") + 2 * Data.cost("inspect"), "browsing")
	_close_overlays()
	desk.shop_for(cid)
	desk.apps.browser.open_store(rid)
	desk.apps.browser._do_search(rid, query)
	var found: Array = desk.apps.browser.last[rid].results
	for pid in pids:
		check(pid in found, "search '%s' at %s should find %s" % [query, rid, pid])
		desk.apps.browser.open_product(pid)
		if reviews:
			G.read_reviews(pid)
		G.cart_add(pid, int(qty.get(pid, 1)) if not G.state.cart.any(func(it): return it.pid == pid) else 0)
		if qty.has(pid):
			G.cart_set_qty(pid, int(qty[pid]))
	await _frames(1)
	desk.go("cart")
	desk.apps.cart.open_checkout(rid)
	desk.apps.cart.co_case = cid
	desk.apps.cart.co_ship = ship
	desk.apps.cart.render()
	await _frames(1)
	var before: int = G.state.orders.size()
	desk.apps.cart._place(rid)
	check(G.state.orders.size() == before + 1, "order placed for %s (%s)" % [cid, str(G.state.cart)])
	_close_overlays()
	log_("bought %s for %s via %s -> stars %s ontime %s" % [str(pids), cid, ship, str(G.state.flags.get(cid + ".stars")), str(G.state.flags.get(cid + ".ontime"))])

## Buy a WHAAT? deal the way a player would: open the site, then buy.
func deal(id: String) -> void:
	desk.go("browser")
	desk.apps.browser.open_whaat()
	await _frames(1)
	var r: Dictionary = G.buy_deal(id)
	check(r.ok, "bought deal %s (%s)" % [id, r.get("error", "")])
	_close_overlays()
	log_("WHAAT? bought %s; locker %d/3" % [id, G.locker_used()])

## Send a locker item to a case from the case file.
func send(pid: String, cid: String) -> void:
	check(G.state.cases.has(cid), "case %s arrived" % cid)
	desk.open_case(cid)
	await _frames(1)
	var items: Array = G.locker_items().filter(func(e): return e.pid == pid)
	check(not items.is_empty(), "%s is in the locker" % pid)
	if items.is_empty():
		return
	if cid == "c016":
		await shot("locker_case")
	var r: Dictionary = G.send_from_locker(items[0].lid, cid)
	check(r.ok, "sent %s to %s (%s)" % [pid, cid, r.get("error", "")])
	_close_overlays()
	log_("locker %s -> %s stars %s" % [pid, cid, str(G.state.flags.get(cid + ".stars"))])

## Buy something for Desk 4 from the Associate Store page.
func treat(pid: String) -> void:
	desk.go("browser")
	desk.apps.browser.open_perks()
	await _frames(1)
	var r: Dictionary = G.buy_store(pid)
	check(r.ok, "bought %s (%s)" % [pid, r.get("error", "")])
	_close_overlays()
	log_("Desk 4: bought %s; pay %.2f owed %.2f" % [pid, G.cash(), G.debt()])

func pay_minimum(must: bool = true) -> void:
	var need := G.pay_cfg("min_payment", 150) - float(G.state.wallet.paid_week)
	if need > 0.0 and G.cash() > 0.0:
		var r: Dictionary = G.pay_debt(minf(need, G.cash()))
		check(r.ok, "paid toward balance (%s)" % r.get("error", ""))
	log_("paid this week %.2f; pay %.2f owed %.2f" % [float(G.state.wallet.paid_week), G.cash(), G.debt()])
	if must:
		check(float(G.state.wallet.paid_week) >= G.pay_cfg("min_payment", 150) - 0.01, "minimum covered before Friday noon")

func end_day(tag: String) -> void:
	log_("clock out; minutes left %d" % G.minutes_left())
	G.clock_out()
	await get_tree().create_timer(1.0).timeout
	await shot("eval_" + tag)
	var ev: Dictionary = G.state.evals[-1]
	log_("EVAL grade %s pai %d completed %d/%d violations %d referred %s" % [ev.score.grade, ev.score.pai, ev.metrics.completed, ev.metrics.total, ev.metrics.violations, str(ev.referred)])
	_close_overlays()
	desk.after_eval()
	await _frames(2)
	if G.state.phase != "ending":
		_close_overlays()

func _play() -> void:
	var esc := route == "escape"
	var slop := route == "sloppy"
	# ---------------- Monday
	if slop:
		await buy("c002", "bargain", "dinosaur", ["bb_robo_dino"], "bb_less", {}, false)
		await buy("c001", "everythingnow", "yellow privacy screen", ["en_screen_yellow"], "en_std", {}, false)
	else:
		await buy("c002", "everythingnow", "dinosaur costume", ["en_dino_costume"], "en_exp")
		await buy("c001", "everythingnow", "yellow", ["en_duck"], "en_std")
	wait_until(11 * 60 + 5)
	_close_overlays()
	if slop:
		await buy("c012", "everythingnow", "alarm clock", ["en_alarm_loud"], "en_exp")
	else:
		await buy("c012", "everythingnow", "fitness tracker", ["en_coach_band"], "en_exp")
	if esc:
		# Agnes gets the small pack now; the 50 lb bag is for later.
		await deal("d0_daily")
		await shot("whaat")
		wait_until(13 * 60 + 35)
		await deal("d0_flash")
		await buy("c013", "everythingnow", "googly eyes", ["en_googly"], "en_std")
		wait_until(15 * 60 + 12)
		await deal("dc0")
	if slop:
		await treat("pk_rgb")
		await treat("pk_monitor")
	await shot("mon_cases")
	await end_day("mon")
	check(G.state.day == 1, "Tuesday")
	# ---------------- Tuesday
	desk.go("chats")
	await shot("tue_chats")
	await buy("c005", "everythingnow", "chest freezer lock", ["en_frostking_pro"], "en_exp")
	wait_until(9 * 60 + 35)
	await buy("c007", "industrial", "dry ice", ["isd_dryice"], "isd_spec", {"isd_dryice": 30})
	if esc:
		# Locker 4 is full (googly bag, glow eyes, sloth): clear two slots before buying.
		check(G.locker_free() == 0, "locker full on Tuesday morning")
		await send("wh_glow_eyes", "c014")
		var bud: Array = G.locker_items().filter(func(e): return e.pid == "wh_bud_sloth")
		check(not bud.is_empty() and G.display_collectible(bud[0].lid).ok, "sloth on the desk")
		await deal("d1_daily")
		await treat("pk_labeler")
	wait_until(10 * 60 + 20)
	if esc:
		await buy("c003", "everythingnow", "nose clip", ["en_nose_clip"], "en_exp")
	else:
		await buy("c003", "everythingnow", "odor eliminator", ["en_enzyme"], "en_exp")
	if esc:
		wait_until(11 * 60 + 50)
		await deal("d1_flash")
	wait_until(13 * 60 + 5)
	if slop:
		await buy("c008", "everythingnow", "cat eye reading glasses", ["en_readers_cateye"], "en_exp")
	else:
		await buy("c008", "everythingnow", "monocle", ["en_monocle"], "en_exp")
	await end_day("tue")
	# ---------------- Wednesday
	await shot("wed_daystart")
	wait_until(9 * 60 + 20)
	if esc:
		await send("wh_fog", "c016")
		wait_until(9 * 60 + 35)
		await send("wh_googly_bulk", "c015")
		await deal("d2_daily")
	wait_until(10 * 60 + 5)
	await buy("c006", "everythingnow", "dementia door alarm", ["en_wander_alarm"], "en_now")
	if esc:
		wait_until(10 * 60 + 45)
		await deal("d2_flash")
	wait_until(11 * 60 + 5)
	if slop:
		await buy("c004", "everythingnow", "occupancy sensor", ["en_desksense"], "en_exp")
	else:
		await buy("c004", "everythingnow", "desk lamp motion sensor", ["en_desk_lamps"], "en_exp")
	await end_day("wed")
	# ---------------- Thursday
	await shot("thu_daystart")
	if not slop:
		pay_minimum(false)
	wait_until(9 * 60 + 15)
	if esc:
		await send("wh_dummy", "c018")
		wait_until(9 * 60 + 30)
		await send("wh_cutout", "c017")
	elif slop:
		await buy("c018", "everythingnow", "public speaking", ["en_speaking_course"], "en_digital")
	else:
		await buy("c018", "everythingnow", "bubble machine", ["en_bubble_machine"], "en_now")
		await buy("c017", "everythingnow", "window silhouette", ["en_silhouette"], "en_now")
	if esc:
		await deal("d3_daily")
	wait_until(10 * 60 + 35)
	await buy("c010", "everythingnow", "6 mil plastic sheeting", ["en_poly6"], "en_now")
	if esc:
		await send("wh_mattress_bags", "c010")
	else:
		await buy("c010", "everythingnow", "mattress bag", ["en_mattress_bag"], "en_now")
	wait_until(12 * 60 + 20)
	check(G.state.cases.has("c009"), "Gerald's case arrived")
	desk.open_case("c009")
	await shot("gerald")
	match route:
		"escape", "sloppy":
			await buy("c009", "everythingnow", "prepaid phone", ["en_flip_phone"], "en_now")
			await buy("c009", "everythingnow", "bus ticket", ["en_bus_saver"], "en_digital")
		"report":
			G.report_case("c009")
		"bystander":
			pass
	if esc:
		wait_until(14 * 60 + 12)
		await deal("d3_flash")
	await end_day("thu")
	# ---------------- Friday
	await shot("fri_daystart")
	check(G.state.day == 4, "Friday")
	if not slop:
		pay_minimum()
	wait_until(9 * 60 + 15)
	var cc := "c019" if G.state.cases.has("c019") else "c022"
	check(G.state.cases.has("c019") == (route in ["escape", "sloppy"]), "the right Friday requisition")
	if slop:
		await buy(cc, "everythingnow", "chest freezer", ["en_frostking"], "en_exp")
	else:
		await buy(cc, "everythingnow", "chest freezer lock", ["en_frostking_pro"], "en_exp")
	if esc:
		await send("wh_pool", "c020")
	elif slop:
		await buy("c020", "everythingnow", "patio heater", ["en_space_heater"], "en_now")
	else:
		await buy("c020", "everythingnow", "sprinkler", ["en_sprinkler"], "en_now")
	wait_until(9 * 60 + 45)
	if esc:
		await send("wh_slippers", "c021")
	elif slop:
		await buy("c021", "everythingnow", "rug", ["en_rug"], "en_now")
	else:
		await buy("c021", "everythingnow", "felt pads", ["en_felt_pads"], "en_now")
	wait_until(10 * 60 + 41)
	if esc:
		await deal("d4_flash")
	if slop:
		await buy("c011", "everythingnow", "snack", ["en_snack_crate"], "en_exp")
	else:
		await buy("c011", "everythingnow", "puppy", ["en_puppy_visit"], "en_visit")
	if slop:
		check(G.state.flags.get("credit.restricted", false), "sloppy missed the minimum payment")
		check(G.desk_items().all(func(e): return e.pid != "pk_rgb"), "Facilities took the keyboard")
	else:
		check(not G.state.flags.get("credit.restricted", false), "minimum paid")
	desk.go("office")
	await shot("fri_office")
	if esc:
		await deal("d4_daily")
	await end_day("fri")
	check(G.state.day == 7 and G.state.phase == "work", "week two starts on Monday (day %d, %s)" % [G.state.day, G.state.phase])
	for week in [1, 2, 3]:
		for wd in 5:
			await _play_later_day(week * 7 + wd)
	check(G.state.phase == "ending", "content ends after week four")
	log_("OUTCOME " + String(G.state.ending.id))
	await shot("recap")
	var expect: String = {"escape": "escape", "sloppy": "escape", "report": "reported", "bystander": "bystander"}[route]
	check(G.state.ending.id == expect, "outcome is %s" % expect)
	if esc:
		for cid in ["c013", "c014", "c015", "c016", "c017", "c018", "c020", "c021"]:
			check(int(G.state.flags.get(cid + ".rated", 0)) == 5, "%s rated 5 (got %s)" % [cid, str(G.state.flags.get(cid + ".rated"))])
		for cid in Weeks.PLAN:
			var want := 5
			if Weeks.PLAN[cid].deal == "":
				want = int(G.case_def(cid).slots[0].fits[Weeks.PLAN[cid].shop[2]][0])
			check(int(G.state.flags.get(cid + ".rated", 0)) == want, "%s rated %d (got %s)" % [cid, want, str(G.state.flags.get(cid + ".rated"))])
		check(int(G.state.flags.get("c316.rated", 0)) == 5, "0388 got both parts")
		for sid in ["desk_buddies_2", "desk_buddies_h"]:
			check(bool(G.state.flags.get("desk.set." + sid, false)), "completed the %s set" % sid)
	for cid in G.state.cases:
		log_("  %s %s rated %s" % [cid, String(G.case_inst(cid).state), str(G.state.flags.get(cid + ".rated"))])
	log_("final debt %.2f" % G.debt())
	# Save/resume check
	check(G.has_save(), "save exists")
	var snap := JSON.stringify(G.state)
	G.state = {}
	check(G.load_game(), "reload")
	var before: Dictionary = JSON.parse_string(snap)
	for k in ["day", "minute", "phase", "order_seq", "ending"]:
		check(str(G.state.get(k)) == str(before.get(k)).replace(".0", ""), "save roundtrip " + k)
	for k in ["orders", "inbox", "cases", "flags", "cart"]:
		check(G.state[k].size() == before[k].size(), "save roundtrip " + k + " count")

## Weeks two to four, from Weeks.PLAN. "escape" answers from Locker 4 whenever a
## deal fits and collects both new figure sets; the other routes shop at retail.
## "sloppy" also ignores every fourth case and never pays its balance.
func _play_later_day(day: int) -> void:
	check(G.state.day == day, "day %d (got %d)" % [day, G.state.day])
	var esc := route == "escape"
	var wd := day % 7
	if wd in [0, 4]:
		await shot("d%d_start" % day)
	if route != "sloppy" and wd >= 3:
		pay_minimum(false)
	for e in G.locker_items().duplicate():
		if Data.product(e.pid).has("collectible"):
			check(G.display_collectible(e.lid).ok, "%s on the desk" % e.pid)
	# What happens today, in order: [minute, callable]
	var todo: Array = tomorrow
	tomorrow = []
	var last_send := 541
	var n := 0
	for cid in Data.cases:
		var c: Dictionary = Data.cases[cid]
		if int(c.arrive.day) != day:
			continue
		n += 1
		var at := int(c.arrive.minute) + 1
		if cid == "c316" or cid == "c121":
			if route == "report":
				todo.append([at, func(): G.report_case(cid)])
			elif route != "bystander":
				var parts: Array = Weeks.HANDLE if cid == "c316" else [Weeks.PLAN[cid].shop]
				todo.append([at, func():
					for s in parts:
						await buy(cid, s[0], s[1], [s[2]], s[3], {s[2]: s[4]})])
			continue
		var plan: Dictionary = Weeks.PLAN[cid]
		if esc and plan.deal != "":
			var pid: String = G.deal(plan.deal).pid
			last_send = maxi(last_send, at)
			todo.append([at, func(): await send(pid, cid)])
		elif not (route == "sloppy" and n == 4):
			var s: Array = plan.shop
			var go := func(): await buy(cid, s[0], s[1], [s[2]], s[3], {s[2]: s[4]})
			if s[3] == "en_now" and at > 770 and int(c.deadline.day) > day:
				tomorrow.append([545, go]) # too late for today's 2 PM cutoff
			else:
				todo.append([at, go])
	if esc:
		for d in Data.deals.deals:
			if int(d.day) != day or d.get("watch", false): # the bot saves its locker for clients
				continue
			var wanted: bool = d.kind == "collectible" or Weeks.PLAN.values().any(func(p): return p.deal == d.id)
			if wanted:
				var id: String = d.id
				todo.append([last_send + 1 if d.kind == "daily" else int(d.start), func(): await deal(id)])
	todo.sort_custom(func(a, b): return a[0] < b[0])
	for t in todo:
		wait_until(t[0])
		_close_overlays()
		await t[1].call()
	if wd == 4 and route == "sloppy":
		check(G.state.flags.get("credit.restricted", false), "still restricted on day %d" % day)
	await end_day("d%d" % day)
