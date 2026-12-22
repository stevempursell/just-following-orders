class_name Search
extends RefCounted
## Retailer search. Each retailer's engine has a personality:
##  everythingnow: up to three sponsored listings first, and always room for one more ad.
##  properly: curated; only strong matches, at most 6.
##  bargain: fuzzy substring matching, so lots of near-misses.
##  industrial: strict matching, sorted by SKU.

static func tokenize(q: String) -> PackedStringArray:
	var clean := ""
	for ch in q.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			clean += ch
		else:
			clean += " "
	var out := PackedStringArray()
	for t in clean.split(" ", false):
		if t in ["a", "an", "the", "for", "of", "and", "with", "to", "in", "my", "me", "some", "that", "i"]:
			continue
		out.append(stem(t))
	return out

static func stem(t: String) -> String:
	if t.length() > 4 and t.ends_with("ies"):
		return t.substr(0, t.length() - 3) + "y"
	if t.length() > 3 and t.ends_with("es") and (t.ends_with("ches") or t.ends_with("shes") or t.ends_with("xes")):
		return t.substr(0, t.length() - 2)
	if t.length() > 3 and t.ends_with("s") and not t.ends_with("ss"):
		return t.substr(0, t.length() - 1)
	return t

## Tokenized listing text, cached: the catalog is static and hundreds of items deep.
static var _cache: Dictionary = {}

static func clear_cache() -> void:
	_cache.clear()

static func _words(p: Dictionary, field: String) -> PackedStringArray:
	var key := String(p.get("id", "")) + "|" + field
	if _cache.has(key):
		return _cache[key]
	var v = p.get(field, "")
	if v is Array:
		v = " ".join(PackedStringArray(v))
	var out := tokenize(String(v))
	if p.has("id"):
		_cache[key] = out
	return out

static func score(p: Dictionary, tokens: PackedStringArray, fuzzy: bool) -> Dictionary:
	var fields := {"name": 3.0, "keywords": 2.5, "category": 2.0, "desc": 0.6}
	var total := 0.0
	var matched := 0
	for t in tokens:
		var best := 0.0
		for f in fields:
			for w in _words(p, f):
				# Whole words beat partial ones ("cat" the pet over "catch").
				var hit := 0.0
				if w == t:
					hit = 1.0
				elif t.length() >= 3 and w.begins_with(t):
					hit = 0.6
				elif fuzzy and t.length() >= 4 and (w.find(t.substr(0, 4)) >= 0):
					hit = 0.4
				best = maxf(best, fields[f] * hit)
		if best > 0.0:
			matched += 1
			total += best
	return {"score": total, "matched": matched}

## Store front: a few standing features plus a shelf that changes daily.
static func front(products: Array, day: int) -> Array:
	var feat: Array = products.filter(func(p): return p.get("featured", false)).slice(0, 4)
	var rest: Array = products.filter(func(p): return not (p in feat))
	rest.sort_custom(func(a, b): return hash("%s@%d" % [a.id, day]) < hash("%s@%d" % [b.id, day]))
	return feat + rest.slice(0, 8)

static func run(query: String, products: Array, retailer_id: String) -> Array:
	var tokens := tokenize(query)
	if tokens.is_empty():
		var feat: Array = products.filter(func(p): return p.get("featured", false))
		if feat.is_empty():
			feat = products.slice(0, 8)
		return feat
	var fuzzy := retailer_id == "bargain"
	var scored: Array = []
	for p in products:
		var s := score(p, tokens, fuzzy)
		if s.matched == 0:
			continue
		var cover := float(s.matched) / tokens.size()
		var rank: float = s.score * (0.5 + cover)
		if retailer_id == "properly" and cover < 0.5:
			continue
		if retailer_id == "industrial" and cover < 0.99 and tokens.size() > 1 and s.matched < 2:
			continue
		scored.append({"p": p, "rank": rank})
	if retailer_id == "industrial":
		scored.sort_custom(func(a, b): return a.rank > b.rank if absf(a.rank - b.rank) > 2.0 else String(a.p.id) < String(b.p.id))
	else:
		scored.sort_custom(func(a, b): return a.rank > b.rank if not is_equal_approx(a.rank, b.rank) else String(a.p.id) < String(b.p.id))
	# In a deep catalog, drop the stragglers that only brush against the query.
	if scored.size() > 12 and retailer_id != "bargain":
		var floor_rank: float = scored.reduce(func(m, x): return maxf(m, x.rank), 0.0) * 0.2
		var kept := scored.filter(func(x): return x.rank >= floor_rank)
		if kept.size() >= 6:
			scored = kept
	if retailer_id == "everythingnow":
		# Paid placement: the three best-matching sponsored listings go first.
		var ads := scored.filter(func(x): return x.p.get("sponsored", false)).slice(0, 3)
		scored = ads + scored.filter(func(x): return not (x in ads))
	var out: Array = scored.map(func(x): return x.p)
	if retailer_id == "everythingnow" and not out.is_empty():
		# The everything-store always finds room for an ad.
		for p in products:
			if p.get("ad_anywhere", false) and not (p in out):
				out.insert(mini(2, out.size()), p)
				break
	if retailer_id == "properly":
		out = out.slice(0, 6)
	return out
