extends AppView
## Browser: a Safari-style browser inside PAL, above the tabs. The four approved
## vendors, WHAAT?, the Associate Store and the local paper are each their own
## website with its own look, search behavior and voice.

const HOSTS := {
	"everythingnow": "everythingnow.com", "properly": "properly.co", "bargain": "bargainbasement.biz",
	"industrial": "isd-supply.com", "whaat": "whaat.biz", "perks": "intranet.provision.co",
	"ledger": "oakhavenledger.com", "compare": "compare.provision.co",
}
const SF_BLUE := Color("#0A63D8")
const SF_BLUE_DARK := Color("#5AA2FF")

var sf_title: Label
var sf_host: Label
var url_lbl: Label
var url_lock: Icon
var tb_back: Button
var tb_fwd: Button
var controls: Control # the row that sits on top of the tabs
var _fwd: Array = [] # pages you went back from, for the forward button

const PAGE := 12 # results per page; more on request, so long lists stay light
var _all_cats := {} # retailer -> true once every department is showing
var last := {} # retailer -> {query, results: [pid], label}
var compare_list: Array = []

const LIGHT_THEMES := {
	"everythingnow": {"bg": Color("#FF6A13"), "fg": Color("#FFFFFF"), "font": "display", "page": Color("#F4F4F2"), "price": Color("#B12704"), "card": Color("#FFFFFF"), "ink": Color("#151515"), "logo": "everything·now"},
	"properly": {"bg": Color("#F6F1EA"), "fg": Color("#1B1B1B"), "font": "serif", "page": Color("#F6F1EA"), "price": Color("#1B1B1B"), "card": Color("#FFFDF9"), "ink": Color("#1B1B1B"), "logo": "properly."},
	"bargain": {"bg": Color("#E8261C"), "fg": Color("#FFF200"), "font": "bargain", "page": Color("#FFF4C2"), "price": Color("#E8261C"), "card": Color("#FFFFFF"), "ink": Color("#2A1400"), "logo": "BARGAIN BASEMENT", "hsize": 26},
	"industrial": {"bg": Color("#2B2F33"), "fg": Color("#F2B705"), "font": "mono_bold", "page": Color("#ECEEF0"), "price": Color("#1A1D20"), "card": Color("#FFFFFF"), "ink": Color("#1A1D20"), "logo": "ISD // INDUSTRIAL SOLUTIONS DIRECT", "hsize": 19},
	"whaat": {"bg": Color("#2A0F4A"), "fg": Color("#FFD400"), "font": "bargain", "page": Color("#F4EEFB"), "price": Color("#5B2B8C"), "card": Color("#FFFFFF"), "ink": Color("#1A0B2E"), "logo": "WHAAT?", "hsize": 30},
	"ledger": {"bg": Color("#222222"), "fg": Color("#F3EEE3"), "font": "serif", "page": Color("#F3EEE3"), "logo": "The Oakhaven Ledger"},
}

# Vendor sites keep their brand header in dark mode; page, cards and text go dark.
var THEMES: Dictionary = _themes()

static func _themes() -> Dictionary:
	var out := LIGHT_THEMES.duplicate(true)
	if not UI.dark:
		return out
	for rid in out:
		var th: Dictionary = out[rid]
		th.page = UI.tint(th.page)
		if th.has("card"):
			th.card = UI.CARD
		if th.has("ink"):
			th.ink = UI.INK
		if th.has("price"):
			th.price = UI.tone(th.price)
	out.properly.bg = Color("#1C1A17")
	out.properly.fg = Color("#EDE6DA")
	out.ledger.fg = Color("#EDE6DA")
	return out

func root_page() -> Dictionary:
	return {"title": "Favorites", "noscroll": true, "build": _build_home}

# ----------------------------------------------------------- Safari chrome

func setup(d: Node, name_: String) -> void:
	super.setup(d, name_)
	var top := _sf_top()
	add_child(top)
	move_child(top, 0)
	controls = _sf_bottom()
	add_child(controls)
	render()

func _sf_bg() -> Color:
	return Color("#F7F7F8") if not UI.dark else UI.PANEL

func _sf_blue() -> Color:
	return SF_BLUE if not UI.dark else SF_BLUE_DARK

func _sf_top() -> Control:
	var p := PanelContainer.new()
	var sb := UI.box(_sf_bg())
	sb.border_color = UI.LINE
	sb.border_width_bottom = 2
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", sb)
	var h := UI.hbox(8)
	var done := Button.new()
	done.flat = true
	done.text = "Done"
	done.focus_mode = Control.FOCUS_NONE
	done.custom_minimum_size = Vector2(130, 72)
	done.alignment = HORIZONTAL_ALIGNMENT_LEFT
	done.add_theme_font_override("font", UI.font("bold"))
	done.add_theme_font_size_override("font_size", UI.s(UI.BODY))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		done.add_theme_color_override(st, _sf_blue())
	done.pressed.connect(func():
		Sfx.play("tap")
		desk.close_browser())
	h.add_child(done)
	var mid := UI.vbox(0)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	sf_title = UI.lbl("", UI.SMALL, UI.INK, "bold", false)
	sf_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sf_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sf_title.clip_text = true
	sf_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(sf_title)
	sf_host = UI.lbl("", UI.TINY, UI.INK2, "regular", false)
	sf_host.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sf_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(sf_host)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mid)
	var right := Control.new()
	right.custom_minimum_size = Vector2(130, 0)
	h.add_child(right)
	p.add_child(h)
	return p

## One row above the tabs: back, forward, address, favorites. Cart and Chats
## are tabs, so they aren't repeated here.
func _sf_bottom() -> Control:
	var p := PanelContainer.new()
	var sb := UI.box(_sf_bg())
	sb.border_color = UI.LINE
	sb.border_width_top = 2
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	var row := UI.hbox(6)
	tb_back = _tb_button("back", _sf_back)
	row.add_child(tb_back)
	tb_fwd = _tb_button("fwd", _sf_forward)
	row.add_child(tb_fwd)
	var pill := UI.hbox(8)
	pill.alignment = BoxContainer.ALIGNMENT_CENTER
	url_lock = Icon.make("lock", UI.INK2, 26)
	url_lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.add_child(url_lock)
	url_lbl = UI.lbl("", UI.SMALL, UI.INK, "medium", false)
	pill.add_child(url_lbl)
	var url := UI.tappable(pill, func(): reset(), Color("#E6E6EA") if not UI.dark else UI.CARD, Color.TRANSPARENT, 22, 14)
	url.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	url.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(url)
	row.add_child(_tb_button("book", func(): reset()))
	p.add_child(row)
	return p

func _tb_button(icon: String, cb: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(76, 76)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(Icon.make(icon, _sf_blue(), 38))
	b.add_child(cc)
	b.pressed.connect(func():
		if b.disabled:
			return
		Sfx.play("tap")
		cb.call())
	return b

func _tb_enable(b: Button, on: bool) -> void:
	b.disabled = not on
	(b.get_child(0).get_child(0) as Icon).set_color(_sf_blue() if on else UI.with_alpha(UI.INK2, 0.4))

func _sf_back() -> void:
	if stack.size() > 1:
		_fwd.append(stack[-1])
		back()

## Android's Back does what the toolbar's back arrow does, so forward still works.
func go_back() -> bool:
	if stack.size() < 2:
		return false
	_sf_back()
	return true

func _sf_forward() -> void:
	if _fwd.is_empty():
		return
	_remember_scroll()
	stack.append(_fwd.pop_back())
	render(true)

func push(page: Dictionary) -> void:
	_fwd.clear()
	super.push(page)

func reset() -> void:
	_fwd.clear()
	super.reset()

func render(top: bool = false) -> void:
	super.render(top)
	back_btn.visible = false
	# The site's own banner shows on sites; the start page has no banner.
	header.visible = stack.size() > 1
	var hb: StyleBoxFlat = header.get_theme_stylebox("panel")
	if hb:
		hb.content_margin_left = 24
	update_chrome()

## Title, address and toolbar state for the page on top.
func update_chrome() -> void:
	if sf_title == null or stack.is_empty():
		return
	var page: Dictionary = stack[-1]
	var host := String(page.get("host", ""))
	sf_title.text = String(page.get("sf_title", page.get("title", "")))
	sf_host.text = host
	sf_host.visible = host != ""
	url_lbl.text = host if host != "" else "Search or enter website"
	url_lbl.add_theme_color_override("font_color", UI.INK if host != "" else UI.INK2)
	url_lock.visible = host != ""
	_tb_enable(tb_back, stack.size() > 1)
	_tb_enable(tb_fwd, not _fwd.is_empty())

func _strip() -> Control:
	if desk.active_case != "" and G.case_inst(desk.active_case).get("state", "") in ["new", "open", "ordered"]:
		return W.case_strip(desk.active_case, func(): desk.open_case(desk.active_case))
	return null

func _wrap(content: Control) -> Control:
	# Put the case strip above a scrolled page; used for noscroll pages.
	var v := UI.vbox(0)
	v.add_theme_constant_override("separation", 0)
	var s := _strip()
	if s:
		v.add_child(s)
	var sc := UI.scroll(UI.margin(content, 22, 22, 22, 140))
	v.add_child(sc)
	if not compare_list.is_empty():
		v.add_child(_compare_tray())
	return v

func _build_home() -> Control:
	var v := UI.vbox(16)
	v.add_child(UI.lbl("Favorites", UI.H1, UI.INK, "black"))
	v.add_child(UI.lbl("Provision approved vendors. Charge every purchase to a case.", UI.SMALL, UI.INK2))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for rid in Data.retailer_order:
		grid.add_child(_tile(rid))
	v.add_child(grid)
	v.add_child(_store_tile())
	v.add_child(_whaat_tile())
	v.add_child(_ledger_tile())
	if Ads.daytime():
		v.add_child(_sponsored_tiles())
	return _wrap(v)

func _tile(rid: String) -> Control:
	var th: Dictionary = THEMES[rid]
	var r: Dictionary = Data.retailers[rid]
	var tv := UI.vbox(8)
	tv.custom_minimum_size = Vector2(0, 190)
	var logo := UI.lbl(th.logo, UI.H2 if rid != "industrial" else UI.SMALL, th.fg, th.font)
	tv.add_child(logo)
	tv.add_child(UI.spacer(0, true))
	tv.add_child(UI.lbl(r.tagline, UI.TINY, Color(th.fg, 0.85), "medium"))
	var b := UI.tappable(tv, func(): open_store(rid), th.bg, Color("#00000022") if rid == "properly" else Color.TRANSPARENT, 18, 20)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b

func _ledger_tile() -> Control:
	var th: Dictionary = THEMES.ledger
	var h := UI.hbox(16)
	h.add_child(Icon.make("news", th.fg, 48))
	var vv := UI.vbox(2)
	vv.add_child(UI.lbl(th.logo, UI.H2, th.fg, "serif"))
	var unread := G.unread_news()
	vv.add_child(UI.lbl(("%d new stories" % unread) if unread > 0 else "Local news", UI.SMALL, Color(th.fg, 0.75)))
	h.add_child(vv)
	return UI.tappable(h, open_ledger, th.bg, Color.TRANSPARENT, 18, 22)

# ----------------------------------------------------------- store

func store_theme(rid: String) -> Dictionary:
	var th: Dictionary = THEMES[rid]
	return {"bg": th.bg, "fg": th.fg, "font": th.font, "size": th.get("hsize", UI.H2)}

func open_store(rid: String) -> void:
	stack.resize(1)
	push({"title": THEMES[rid].logo, "sf_title": Data.retailers[rid].name, "host": HOSTS[rid], "theme": store_theme(rid), "noscroll": true, "build": func(): return _build_store(rid)})
	if rid == "properly" and Ads.daytime() and Ads.first_today("campaign"):
		Ads.watch("campaign", Ads.pick(Ads.cfg("sites").properly), Callable(), "skip")

func _build_store(rid: String) -> Control:
	var th: Dictionary = THEMES[rid]
	var r: Dictionary = Data.retailers[rid]
	var v := UI.vbox(14)
	# search
	var sh := UI.hbox(10)
	var le := LineEdit.new()
	le.placeholder_text = {"everythingnow": "Search 4.1 billion products", "properly": "search, gently", "bargain": "WHAT YOU WANT??", "industrial": "Part no., keyword, spec"}[rid]
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.custom_minimum_size.y = 76
	le.text = last.get(rid, {}).get("query", "")
	le.clear_button_enabled = true
	le.virtual_keyboard_enabled = true
	var go := func():
		_do_search(rid, le.text)
	le.text_submitted.connect(func(_t): go.call())
	sh.add_child(le)
	var sb := UI.btn("Search", go, "custom", UI.SMALL, [th.bg if rid != "properly" else UI.SLAB, th.fg if rid != "properly" else Color.WHITE])
	sh.add_child(sb)
	v.add_child(sh)
	v.add_child(UI.lbl("Searching takes %d min. Repeat searches are free." % G.action_cost("search"), UI.TINY, UI.INK2))
	# categories
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	var cats := G.categories(rid)
	var all_cats: bool = _all_cats.get(rid, false) or cats.size() <= 10
	for cat in (cats if all_cats else cats.slice(0, 8)):
		var cb := UI.btn(cat, func(): _do_category(rid, cat), "secondary", UI.TINY)
		cb.custom_minimum_size = Vector2(0, 52)
		flow.add_child(cb)
	if not all_cats:
		var ab := UI.btn("All departments (%d)" % cats.size(), func():
			_all_cats[rid] = true
			render(), "primary", UI.TINY)
		ab.custom_minimum_size = Vector2(0, 52)
		flow.add_child(ab)
	v.add_child(flow)
	if rid == "bargain" and Ads.daytime():
		v.add_child(_visitor_box())
	# policy
	var pol := UI.panel(Color(th.bg, 0.10) if rid != "properly" else UI.tint(Color("#EAE2D6")), 12, 14)
	pol.add_child(UI.lbl("Shipping: " + r.policy, UI.TINY, th.ink if th.has("ink") else UI.INK, "medium"))
	v.add_child(pol)
	# results
	var state: Dictionary = last.get(rid, {})
	if state.is_empty():
		v.add_child(UI.lbl({"everythingnow": "Trending now", "properly": "this season", "bargain": "HOT DEAL TODAY!!!", "industrial": "FEATURED STOCK"}[rid], UI.BODY, th.ink, th.font if rid != "industrial" else "mono_bold"))
		var front := Search.front(Data.products_of(rid), int(G.state.day))
		for i in front.size():
			v.add_child(_result_row(front[i]))
			_store_ad(v, rid, i)
	else:
		var res: Array = state.results
		v.add_child(UI.lbl("%d results for \"%s\"" % [res.size(), state.label], UI.SMALL, UI.INK2, "medium"))
		if res.is_empty():
			v.add_child(UI.lbl({"everythingnow": "No results. Have you tried buying something else?", "properly": "nothing here suits that, yet.", "bargain": "NO FOUND!! TRY OTHER WORD!!", "industrial": "0 MATCHES. CHECK SPELLING OR CONTACT YOUR ACCOUNT REP."}[rid], UI.BODY, UI.INK2))
		var shown := int(state.get("shown", PAGE))
		if rid == "everythingnow" and Ads.daytime():
			v.add_child(_search_ad(String(state.label)))
		for i in mini(shown, res.size()):
			v.add_child(_result_row(Data.product(res[i])))
			_store_ad(v, rid, i)
		if res.size() > shown:
			v.add_child(UI.btn("Show more (%d left)" % (res.size() - shown), func():
				last[rid]["shown"] = shown + PAGE
				render(), "secondary", UI.SMALL))
	var page := _wrap(v)
	page.add_theme_stylebox_override("panel", UI.box(th.page))
	var bgp := PanelContainer.new()
	bgp.add_theme_stylebox_override("panel", UI.box(th.page))
	bgp.add_child(page)
	return bgp

func _do_search(rid: String, q: String) -> void:
	if q.strip_edges() == "":
		return
	Sfx.play("type")
	var res := G.search(rid, q)
	last[rid] = {"query": q, "label": q, "results": res.map(func(p): return p.id)}
	render()

func _do_category(rid: String, cat: String) -> void:
	var res := G.browse_category(rid, cat)
	last[rid] = {"query": "", "label": cat, "results": res.map(func(p): return p.id)}
	render()

func _price_lbl(p: Dictionary, size: int) -> Control:
	var rid: String = p.retailer
	var th: Dictionary = THEMES[rid]
	var h := UI.hbox(8)
	var txt := UI.money(float(p.price))
	if rid == "properly":
		h.add_child(UI.lbl(txt, size, th.price, "serif", false))
	elif rid == "bargain":
		var was := float(p.price) * (4.0 + absi(hash(p.id)) % 5)
		var wl := UI.lbl(UI.money(was), UI.TINY, UI.INK2, "regular", false)
		h.add_child(UI.lbl(txt, size, th.price, "bargain", false))
		h.add_child(wl)
	elif rid == "industrial":
		h.add_child(UI.lbl(txt + (" /ea" if int(p.get("moq", 1)) <= 1 else " /unit"), size, th.price, "mono_bold", false))
	else:
		h.add_child(UI.lbl(txt, size, th.price, "black", false))
	return h

func _badges(p: Dictionary) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	if p.get("sponsored", false):
		f.add_child(UI.chip("Sponsored", Color("#E6E6E6"), Color("#555555")))
	var ship := Data.ship_options_for(p.id)
	if "en_now" in ship:
		f.add_child(UI.chip("NOW same-day", Color("#1C6FD1")))
	if "en_digital" in ship:
		f.add_child(UI.chip("Digital delivery", Color("#1C6FD1")))
	if "isd_spec" in ship:
		f.add_child(UI.chip("Specialty freight", Color("#2B2F33"), Color("#F2B705")))
	if int(p.get("moq", 1)) > 1:
		f.add_child(UI.chip("MOQ %d" % int(p.moq), Color("#F2B705"), Color("#1A1D20")))
	if p.id in compare_list:
		f.add_child(UI.chip("Comparing", UI.TEAL))
	return f

func _result_row(p: Dictionary) -> Control:
	var rid: String = p.retailer
	var th: Dictionary = THEMES[rid]
	var h := UI.hbox(16)
	var art := ProductArt.new().setup(p, Vector2(150, 150))
	h.add_child(art)
	var v := UI.vbox(4)
	var nk: String = {"everythingnow": "medium", "properly": "serif", "bargain": "bold", "industrial": "mono"}[rid]
	var name_l := UI.lbl(p.name, UI.SMALL if rid != "properly" else UI.BODY, th.ink, nk)
	v.add_child(name_l)
	if rid == "industrial":
		v.add_child(UI.lbl("SKU " + p.id.to_upper().replace("ISD_", "ISD-"), UI.TINY, UI.INK2, "mono"))
	var rr := UI.hbox(6)
	rr.add_child(UI.stars(float(p.get("rating", 0)), UI.TINY))
	rr.add_child(UI.lbl("(%s)" % str(int(p.get("review_count", 0))), UI.TINY, UI.INK2, "regular", false))
	v.add_child(rr)
	v.add_child(_price_lbl(p, UI.BODY))
	v.add_child(_badges(p))
	h.add_child(v)
	var bg: Color = th.get("card", UI.PANEL)
	var b := UI.tappable(h, func(): open_product(p.id), bg, Color("#00000014"), 10 if rid != "properly" else 0, 16)
	return b

# ----------------------------------------------------------- product

func open_product(pid: String) -> void:
	G.inspect(pid)
	var p := Data.product(pid)
	push({"title": THEMES[p.retailer].logo, "sf_title": String(p.name).get_slice(",", 0), "host": HOSTS[p.retailer], "theme": store_theme(p.retailer), "noscroll": true, "build": func(): return _build_product(pid)})

func _build_product(pid: String) -> Control:
	var p := Data.product(pid)
	var rid: String = p.retailer
	var th: Dictionary = THEMES[rid]
	var v := UI.vbox(16)
	var art := ProductArt.new().setup(p, Vector2(0, 420))
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var art_box := UI.panel(Color.WHITE, 14, 0)
	art_box.add_child(art)
	v.add_child(art_box)
	if rid == "bargain":
		v.add_child(UI.lbl("*photo for reference", UI.TINY, UI.INK2))
	v.add_child(_badges(p))
	var nk: String = {"everythingnow": "bold", "properly": "serif", "bargain": "bargain", "industrial": "mono_bold"}[rid]
	v.add_child(UI.lbl(p.name, UI.H2 if rid != "bargain" else UI.BODY, th.ink, nk))
	v.add_child(UI.lbl(("Sold by " if rid != "properly" else "from ") + String(p.get("seller", Data.retailers[rid].name)), UI.SMALL, UI.INK2))
	var rr := UI.hbox(8)
	rr.add_child(UI.stars(float(p.get("rating", 0)), UI.BODY))
	rr.add_child(UI.lbl("%.1f · %d ratings" % [float(p.get("rating", 0)), int(p.get("review_count", 0))], UI.SMALL, UI.INK2, "regular", false))
	v.add_child(rr)
	v.add_child(_price_lbl(p, UI.H1))
	# buy row
	var in_cart := 0
	for it in G.state.cart:
		if it.pid == pid:
			in_cart = int(it.qty)
	var moq := int(p.get("moq", 1))
	var buy := UI.hbox(12)
	var add := UI.btn("Add to cart" if in_cart == 0 else "In cart (%d) · Add more" % in_cart, func():
		G.cart_add(pid, moq if in_cart == 0 else 1)
		Sfx.play("cash", 1.3)
		desk.toast("cart", "Added to cart", p.name), "custom", UI.BODY, [th.bg if rid != "properly" else UI.SLAB, th.fg if rid != "properly" else Color.WHITE])
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy.add_child(add)
	var cmp_on: bool = pid in compare_list
	var cmp := UI.btn("Compare ✓" if cmp_on else "Compare", func(): _toggle_compare(pid), "secondary", UI.SMALL)
	buy.add_child(cmp)
	v.add_child(buy)
	if moq > 1:
		v.add_child(UI.lbl("Minimum order quantity: %d units. Units are added at the minimum." % moq, UI.SMALL, UI.CORAL, "bold"))
	if float(p.get("units", 1)) != 1.0:
		v.add_child(UI.lbl("Each unit: %s kg" % str(p.units), UI.SMALL, UI.INK2, "medium"))
	# description
	v.add_child(_heading("About this item", rid))
	v.add_child(UI.rich(UI.esc(String(p.get("desc", ""))), UI.SMALL, th.ink, "regular" if rid != "industrial" else "mono"))
	# specs
	v.add_child(_heading("Specifications", rid))
	var specs := UI.panel(UI.CARD, 12, 16, Color("#00000018"), 2)
	var sv := UI.vbox(8)
	var specs_d: Dictionary = p.get("specs", {})
	for k in specs_d:
		var row := UI.hbox(12)
		var kl := UI.lbl(k, UI.SMALL, UI.INK2, "mono" if rid == "industrial" else "medium")
		kl.custom_minimum_size.x = 230
		kl.size_flags_horizontal = Control.SIZE_FILL
		row.add_child(kl)
		row.add_child(UI.lbl(str(specs_d[k]), UI.SMALL, UI.INK, "mono" if rid == "industrial" else "regular"))
		sv.add_child(row)
	specs.add_child(sv)
	v.add_child(specs)
	# shipping
	v.add_child(_heading("Delivery if ordered now", rid))
	var shipv := UI.vbox(8)
	for sid in Data.ship_options_for(pid):
		var opt := Data.ship_option(rid, sid)
		var q := Shipping.quote(opt, G.now(), "preview", float(p.price))
		var row := UI.hbox(10)
		row.add_child(UI.lbl(opt.name, UI.SMALL, UI.INK, "bold"))
		var txt: String = Shipping.window_label(q, G.now()) if q.available else q.reason
		row.add_child(UI.lbl(txt, UI.SMALL, UI.INK if q.available else UI.CORAL, "regular"))
		row.add_child(UI.lbl("Free" if q.price == 0 else UI.money(q.price), UI.SMALL, UI.INK2, "medium", false))
		shipv.add_child(row)
	v.add_child(shipv)
	# reviews
	var reviews: Array = p.get("reviews", [])
	v.add_child(_heading("Customer reviews", rid))
	if not G.has_read_reviews(pid):
		v.add_child(UI.btn("Read %d reviews  (%d min)" % [reviews.size(), G.action_cost("reviews")], func():
			G.read_reviews(pid)
			Sfx.play("page")
			render(), "secondary"))
	else:
		for rv in reviews:
			v.add_child(_review(rv, rid))
	return _wrap(_page_bg(v, th))

func _page_bg(v: Control, th: Dictionary) -> Control:
	return v

func _heading(t: String, rid: String) -> Label:
	var th: Dictionary = THEMES[rid]
	match rid:
		"properly": return UI.lbl(t.to_lower(), UI.H2, th.ink, "serif")
		"bargain": return UI.lbl(t.to_upper() + "!!", UI.BODY, Color("#E8261C"), "bargain")
		"industrial": return UI.lbl("// " + t.to_upper(), UI.SMALL, th.ink, "mono_bold")
	return UI.lbl(t, UI.BODY, th.ink, "black")

func _review(rv: Dictionary, rid: String) -> Control:
	var p := UI.panel(UI.CARD, 12, 16, Color("#00000014"), 2)
	var v := UI.vbox(6)
	var top := UI.hbox(8)
	top.add_child(UI.stars(float(rv.get("stars", 0)), UI.SMALL))
	top.add_child(UI.lbl(String(rv.get("title", "")), UI.SMALL, UI.INK, "bold"))
	v.add_child(top)
	var who := String(rv.get("name", "Anonymous"))
	if rv.get("verified", false):
		who += " · Verified purchase"
	v.add_child(UI.lbl(who, UI.TINY, UI.INK2))
	v.add_child(UI.rich(UI.esc(String(rv.get("text", ""))), UI.SMALL, UI.INK, "regular" if rid != "industrial" else "mono"))
	p.add_child(v)
	return p

# ----------------------------------------------------------- compare

func _toggle_compare(pid: String) -> void:
	if pid in compare_list:
		compare_list.erase(pid)
	else:
		if compare_list.size() >= 3:
			compare_list.pop_front()
		compare_list.append(pid)
	render()

func _compare_tray() -> Control:
	var h := UI.hbox(12)
	h.add_child(Icon.make("compare", Color.WHITE, 36))
	h.add_child(UI.lbl("Comparing %d item%s" % [compare_list.size(), "" if compare_list.size() == 1 else "s"], UI.SMALL, Color.WHITE, "bold"))
	h.add_child(UI.spacer())
	var clear := UI.btn("Clear", func():
		compare_list.clear()
		render(), "custom", UI.TINY, [Color(1, 1, 1, 0.15), Color.WHITE])
	clear.custom_minimum_size = Vector2(0, 56)
	h.add_child(clear)
	var go := UI.btn("Compare", open_compare, "custom", UI.TINY, [Color.WHITE, Color("#155E56")])
	go.custom_minimum_size = Vector2(0, 56)
	go.disabled = compare_list.size() < 2
	h.add_child(go)
	var p := UI.panel(Color("#155E56"), 0, 14)
	p.add_child(h)
	return p

func open_compare() -> void:
	G.compare(compare_list)
	push({"title": "Compare", "sf_title": "Provision Compare", "host": HOSTS.compare, "noscroll": true, "build": _build_compare})

func _build_compare() -> Control:
	var v := UI.vbox(14)
	var cols := UI.hbox(12)
	var keys: Array = []
	for pid in compare_list:
		for k in Data.product(pid).get("specs", {}):
			if not (k in keys):
				keys.append(k)
	for pid in compare_list:
		var p := Data.product(pid)
		var c := UI.vbox(8)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = 1.0
		var art := ProductArt.new().setup(p, Vector2(0, 180))
		art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_child(art)
		c.add_child(UI.lbl(Data.retailers[p.retailer].name, UI.TINY, UI.INK2, "bold"))
		var n := UI.lbl(p.name, UI.TINY, UI.INK, "bold")
		n.custom_minimum_size.y = 120
		c.add_child(n)
		c.add_child(UI.lbl(UI.money(float(p.price)), UI.BODY, UI.INK, "black"))
		c.add_child(UI.stars(float(p.get("rating", 0)), UI.TINY))
		if int(p.get("moq", 1)) > 1:
			c.add_child(UI.lbl("MOQ %d" % int(p.moq), UI.TINY, UI.CORAL, "bold"))
		var ships: Array = Data.ship_options_for(pid).map(func(s): return Data.ship_option(p.retailer, s).name)
		c.add_child(UI.lbl("Ships: " + ", ".join(PackedStringArray(ships)), UI.TINY, UI.INK2))
		for k in keys:
			var val = p.get("specs", {}).get(k, "—")
			var cell := UI.vbox(0)
			cell.add_child(UI.lbl(k, UI.TINY, UI.INK2, "medium"))
			cell.add_child(UI.lbl(str(val), UI.TINY, UI.INK, "regular"))
			c.add_child(cell)
		var b := UI.btn("Open", func(): open_product(pid), "secondary", UI.TINY)
		c.add_child(b)
		var pc := UI.panel(UI.PANEL, 14, 12, UI.LINE, 2)
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_child(c)
		cols.add_child(pc)
	v.add_child(cols)
	return _wrap(v)

# ----------------------------------------------------------- news

# ----------------------------------------------------------- Associate Store

const PK_BG := Color("#1F2A44")
const PK_FG := Color("#E9B949")

func _store_tile() -> Control:
	var v := UI.vbox(6)
	v.add_child(UI.lbl("Provision Associate Store", UI.H2, PK_FG, "black"))
	v.add_child(UI.lbl("Gear and décor for Desk 4.", UI.TINY, Color(1, 1, 1, 0.8), "medium"))
	v.add_child(UI.lbl("PAY %s  ·  OWED %s" % [UI.money(G.cash()), UI.money(G.debt())], UI.TINY, Color(1, 1, 1, 0.6), "mono_bold"))
	return UI.tappable(v, open_perks, PK_BG, Color.TRANSPARENT, 18, 22)

func open_perks() -> void:
	stack.resize(1)
	push({"title": "Associate Store", "sf_title": "Provision Associate Store", "host": HOSTS.perks, "theme": {"bg": PK_BG, "fg": PK_FG, "font": "black", "size": UI.H2}, "noscroll": true, "build": _build_perks})

func _build_perks() -> Control:
	var v := UI.vbox(14)
	desk.tacky("store")
	v.add_child(UI.lbl("PAY %s  ·  OWED %s" % [UI.money(G.cash()), UI.money(G.debt())], UI.SMALL, UI.INK, "mono_bold"))
	if Ads.daytime():
		v.add_child(_compliance_banner())
	var last_kind := ""
	for p in G.store_items():
		if p.perk.kind != last_kind:
			last_kind = p.perk.kind
			v.add_child(UI.lbl("GEAR: MAKES YOU FASTER (FOR NOW)" if last_kind == "gear" else "DÉCOR: MAKES YOU FEEL SOMETHING", UI.TINY, UI.INK2, "black"))
		v.add_child(_perk_card(p))
	return _wrap(v)

func _perk_card(p: Dictionary) -> Control:
	var h := UI.hbox(14)
	h.add_child(ProductArt.new().setup(p, Vector2(130, 130)))
	var tv := UI.vbox(4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.lbl(p.name, UI.SMALL, UI.INK, "bold"))
	tv.add_child(UI.lbl(String(p.perk.get("tag", "")), UI.TINY, UI.TEAL if p.perk.kind == "gear" else UI.INK2, "bold"))
	tv.add_child(UI.lbl(String(p.desc), UI.TINY, UI.INK2))
	var row := UI.hbox(10)
	row.add_child(UI.lbl(UI.money(float(p.price)), UI.H2, UI.INK, "black", false))
	row.add_child(UI.spacer())
	var mine: Array = G.state.desk.filter(func(e): return e.pid == p.id)
	if not mine.is_empty():
		var e: Dictionary = mine[-1]
		var st := "At Desk 4" if e.status == "desk" else ("Arrives " + Cal.fmt_abs(int(e.arrive_at)) if e.status == "transit" else "Held by Facilities")
		if G.gear_obsolete(e):
			st = "Obsolete"
		row.add_child(UI.chip(st, UI.CORAL if st in ["Obsolete", "Held by Facilities"] else UI.GREEN, Color.WHITE))
	elif G.is_working():
		row.add_child(UI.btn("Buy", func(): _confirm_perk(p), "custom", UI.SMALL, [PK_BG, PK_FG]))
	tv.add_child(row)
	h.add_child(tv)
	var pc := UI.panel(UI.CARD, 16, 16, UI.LINE, 2)
	pc.add_child(h)
	return pc

func _confirm_perk(p: Dictionary) -> void:
	var sp := G.store_split(float(p.price))
	var how := ""
	if float(sp.card) <= 0.0:
		how = "%s from PAY." % UI.money(float(sp.pay))
	elif float(sp.pay) <= 0.0:
		how = "%s on your balance." % UI.money(float(sp.card))
	else:
		how = "%s from PAY, %s on your balance." % [UI.money(float(sp.pay)), UI.money(float(sp.card))]
	var when := "Instant." if p.perk.get("instant", false) else "At Desk 4 tomorrow, 9:00 AM."
	desk.confirm("Treat yourself?", "%s\n\n%s %s\n\n%d min." % [String(p.name), how, when, G.action_cost("store_buy")], "Buy", func():
		var r := G.buy_store(p.id)
		if r.ok:
			Sfx.play("cash")
			desk.toast("order", "Bought for Desk 4", String(p.name).get_slice(" (", 0))
		else:
			desk.toast("error", "Couldn't buy", r.error))

# ----------------------------------------------------------- WHAAT?

const WH_BG := Color("#2A0F4A")
const WH_FG := Color("#FFD400")
const WH_PINK := Color("#FF3D7F")

func _whaat_tile() -> Control:
	var v := UI.vbox(6)
	var top := UI.hbox(10)
	top.add_child(UI.lbl("WHAAT?", UI.H2, WH_FG, "bargain", false))
	top.add_child(UI.spacer())
	top.add_child(UI.chip("NOT APPROVED", WH_PINK, Color.WHITE, UI.TINY))
	v.add_child(top)
	var live := ""
	for d in G.deals_on(int(G.state.day)):
		if d.kind != "daily" and G.deal_status(d) == "live":
			live = ("★ COLLECTOR DROP NOW" if d.kind == "collectible" else "⚡ LIGHTNING DEAL NOW") + " · ends " + Cal.fmt_clock(int(d.end))
	v.add_child(UI.lbl(live if live != "" else "One deal a day.", UI.TINY, Color(1, 1, 1, 0.85) if live == "" else WH_FG, "bold" if live != "" else "medium"))
	v.add_child(UI.lbl("Locker 4 · %d/%d" % [G.locker_used(), G.locker_slots()], UI.TINY, Color(1, 1, 1, 0.6), "medium"))
	return UI.tappable(v, open_whaat, WH_BG, Color.TRANSPARENT, 18, 22)

func open_whaat() -> void:
	G.browse_deals()
	stack.resize(1)
	push({"title": "WHAAT?", "host": HOSTS.whaat, "theme": store_theme("whaat"), "noscroll": true, "build": _build_whaat})

func _build_whaat() -> Control:
	var v := UI.vbox(16)
	desk.tacky("whaat")
	v.add_child(_locker_strip())
	var day := int(G.state.day)
	var shown := false
	var again := G.reopened_deal()
	if not again.is_empty():
		v.add_child(_deal_card(again, true))
	for d in G.deals_on(day):
		v.add_child(_deal_card(d))
		shown = true
	if not shown:
		v.add_child(UI.lbl("No deals today. That's a deal in itself.", UI.BODY, UI.INK2))
	v.add_child(UI.lbl("No refunds. No questions. WHAAT?", UI.TINY, UI.INK2, "bold"))
	var page := _wrap(v)
	var bgp := PanelContainer.new()
	bgp.add_theme_stylebox_override("panel", UI.box(THEMES.whaat.page))
	bgp.add_child(page)
	return bgp

func _locker_strip() -> Control:
	var p := UI.panel(Color("#2B2F33"), 14, 16)
	var vv := UI.vbox(6)
	var slots := G.locker_slots()
	vv.add_child(UI.lbl("LOCKER 4 · %d/%d" % [G.locker_used(), slots], UI.TINY, Color("#F2B705"), "mono_bold"))
	var any := false
	for e in G.state.locker:
		if not (e.status in ["transit", "in"]):
			continue
		any = true
		var nm := String(Data.product(e.pid).name).get_slice(" (", 0)
		var when := "in the locker" if e.status == "in" else "arrives " + Cal.fmt_abs(int(e.arrive_at))
		vv.add_child(UI.lbl("•  %s · %s" % [nm, when], UI.TINY, Color(1, 1, 1, 0.85)))
	if not any:
		vv.add_child(UI.lbl("Empty. It smells faintly of someone else's lunch.", UI.TINY, Color(1, 1, 1, 0.6)))
	p.add_child(vv)
	return p

func _deal_card(d: Dictionary, again: bool = false) -> Control:
	var st := G.deal_status(d)
	var lightning: bool = d.kind != "daily"
	var drop: bool = d.kind == "collectible"
	var p := Data.product(d.pid)
	var v := UI.vbox(10)
	var top := UI.hbox(10)
	top.add_child(UI.chip(("★ COLLECTOR DROP" if drop else "⚡ LIGHTNING DEAL") if lightning else "TODAY'S WHAAT?", WH_PINK if lightning else WH_BG, WH_FG if not lightning else Color.WHITE))
	top.add_child(UI.spacer())
	var when := ""
	match st:
		"upcoming": when = "starts " + Cal.fmt_clock(int(d.start))
		"live": when = "ends " + Cal.fmt_clock(G.day_end() if again else int(d.end))
		"ended": when = "ended"
		"bought": when = "bought"
	top.add_child(UI.lbl(when, UI.TINY, UI.CORAL if st == "live" and lightning else UI.INK2, "bold", false))
	v.add_child(top)
	if lightning and st == "upcoming":
		v.add_child(UI.lbl("???", UI.H1, THEMES.whaat.ink, "bargain"))
		v.add_child(UI.lbl("One figure, once, ever." if drop else "That's the lightning.", UI.SMALL, UI.INK2))
		if d.get("watch", false) and Ads.daytime():
			v.add_child(UI.btn("Watch an ad, see it now", func(): Ads.watch_deal(d), "custom", UI.BODY, [WH_BG, WH_FG]))
		return _card_wrap(v)
	var h := UI.hbox(16)
	h.add_child(ProductArt.new().setup(p, Vector2(170, 170)))
	var tv := UI.vbox(6)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.lbl(p.name, UI.SMALL, THEMES.whaat.ink, "bold"))
	var pr := UI.hbox(10)
	pr.add_child(UI.lbl(UI.money(G.deal_price(d)), UI.H1, THEMES.whaat.price, "bargain", false))
	if float(d.was) > float(d.price):
		pr.add_child(UI.lbl("was " + UI.money(float(d.was)), UI.TINY, UI.INK2, "medium", false))
	tv.add_child(pr)
	if lightning and st == "live" and not again and G.now() >= Cal.abs_time(int(d.day), int(d.start)):
		var claimed := clampi(30 + int(60.0 * float(G.now() - Cal.abs_time(int(d.day), int(d.start))) / maxf(1.0, float(int(d.end) - int(d.start)))), 30, 97)
		tv.add_child(UI.lbl("%d%% claimed" % claimed, UI.TINY, UI.CORAL, "bold"))
	h.add_child(tv)
	v.add_child(h)
	v.add_child(UI.lbl(String(p.desc), UI.SMALL, UI.INK))
	for k in p.get("specs", {}):
		v.add_child(W.kv(k, String(p.specs[k])))
	match st:
		"live":
			if lightning and G.state.flags.get("credit.restricted", false):
				v.add_child(UI.lbl("Card declined. Associate Credit: RESTRICTED.", UI.SMALL, UI.CORAL, "bold"))
			elif G.locker_free() <= 0:
				v.add_child(UI.lbl("Locker 4 is full.", UI.SMALL, UI.CORAL, "bold"))
			else:
				v.add_child(UI.btn("Buy it. WHAAT?", func(): _confirm_deal(d), "custom", UI.BODY, [WH_BG, WH_FG]))
		"bought":
			v.add_child(UI.lbl("Yours. Bound for Locker 4.", UI.SMALL, UI.GREEN, "bold"))
		"ended":
			v.add_child(UI.lbl("Gone. Like everything.", UI.SMALL, UI.INK2, "bold"))
	return _card_wrap(v)

func _card_wrap(v: Control) -> Control:
	var p := UI.panel(UI.CARD, 18, 20, UI.LINE, 2)
	p.add_child(v)
	return p

func _confirm_deal(d: Dictionary) -> void:
	var p := Data.product(d.pid)
	var q := Shipping.quote(Data.ship_option("whaat", "wh_locker"), G.now(), "wh")
	desk.confirm("Buy it?", "%s\n\n%s on your card. Locker 4, %s.\n\n%d min." % [String(p.name).get_slice(" (", 0), UI.money(G.deal_price(d)), Cal.fmt_abs(q.actual), G.action_cost("buy_deal")], "Buy", func():
		var r := G.buy_deal(d.id)
		if r.ok:
			Sfx.play("cash")
			desk.toast("order", "Bought on WHAAT?", "Arrives in Locker 4 " + Cal.fmt_abs(int(r.entry.arrive_at)))
		else:
			desk.toast("error", "Couldn't buy", r.error))

func open_ledger() -> void:
	stack.resize(1)
	push({"title": "The Oakhaven Ledger", "sf_title": "The Oakhaven Ledger", "host": HOSTS.ledger, "theme": store_theme("ledger"), "build": _build_ledger})

func _build_ledger() -> Control:
	var v := UI.vbox(14)
	v.add_child(UI.lbl("THE OAKHAVEN LEDGER", UI.H1, UI.INK, "serif"))
	v.add_child(UI.lbl(Cal.fmt_day_long(G.state.day) + " · Est. 1887 · \"All the news that fits.\"", UI.TINY, UI.INK2))
	v.add_child(UI.sep(UI.INK))
	var idx: Array = []
	for i in G.state.news.size():
		idx.append(i)
	idx.sort_custom(func(a, b): return G.state.news[a].t > G.state.news[b].t)
	for i in idx:
		var n: Dictionary = G.state.news[i]
		var nv := UI.vbox(4)
		nv.add_child(UI.lbl(Cal.fmt_day(Cal.day_of(int(n.t))).to_upper(), UI.TINY, UI.CORAL if not n.read else UI.INK2, "bold"))
		nv.add_child(UI.lbl(n.headline, UI.BODY, UI.INK, "serif"))
		if n.read:
			nv.add_child(UI.rich(UI.esc(n.body), UI.SMALL, UI.INK))
		else:
			nv.add_child(UI.lbl("Read story  (%d min)" % G.action_cost("read_news"), UI.TINY, UI.TEAL, "bold"))
		v.add_child(UI.tappable(nv, func(): G.read_news(i), UI.PANEL if not n.read else UI.tint(Color("#FBF8F1")), UI.LINE, 4, 18))
	return v

# ----------------------------------------------------------- adverts
## All flavour: none of these sell anything or cost any time.

## Every advert says so.
func _ad_tag(color: Color) -> Label:
	return UI.lbl("SPONSORED", UI.TINY, color, "bold", false)

func _sponsored_tiles() -> Control:
	var h := UI.hbox(14)
	var ids: Array = Ads.cfg("sites").tiles
	for n in 2:
		var id: String = Ads.pick(ids, n * 3)
		var b := Ads.brand(id)
		var fg := Color(b.fg)
		var tv := UI.vbox(6)
		tv.add_child(_ad_tag(Color(fg, 0.7)))
		tv.add_child(UI.lbl(b.name, UI.BODY, fg, b.font))
		tv.add_child(UI.lbl(b.tile, UI.TINY, Color(fg, 0.9), "medium"))
		h.add_child(UI.tappable(tv, func(): open_ad(id), Color(b.bg), Color.TRANSPARENT, 18, 18))
	return h

## Where an advert leads: one page, and a button that Provision IT has thoughts about.
func open_ad(id: String) -> void:
	var b := Ads.brand(id)
	push({"title": b.name, "host": b.host, "theme": {"bg": Color(b.bg), "fg": Color(b.fg), "font": b.font, "size": UI.H2}, "build": func(): return _build_ad(id)})

func _build_ad(id: String) -> Control:
	var b := Ads.brand(id)
	var v := UI.vbox(20)
	v.add_child(_ad_tag(UI.INK2))
	v.add_child(UI.lbl(b.tile, UI.H1, UI.INK, b.font))
	v.add_child(UI.lbl(b.land, UI.BODY, UI.INK))
	v.add_child(UI.btn(b.button, func(): desk.toast("error", "Blocked by Provision IT", "This site is not an approved vendor. Nice try."), "custom", UI.BODY, [Color(b.bg), Color(b.fg)]))
	return v

func _search_ad(query: String) -> Control:
	var row: Dictionary = Ads.pick(Ads.cfg("sites").everythingnow, absi(hash(query)) % 97)
	var b := Ads.brand(row.brand)
	var tv := UI.vbox(4)
	tv.add_child(_ad_tag(UI.INK2))
	tv.add_child(UI.lbl(String(row.text).replace("{q}", query), UI.SMALL, UI.INK, "medium"))
	tv.add_child(UI.lbl(b.name + "  ·  " + b.host, UI.TINY, UI.TEAL if not UI.dark else UI.TEAL_DARK, "bold"))
	return UI.tappable(tv, func(): open_ad(row.brand), UI.tint(Color("#EAF1F6")), Color.TRANSPARENT, 10, 16)

## Banners and classifieds between listings, after the 3rd and the 8th.
func _store_ad(v: VBoxContainer, rid: String, i: int) -> void:
	if not (i in [2, 7]) or not (rid in ["bargain", "industrial"]) or not Ads.daytime():
		return
	var ad: Dictionary = Ads.pick(Ads.cfg("sites")[rid], i)
	var tv := UI.vbox(4)
	var p: PanelContainer
	if rid == "bargain":
		p = UI.panel(Color("#FFF200"), 0, 18, Color("#E8261C"), 6)
		tv.add_child(_ad_tag(Color("#7A1200")))
		tv.add_child(UI.lbl(ad.title, UI.BODY, Color("#C4150C"), "bargain"))
		tv.add_child(UI.lbl(ad.text, UI.SMALL, Color("#2A1400"), "bold"))
	else:
		p = UI.panel(UI.tint(Color("#F7F3E6")), 0, 18, UI.INK2, 2)
		tv.add_child(UI.lbl("ADVERTISEMENT", UI.TINY, UI.INK2, "mono"))
		tv.add_child(UI.lbl(ad.title, UI.SMALL, UI.INK, "mono_bold"))
		tv.add_child(UI.lbl(ad.text, UI.TINY, UI.INK, "mono"))
	p.add_child(tv)
	v.add_child(p)

## Bargain Basement's prize box. Closing it, or claiming, lasts all day.
func _visitor_box() -> Control:
	var ad: Dictionary = Ads.cfg("sites").visitor
	if Ads.seen_today("visitor_closed"):
		return UI.gap(0)
	var p := UI.panel(Color("#1FA34A"), 0, 18, Color("#FFF200"), 6)
	var tv := UI.vbox(10)
	var top := UI.hbox(10)
	top.add_child(UI.lbl(ad.title, UI.BODY, Color("#FFF200"), "bargain"))
	var x := UI.btn("X", _close_visitor, "custom", UI.SMALL, [Color("#0E5C28"), Color.WHITE])
	x.custom_minimum_size = Vector2(72, 72)
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(x)
	tv.add_child(top)
	tv.add_child(UI.lbl(ad.text, UI.SMALL, Color.WHITE, "bold"))
	tv.add_child(UI.btn(ad.claim, func():
		desk.toast("deal", ad.claimed, "")
		_close_visitor(), "custom", UI.SMALL, [Color("#FFF200"), Color("#C4150C")]))
	p.add_child(tv)
	return p

func _close_visitor() -> void:
	Ads.first_today("visitor_closed")
	refresh()

func _compliance_banner() -> Control:
	var c := Ads.cfg("compliance")
	var done := Ads.seen_today("compliance")
	var tv := UI.vbox(4)
	tv.add_child(UI.lbl(c.done_banner if done else c.banner, UI.SMALL, Color.WHITE, "black"))
	tv.add_child(UI.lbl(c.done_text if done else c.text, UI.TINY, Color(1, 1, 1, 0.85), "medium"))
	var watch := func():
		if not Ads.seen_today("compliance"):
			Ads.watch("compliance", "compliance", func():
				Ads.first_today("compliance")
				G.commit()
				desk.toast("order", c.done_banner, c.toast), "forced")
	return UI.tappable(tv, watch, UI.PAL if done else Color("#B3362C"), Color.TRANSPARENT, 12, 18)
