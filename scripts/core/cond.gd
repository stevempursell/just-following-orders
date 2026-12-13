class_name Cond
extends RefCounted
## Tiny condition language for data-driven content.
## A condition list is ANDed. Each entry is one of:
##   ["flag"]                 -> flag is truthy
##   ["!flag"]                -> flag is falsy/missing
##   ["flag", "op", value]    -> op in == != < <= > >= has
##   {"any": [cond, cond]}    -> OR group

static func check(conds, flags: Dictionary) -> bool:
	if conds == null:
		return true
	for c in conds:
		if not check_one(c, flags):
			return false
	return true

static func check_one(c, flags: Dictionary) -> bool:
	if c is Dictionary and c.has("any"):
		for sub in c["any"]:
			if check_one(sub, flags):
				return true
		return false
	if c is String:
		c = [c]
	if not (c is Array) or c.is_empty():
		return true
	var key: String = c[0]
	if c.size() == 1:
		if key.begins_with("!"):
			return not truthy(flags.get(key.substr(1)))
		return truthy(flags.get(key))
	var op: String = c[1]
	var v = c[2] if c.size() > 2 else null
	var have = flags.get(key)
	match op:
		"==": return _eq(have, v)
		"!=": return not _eq(have, v)
		"<": return have != null and float(have) < float(v)
		"<=": return have != null and float(have) <= float(v)
		">": return have != null and float(have) > float(v)
		">=": return have != null and float(have) >= float(v)
		"has": return have is Array and v in have
		"!has": return not (have is Array and v in have)
	return false

static func truthy(v) -> bool:
	if v == null:
		return false
	if v is bool:
		return v
	if v is int or v is float:
		return v != 0
	if v is String:
		return v != ""
	if v is Array or v is Dictionary:
		return not v.is_empty()
	return true

static func _eq(a, b) -> bool:
	if a == null or b == null:
		return a == b
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	return str(a) == str(b)
