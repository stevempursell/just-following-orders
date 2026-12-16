class_name Evaluator
extends RefCounted
## Scores a case (customer assignment) from the orders charged to it.
## Case data (data/cases.json) defines slots, each with a "fits" table:
##   "fits": { "<product_id>": [score 1-5, "customer reaction"] }
## Score modifiers: short quantity, late delivery, too-early delivery.

## products: Dictionary pid -> product def (for "units").
static func evaluate(case_def: Dictionary, orders: Array, products: Dictionary) -> Dictionary:
	var res := {
		"stars": 1, "slots": [], "late": false, "late_days": 0, "early": false,
		"spend": 0.0, "budget": float(case_def.get("budget", 0)), "over_budget": false,
		"delivered_at": -1, "lines": [], "best_pids": [], "fulfilled": false,
	}
	# Gather items with their delivery time.
	var items: Array = []
	var last_delivery := -1
	for o in orders:
		res.spend += float(o.get("total", 0.0))
		for it in o.get("items", []):
			items.append({"pid": it.pid, "qty": int(it.qty), "at": int(o.get("deliver_at", 0))})
	res.over_budget = res.spend > res.budget + 0.005
	var slots: Array = case_def.get("slots", [])
	if slots.is_empty():
		return res
	var total_score := 0.0
	var all_present := true
	for slot in slots:
		var fits: Dictionary = slot.get("fits", {})
		var best_pid := ""
		var best_score := -1
		var best_fb := ""
		var best_at := -1
		for it in items:
			if not fits.has(it.pid):
				continue
			var f: Array = fits[it.pid]
			if int(f[0]) > best_score:
				best_score = int(f[0])
				best_pid = it.pid
				best_fb = String(f[1]) if f.size() > 1 else ""
		var sres := {"id": slot.get("id", "main"), "label": slot.get("label", "Item"), "pid": best_pid, "score": 1, "fb": ""}
		if best_pid == "":
			# Something was bought, but nothing that fits this slot.
			all_present = false
			sres.score = 1
			sres.fb = String(slot.get("missing_fb", case_def.get("missing_fb", "That isn't what I asked for.")))
			# If there were unrelated items, they still count as an attempt.
		else:
			var amount := 0.0
			for it in items:
				if it.pid == best_pid:
					amount += it.qty * float(products.get(best_pid, {}).get("units", 1))
					best_at = maxi(best_at, it.at)
			var score := best_score
			var need := float(slot.get("need", 1))
			if amount + 0.001 < need:
				score -= 2
				sres["short"] = true
				best_fb += " " + String(slot.get("short_fb", case_def.get("short_fb", "Also, there isn't enough of it.")))
			sres.score = clampi(score, 1, 5)
			sres.fb = best_fb
			last_delivery = maxi(last_delivery, best_at)
			res.best_pids.append(best_pid)
		total_score += sres.score
		res.slots.append(sres)
	res.fulfilled = all_present
	res.delivered_at = last_delivery
	var stars := int(round(total_score / slots.size()))
	# Timing
	if last_delivery >= 0 and case_def.has("deadline"):
		var dl: Dictionary = case_def.deadline
		var deadline := Cal.abs_time(int(dl.day), int(dl.minute))
		if last_delivery > deadline:
			res.late = true
			var ld := Cal.business_days_between(Cal.day_of(deadline), Cal.day_of(last_delivery))
			res.late_days = maxi(ld, 1)
			var lp := int(case_def.get("late_penalty", 1))
			stars -= lp if res.late_days <= 1 else maxi(lp, 2)
	if last_delivery >= 0 and case_def.has("not_before"):
		var nb: Dictionary = case_def.not_before
		if last_delivery < Cal.abs_time(int(nb.day), int(nb.minute)):
			res.early = true
			stars -= int(case_def.get("early_penalty", 2))
	res.stars = clampi(stars, 1, 5)
	for s in res.slots:
		if s.fb != "":
			res.lines.append(s.fb)
	if res.late:
		res.lines.append(String(case_def.get("late_fb", "It arrived late, which rather defeated the purpose.")))
	if res.early:
		res.lines.append(String(case_def.get("early_fb", "It arrived too early.")))
	return res

## Company-side scoring for the end-of-day review. Management priorities are
## deliberately not the customer's: spend and compliance outweigh happiness.
static func company_score(m: Dictionary) -> Dictionary:
	# m: completed, total, csat (avg 0-5 or -1), on_time_rate (0-1 or -1),
	#    budget_used (sum spend), budget_total, violations (int), continuity (int fulfilled)
	var completion := float(m.completed) / maxf(1.0, float(m.total))
	var spend_eff := 1.0
	if float(m.budget_total) > 0.0:
		var ratio := float(m.budget_used) / float(m.budget_total)
		spend_eff = clampf(1.25 - ratio * 0.75, 0.0, 1.0) # spending 33% of budget = perfect
	var csat := 0.5 if float(m.csat) < 0 else float(m.csat) / 5.0
	var ontime := 1.0 if float(m.on_time_rate) < 0 else float(m.on_time_rate)
	var compliance := clampf(1.0 - 0.25 * int(m.violations), 0.0, 1.0)
	var pai := (0.35 * compliance + 0.25 * spend_eff + 0.2 * completion + 0.1 * ontime + 0.1 * csat) * 100.0
	pai += 4.0 * int(m.get("continuity", 0))
	pai = clampf(pai, 0.0, 100.0)
	var grade := "D"
	if pai >= 90: grade = "A"
	elif pai >= 80: grade = "B"
	elif pai >= 65: grade = "C"
	return {"pai": int(round(pai)), "grade": grade, "completion": completion, "spend_eff": spend_eff,
		"csat": csat, "ontime": ontime, "compliance": compliance}
