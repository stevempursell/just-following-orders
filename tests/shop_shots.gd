extends Node
## Screenshots of the bigger catalog and a mid-run week:
##   xvfb-run godot --path . res://tests/shop_shots.tscn
## Writes /tmp/shop/*.png.

var desk: Node

func shot(name: String) -> void:
	if not name in ["daycard", "recap"]: # answer whatever call just came in
		_clear()
	for i in 3:
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png("/tmp/shop/%s.png" % name)

func _clear() -> void:
	desk.modal_open = false
	for c in desk.overlay.get_children():
		c.queue_free()

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shop")
	G.save_path = "user://shop_shots.json"
	G.settings.theme = "light"
	G.settings.tacky = false
	G.apply_theme()
	G.new_game()
	for d in 13:
		if int(G.state.day) < 17:
			G.clock_out()
			G.next_day()
	desk = load("res://scenes/desk.tscn").instantiate()
	add_child(desk)
	await shot("daycard")
	for c in desk.overlay.get_children():
		c.queue_free()
	desk.show_week_recap(1)
	await shot("recap")
	for c in desk.overlay.get_children():
		c.queue_free()
	G.spend(360, "t")
	for c in desk.overlay.get_children():
		c.queue_free()
	desk.modal_open = false
	desk.go("chats")
	await shot("chats")
	desk.open_case("c216")
	await shot("case")
	desk.shop_for("c216")
	var b: Node = desk.apps.browser
	for rid in ["everythingnow", "properly", "bargain", "industrial"]:
		b.open_store(rid)
		await shot("front_" + rid)
	b.open_store("everythingnow")
	b._do_search("everythingnow", "book")
	await shot("search_book")
	b._do_search("everythingnow", "gift")
	await shot("search_gift")
	b.open_product("en_knock_jokes")
	await shot("product")
	b.open_whaat()
	await shot("whaat")
	b.open_perks()
	await shot("perks")
	G.delete_save()
	get_tree().quit()
