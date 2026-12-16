extends Node
## Full 3-day playthrough driven through the real UI (desk + apps).
## Usage: xvfb-run godot --path . res://tests/playthrough.tscn -- [route]
## route: escape (default) | report | bystander | sloppy
## Saves screenshots of key screens to /tmp/play/<route>_*.png and prints a log.

var desk: Node
var route := "escape"
var out := "/tmp/play"
var errors := 0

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
	# ---------------- Monday
	if route == "sloppy":
		await buy("c002", "bargain", "dinosaur", ["bb_robo_dino"], "bb_less", {}, false)
		await buy("c001", "everythingnow", "yellow privacy screen", ["en_screen_yellow"], "en_std", {}, false)
	else:
		await buy("c002", "everythingnow", "dinosaur costume", ["en_dino_costume"], "en_exp")
		await buy("c001", "everythingnow", "yellow", ["en_duck"], "en_std")
	wait_until(10 * 60 + 20)
	if route == "escape":
		await buy("c003", "everythingnow", "nose clip", ["en_nose_clip"], "en_exp")
	else:
		await buy("c003", "everythingnow", "odor eliminator", ["en_enzyme"], "en_exp")
	wait_until(11 * 60 + 5)
	_close_overlays()
	if route == "sloppy":
		await buy("c012", "everythingnow", "alarm clock", ["en_alarm_loud"], "en_exp")
	else:
		await buy("c012", "everythingnow", "fitness tracker", ["en_coach_band"], "en_exp")
	if route == "escape":
		# Agnes gets the small pack now; the 50 lb bag is for later.
		await deal("d0_daily")
		await shot("whaat")
		wait_until(13 * 60 + 35)
		await deal("d0_flash")
		await buy("c013", "everythingnow", "googly eyes", ["en_googly"], "en_std")
	await shot("mon_cases")
	await end_day("mon")
	check(G.state.day == 1, "Tuesday")
	# ---------------- Tuesday
	desk.go("inbox")
	await shot("tue_inbox")
	await buy("c005", "everythingnow", "chest freezer lock", ["en_frostking_pro"], "en_exp")
	wait_until(9 * 60 + 35)
	await buy("c007", "industrial", "dry ice", ["isd_dryice"], "isd_spec", {"isd_dryice": 30})
	if route == "escape":
		await deal("d1_daily")
		await send("wh_glow_eyes", "c014")
	wait_until(10 * 60 + 5)
	await buy("c006", "everythingnow", "dementia door alarm", ["en_wander_alarm"], "en_now")
	if route == "escape":
		wait_until(11 * 60 + 50)
		await deal("d1_flash")
	wait_until(11 * 60 + 5)
	if route == "sloppy":
		await buy("c004", "everythingnow", "occupancy sensor", ["en_desksense"], "en_exp")
	else:
		await buy("c004", "everythingnow", "desk lamp motion sensor", ["en_desk_lamps"], "en_exp")
	wait_until(13 * 60 + 5)
	if route == "sloppy":
		await buy("c008", "everythingnow", "cat eye reading glasses", ["en_readers_cateye"], "en_exp")
	else:
		await buy("c008", "everythingnow", "monocle", ["en_monocle"], "en_exp")
	await end_day("tue")
	# ---------------- Wednesday
	await shot("wed_daystart")
	wait_until(9 * 60 + 20)
	if route == "escape":
		await send("wh_fog", "c016")
		wait_until(9 * 60 + 35)
		await send("wh_googly_bulk", "c015")
	if route == "sloppy":
		await buy("c011", "everythingnow", "snack", ["en_snack_crate"], "en_exp")
	else:
		await buy("c011", "everythingnow", "puppy", ["en_puppy_visit"], "en_visit")
	wait_until(10 * 60 + 35)
	await buy("c010", "everythingnow", "6 mil plastic sheeting", ["en_poly6"], "en_now")
	if route == "escape":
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
	await end_day("wed")
	check(G.state.phase == "ending", "ending phase")
	log_("ENDING " + String(G.state.ending.id))
	await shot("ending")
	var sv: Node = desk.overlay.get_child(desk.overlay.get_child_count() - 1)
	for i in sv._cards.size() - 1:
		sv._i += 1
		sv._show_card()
	await shot("recap")
	var expect: String = {"escape": "escape", "sloppy": "escape", "report": "reported", "bystander": "bystander"}[route]
	check(G.state.ending.id == expect, "ending is %s" % expect)
	if route == "escape":
		for cid in ["c013", "c014", "c015", "c016"]:
			check(int(G.state.flags.get(cid + ".rated", 0)) == 5, "%s rated 5 (got %s)" % [cid, str(G.state.flags.get(cid + ".rated"))])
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
