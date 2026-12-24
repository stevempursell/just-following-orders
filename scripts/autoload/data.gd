extends Node
## Loads all authored content from res://data. Everything gameplay-related is
## data-driven: cases, products, retailers, story beats and balance values.

var retailers: Dictionary = {}
var products: Dictionary = {}
var cases: Dictionary = {}
var customers: Dictionary = {}
var story: Dictionary = {}
var balance: Dictionary = {}
var deals: Dictionary = {}
var tacky: Dictionary = {} # Tacky the thumbtack: one tip per mechanic, shown once
var ads: Dictionary = {} # fake advertisers, where they run, and the rewarded offers
var retailer_order := ["everythingnow", "properly", "bargain", "industrial"]

func _ready() -> void:
	reload()

func reload() -> void:
	retailers = _load("res://data/retailers.json")
	cases = _load("res://data/cases.json")
	customers = _load("res://data/customers.json")
	story = _load("res://data/story.json")
	balance = _load("res://data/balance.json")
	deals = _load("res://data/deals.json")
	tacky = _load("res://data/tacky.json")
	ads = _load("res://data/ads.json")
	products.clear()
	Search.clear_cache()
	# WHAAT? isn't an approved vendor: its stock loads but never shows in vendor search.
	for r in retailer_order + ["whaat", "perks"]:
		var p := _load("res://data/products_%s.json" % r)
		# Second shelf: the wider catalog lives beside the original file.
		var more := "res://data/products_%s_more.json" % r
		if FileAccess.file_exists(more):
			p.merge(_load(more))
		for id in p:
			var prod: Dictionary = p[id]
			prod["id"] = id
			if not prod.has("retailer"):
				prod["retailer"] = r
			products[id] = prod

func _load(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Missing data file: " + path)
		return {}
	var txt := f.get_as_text()
	var d = JSON.parse_string(txt)
	if d == null:
		push_error("Bad JSON: " + path)
		return {}
	return d

func cost(action: String) -> int:
	return int(balance.get("time_costs", {}).get(action, 0))

func product(pid: String) -> Dictionary:
	return products.get(pid, {})

func products_of(retailer_id: String) -> Array:
	var out: Array = []
	for id in products:
		if products[id].retailer == retailer_id:
			out.append(products[id])
	return out

func ship_option(retailer_id: String, opt_id: String) -> Dictionary:
	return retailers.get(retailer_id, {}).get("ship", {}).get(opt_id, {})

func ship_options_for(pid: String) -> Array:
	var p := product(pid)
	var r: Dictionary = retailers.get(p.get("retailer", ""), {})
	var ids: Array = p.get("ship", r.get("default_ship", []))
	return ids

func customer(id: String) -> Dictionary:
	return customers.get(id, {"name": id, "color": "#777777", "role": ""})
