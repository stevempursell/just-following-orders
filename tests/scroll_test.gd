extends Node
## Scroll behaviour test: drives the real desk with synthetic mouse input.
##   godot --headless --path . res://tests/scroll_test.tscn
## Exit code 0 = all passed.

var passed := 0
var failed := 0
var desk: Node

func ok(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
		print("ok   ", msg)
	else:
		failed += 1
		printerr("FAIL ", msg)

func _ready() -> void:
	G.autosave = false
	G.save_path = "user://scroll_test.json"
	G.new_game()
	desk = load("res://scenes/desk.tscn").instantiate()
	add_child(desk)
	await frames(3)
	for c in desk.overlay.get_children():
		c.queue_free()
	desk.go("cases")
	desk.open_case("c002")
	desk.shop_for("c002")
	desk.apps.browser.open_store("everythingnow")
	await frames(4)
	await run()
	print("\n%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func sc() -> DragScroll:
	return AppView._find_scroll(desk.apps.browser.body)

func push(ev: InputEvent) -> void:
	get_viewport().push_input(ev, true)

func press(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = pos
	e.global_position = pos
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	push(e)

func move(from: Vector2, to: Vector2, steps: int, held := true) -> void:
	var last := from
	for i in range(1, steps + 1):
		var p := from.lerp(to, float(i) / steps)
		var e := InputEventMouseMotion.new()
		e.position = p
		e.global_position = p
		e.relative = p - last
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
		last = p
		push(e)
		await get_tree().physics_frame

func wheel(pos: Vector2, down: bool, factor: float) -> void:
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		e.pressed = pressed
		e.factor = factor
		e.position = pos
		e.global_position = pos
		push(e)

## Finds a visible Button inside the scroller, roughly mid-screen.
func a_button(s: DragScroll) -> Button:
	var r := s.get_global_rect()
	for b in s.find_children("*", "Button", true, false):
		var br: Rect2 = b.get_global_rect()
		if b.is_visible_in_tree() and br.size.y > 40 and br.get_center().y > r.position.y + r.size.y * 0.3 and br.get_center().y < r.end.y - 100 and r.encloses(br):
			return b
	return null

func run() -> void:
	var s := sc()
	ok(s != null, "store page has a DragScroll")
	ok(s.max_scroll() > 500, "store page is scrollable (max %d)" % s.max_scroll())
	var mid := s.get_global_rect().get_center()

	# 1. Mouse wheel: a browser notch (factor 3.0) scrolls one fixed step, not 3/8 page.
	s.scroll_vertical = 0
	wheel(mid, true, 3.0)
	await frames(40)
	var v := s.get_v_scroll_bar().value
	ok(v > 100 and v < 140, "one wheel notch scrolls ~120px (got %d, page %d)" % [v, s.get_v_scroll_bar().page])
	wheel(mid, false, 3.0)
	await frames(40)
	ok(s.get_v_scroll_bar().value < 1, "wheel up returns to top")

	# 2. Drag starting on a button scrolls and does not click it.
	var b := a_button(s)
	ok(b != null, "found a button inside the list")
	var clicks := [0]
	b.pressed.connect(func(): clicks[0] += 1)
	var p := b.get_global_rect().get_center()
	press(p, true)
	await move(p, p + Vector2(0, -300), 12)
	var dragged := s.get_v_scroll_bar().value
	press(p + Vector2(0, -300), false)
	ok(dragged > 250, "drag up 300px from a button scrolls the list (got %d)" % dragged)
	await frames(2)
	ok(clicks[0] == 0, "button under the drag was not clicked")

	# 3. Fling keeps moving after release, then stops.
	await frames(10)
	var after := s.get_v_scroll_bar().value
	ok(after > dragged + 20, "fling continues after release (%d -> %d)" % [dragged, after])
	await frames(150)
	ok(not s.is_moving(), "fling comes to rest")

	# 4. A plain tap still clicks.
	s.get_v_scroll_bar().value = 0
	await frames(3)
	b = a_button(s)
	clicks = [0]
	b.pressed.connect(func(): clicks[0] += 1)
	p = b.get_global_rect().get_center()
	press(p, true)
	await move(p, p + Vector2(0, 4), 2)
	press(p + Vector2(0, 4), false)
	await frames(2)
	ok(clicks[0] == 1, "tap with 4px jitter clicks the button (clicks=%d)" % clicks[0])

	# 5. A game-state change (e.g. add to cart) rebuilds the page without losing the scroll.
	desk.go("browser")
	desk.apps.browser.last.erase("everythingnow")  # back to the long trending list
	desk.apps.browser.open_store("everythingnow")
	await frames(4)
	s = sc()
	var want := roundf(s.max_scroll() * 0.8)
	ok(want > 300, "trending list is long enough to test (%d)" % want)
	s.get_v_scroll_bar().value = want
	await frames(2)
	G.changed.emit()
	await frames(1)
	var s2 := sc()
	ok(s2 != s, "page was rebuilt")
	await frames(1)
	ok(absf(s2.get_v_scroll_bar().value - want) < 1, "scroll kept after rebuild on first drawn frame (got %d)" % s2.get_v_scroll_bar().value)

	# 6. Back from a product page returns to the same list position.
	await frames(6)  # let the restore settle
	want = roundf(s2.max_scroll() * 0.6)
	s2.get_v_scroll_bar().value = want
	await frames(2)
	desk.apps.browser.open_product("en_plush_stego")
	await frames(3)
	desk.apps.browser.back()
	await frames(2)
	ok(absf(sc().get_v_scroll_bar().value - want) < 1, "back restores list position (got %d)" % sc().get_v_scroll_bar().value)
