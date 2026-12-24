extends Node
## Screenshots of every advert, offer and perk, to /tmp/shots_ads:
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/ad_shots.tscn [-- dark]

var out := "/tmp/shots_ads"
var desk: Node
var n := 0

func _ready() -> void:
	var dark := "dark" in OS.get_cmdline_user_args()
	G.settings.theme = "dark" if dark else "light"
	G.settings.ad_schedule = "all_day"
	G.apply_theme()
	if dark:
		out += "_dark"
	DirAccess.make_dir_recursive_absolute(out)
	G.save_path = "user://ad_shots.json"
	await _run()
	get_tree().quit()

func shot(name: String, wait: float = 0.6) -> void:
	await get_tree().create_timer(wait).timeout
	n += 1
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out, n, name])

func _clear() -> void:
	desk._interrupt_queue.clear()
	for c in desk.overlay.get_children():
		c.queue_free()
	await get_tree().process_frame

func _scroll(app: Node, y: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	AppView._find_scroll(app.body).scroll_vertical = y

func _run() -> void:
	G.new_game()
	desk = load("res://scenes/desk.tscn").instantiate()
	add_child(desk)
	await _clear()
	var b: Node = desk.apps.browser
	desk.go("browser")
	await _scroll(b, 2000)
	await shot("start_page")
	b.open_ad("frostking")
	await shot("landing")
	b.open_store("everythingnow")
	b._do_search("everythingnow", "fence")
	await shot("search_ad")
	b.open_store("bargain")
	await shot("bargain_box")
	await _scroll(b, 1300)
	await shot("bargain_banner")
	b.open_store("industrial")
	await _scroll(b, 1000)
	await shot("isd_print")
	b.open_store("properly")
	await shot("campaign", 1.6)
	await _clear()
	b.open_perks()
	await shot("compliance_banner")
	Ads.watch("compliance", "compliance", Callable(), "forced")
	await shot("compliance", 3.0)
	await _clear()
	desk.tacky_layer.clear()
	G.state.flags["tacky.cases"] = true
	desk.open_case("c002")
	desk.tacky_layer.clear()
	await shot("ask_tacky")
	Ads.ask_hint("c002", desk.tacky_layer.say)
	await shot("tacky_hint", 2.2)
	desk.tacky_layer.clear()
	for id in ["overtime", "locker", "coupon_bargain"]:
		var o: Dictionary = Ads._new_offer(id, "chat", G.now())
		G.add_mail(Ads.offer_def(o).from, Ads.text(o, "subject"), Ads.text(o, "body"), "offer", G.now(), "offer_" + o.oid)
		desk.open_thread(Ads.offer_def(o).from)
		await shot("offer_" + id, 3.4)
		Ads.watch_offer(o.oid)
		await shot("video_" + id, 1.2)
		if id == "overtime":
			await shot("video_done", 5.6)
		await _clear()
		if o.status == "open":
			Ads._settle(o, "watched")
	desk.tacky_layer.clear()
	desk.open_thread("rewards")
	await shot("offer_done")
	desk.go("office")
	await _scroll(desk.apps.office, 700)
	await shot("perks")
	G.cart_add("bb_robo_dino")
	desk.active_case = "c002"
	desk.go("cart")
	desk.apps.cart.open_checkout("bargain")
	await _scroll(desk.apps.cart, 900)
	await shot("coupon")
	G.state.day = 2
	G.process_events()
	await _clear()
	desk.go("browser")
	b.open_whaat()
	desk.tacky_layer.clear()
	await _scroll(b, 1200)
	await shot("whaat_early")
	G.clock_out()
	await get_tree().create_timer(1.5).timeout
	var ev: Node = desk.overlay.get_child(-1)
	AppView._find_scroll(ev).scroll_vertical = 100000
	await shot("review")
