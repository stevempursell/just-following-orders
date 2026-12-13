class_name Search
extends RefCounted
## Retailer search. Each retailer's engine has a personality:
##  everythingnow: sponsored listings float to the top, plus some that barely match.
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

static func _words(p: Dictionary, field: String) -> PackedStringArray:
	var v = p.get(field, "")
	if v is Array:
		v = " ".join(PackedStringArray(v))
	return tokenize(String(v))

static func score(p: Dictionary, tokens: PackedStringArray, fuzzy: bool) -> Dictionary:
	var fields := {"name": 3.0, "keywords": 2.5, "category": 2.0, "desc": 0.6}
	var total := 0.0
	var matched := 0
	for t in tokens:
		var best := 0.0
		for f in fields:
			for w in _words(p, f):
				var hit := false
				if w == t:
					hit = true
				elif t.length() >= 3 and w.begins_with(t):
					hit = true
				elif fuzzy and t.length() >= 4 and (w.find(t.substr(0, 4)) >= 0):
					hit = true
				if hit:
					best = maxf(best, fields[f])
		if best > 0.0:
			matched += 1
			total += best
	return {"score": total, "matched": matched}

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
		if retailer_id == "everythingnow" and p.get("sponsored", false):
			rank += 100.0
		scored.append({"p": p, "rank": rank})
	if retailer_id == "industrial":
		scored.sort_custom(func(a, b): return a.rank > b.rank if absf(a.rank - b.rank) > 2.0 else String(a.p.id) < String(b.p.id))
	else:
		scored.sort_custom(func(a, b): return a.rank > b.rank)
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
