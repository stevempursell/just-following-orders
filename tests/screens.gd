extends Node
## Visual smoke test: drives the real UI through a scripted session and
## saves screenshots to /tmp/shots. Run under a display (xvfb-run):
##   xvfb-run godot --path . res://tests/screens.tscn [-- dark]
## With "dark", runs in dark mode and writes to /tmp/shots_dark.

var out := "/tmp/shots"
var desk: Node
var n := 0

func _ready() -> void:
	var dark := "dark" in OS.get_cmdline_user_args()
	G.settings.theme = "dark" if dark else "light"
	G.settings.tacky = true
	G.apply_theme()
	if dark:
		out = "/tmp/shots_dark"
	DirAccess.make_dir_recursive_absolute(out)
	G.save_path = "user://screens_save.json"
	await _run()
	get_tree().quit()

func shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.6).timeout
	var img := get_viewport().get_texture().get_image()
	n += 1
	img.save_png("%s/%02d_%s.png" % [out, n, name])
	print("shot ", name, " mem=", OS.get_static_memory_usage() / 1048576, "MB")

func _run() -> void:
	# Real splash scene; shot() returns before its 1.4 s hold ends.
	var splash: Node = load("res://scenes/studio_splash.tscn").instantiate()
	add_child(splash)
	await shot("splash")
	splash.queue_free()
	var title: Node = load("res://scenes/title.tscn").instantiate()
	add_child(title)
	await shot("title")
	title._credits()
	await shot("credits")
	title.queue_free()
	G.new_game()
	var intro := preload("res://scripts/ui/story_view.gd").new()
	add_child(intro)
	intro._i = 5
	intro.setup_intro(func(): pass)
	await get_tree().create_timer(2.5).timeout
	await shot("intro_id")
	intro.queue_free()
	desk = load("res://scenes/desk.tscn").instantiate()
	add_child(desk)
	await shot("daycard")
	for c in desk.overlay.get_children():
		c.queue_free()
	desk.go("chats")
	await shot("chats")
	desk.open_thread("pal")
	await shot("mail")
	desk.go("chats")
	desk.apps.chats.reset()
	await shot("cases")
	desk.open_case("c002")
	await shot("case")
	desk.shop_for("c002")
	desk.apps.browser.open_store("everythingnow")
	await shot("store_en")
	desk.apps.browser._do_search("everythingnow", "dinosaur")
	await shot("search_en")
	desk.apps.browser.open_product("en_plush_stego")
	await shot("product")
	G.read_reviews("en_plush_stego")
	desk.apps.browser.render()
	await shot("product_reviews")
	for r in ["properly", "bargain", "industrial"]:
		desk.apps.browser.open_store(r)
		desk.apps.browser._do_search(r, "freezer" if r != "industrial" else "dry ice")
		await shot("store_" + r)
	desk.apps.browser.open_product("bb_freezer")
	await shot("product_bb")
	desk.apps.browser.compare_list = ["en_frostking", "en_frostking_pro", "bb_freezer"]
	desk.apps.browser.open_compare()
	await shot("compare")
	G.cart_add("en_plush_stego")
	desk.go("cart")
	await shot("cart")
	desk.apps.cart.open_checkout("everythingnow")
	desk.apps.cart.co_ship = "en_exp"
	desk.apps.cart.render()
	await shot("checkout")
	desk.apps.cart._place("everythingnow")
	await shot("placed")
	desk.open_case("c002")
	await shot("case_ordered")
	desk.go("orders")
	await shot("orders")
	desk.go("office")
	await shot("office")
	desk.go("browser")
	desk.apps.browser.reset()
	await shot("browser_home")
	G.buy_deal("d0_daily")
	G.state.minute = 820
	G.process_events()
	desk.apps.browser.open_whaat()
	await shot("whaat_lightning")
	G.spend(200, "test")
	await shot("interrupt")
	desk._interrupt_queue.clear()
	for c in desk.overlay.get_children():
		c.queue_free()
	G.clock_out()
	await get_tree().create_timer(1.5).timeout
	await shot("eval")
	G.next_day()
	G.state.day = 2
	G.state.minute = 13 * 60 + 30
	G.state.phase = "work"
	G.process_events()
	desk._interrupt_queue.clear()
	for c in desk.overlay.get_children():
		c.queue_free()
	desk.modal_open = false
	desk.go("chats")
	desk.apps.chats.reset()
	await shot("cases_wed")
	desk.open_case("c015")
	await shot("locker_case")
	var sc: DragScroll
	desk.go("office")
	await get_tree().process_frame
	sc = AppView._find_scroll(desk.apps.office.body)
	sc.scroll_vertical = 700
	await shot("office_locker")
	desk.open_case("c009")
	await shot("gerald")
	desk.open_case("c010")
	await shot("continuity")
	G.state.phase = "eval"
	G.next_day()
	desk.show_ending()
	await shot("ending1")
	var sv: Node = desk.overlay.get_child(desk.overlay.get_child_count() - 1)
	for i in 5:
		sv._i += 1
		sv._show_card()
		await shot("ending%d" % (i + 2))
