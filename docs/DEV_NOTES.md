# Dev notes and decision log

Built autonomously in one overnight session. The brief said not to ask questions, so every call below was made on my own judgment and is recorded here so it can be reversed.

## Scope decisions

- **3-day slice (Mon Dec 7 – Wed Dec 9), not an open-ended week.** Enough to land an opening, an escalating middle, a reveal, a dilemma and an ending, all tested. `balance.json: demo_days` controls the length; the ending screen teases Thursday.
- **Godot 4.5.1, GL Compatibility renderer, portrait 720×1280 with `canvas_items` stretch, `expand` aspect.** Compatibility gives the widest support (web, older phones, iOS).
- **All UI built in code** (`scripts/ui/ui.gd` factory, StyleBoxFlat theme) rather than .tscn scenes. Faster to iterate headless, easier to theme per retailer, and text size can be rebuilt live (S/M/L/XL in Settings).
- **All content is JSON** in `data/`, so writers can add cases, products and mail without touching code. Story conditions use a small condition language (`scripts/core/cond.gd`) over flags the game sets automatically (`c009.state`, `c006.pids`, `c002.stars`, etc.).
- **Art and audio are procedural.** The Higgsfield account had 0 credits, so product images are drawn by `ProductArt` (~30 object kinds over per-retailer backdrops), and all 14 SFX and 4 music loops are synthesized by `tools/make_audio.py`. Fonts are open-licensed (Inter, DM Serif Display, IBM Plex Mono, Archivo Black, Bowlby One SC, Special Elite).
- **Builds:** Web (single-threaded, so it runs on any static host), Windows and Linux presets. iOS not attempted: there is no macOS/Xcode/signing in this environment.

## Systems

- **Time.** Absolute minutes since Monday 00:00. Workday 9:00–17:00. Costs (minutes): read case 5, search 12, browse category 10, inspect listing 5, reviews 7, compare 8, checkout 8, decline 3, forward 4, read news 3. Repeating something already done is free, so re-checking costs nothing but discovering does. Interrupts (wellness moment, fire drill, survey) cost time too.
- **Shipping** (`scripts/core/shipping.gd`): business-day with cutoff, same-day with cutoff, Tue/Fri dispatch with transit range, courier windows, instant digital. Each order picks a deterministic delivery inside its window from a hash of the order id, so "2–5 days" really can be 5. Digital items in a mixed cart are split into their own instant order automatically.
- **Retailers.** EverythingNow (huge catalogue, sponsored results first, same-day NOW), Properly (curated, few results, expensive white-glove), Bargain Basement (fuzzy search, cheap, slow, sketchy listings), Industrial Solutions Direct (strict SKU search, MOQs, freight). 88 products total.
- **Evaluation.** Each case has slots; each product has a fit score and feedback per slot. Stars = slot scores minus penalties for short quantity, late delivery, or arriving too early when a case says so. Company score (Provision Alignment Index): compliance 35%, spend efficiency 25%, completion 20%, on-time 10%, CSAT 10%. Grades A ≥ 90, B ≥ 80, C ≥ 65, else D. Note that the company score never asks what the purchase was for.
- **Saves.** `user://save.json`, written atomically after every action, on window close and on app pause. Settings in `user://settings.json`.

## Narrative design

- Provision Services: cheerful remote procurement. Manager Delia Marsh, the PAL assistant bot, People & Culture, the Oakhaven Ledger (local news), and the Office of Client Continuity, which signs "— C." and is never explained.
- Policy: any case rated below 4 stars is "referred to Client Continuity". Referrals are emailed the next morning. Good work and the disturbing work use the same mechanics.
- Your predecessor, Associate 0416, left typewritten notes.
- Day 1 is comedy (a roaring dinosaur that only roars "a little", a neighbor feud, a smell). Day 2 introduces Continuity requisitions (a lockable chest freezer for a resident who "will not be home") and a wife who wants a basement door that locks from outside because her husband "wanders". Day 3 adds a plastic-sheeting-and-mattress-bag requisition and, at 12:15, an unverified email from Gerald Voss, the "wandering" husband, asking for a prepaid phone and a bus ticket before 9:30 PM, from someone who is not a client, on company money.
- **Dilemma and endings:** help Gerald on time (escape), forward him to Delia (reported), or do neither (bystander). The recap lists what you did on the key cases.

## Testing done

- `tests/test_runner.gd`: 557 checks covering calendar math, every shipping type, data integrity, every case solvable on time from at least one vendor, search finding the answers, time costs, scoring, checkout rules (MOQ, cutoffs, out-of-time), day flow, expiry, endings, save/load.
- `tests/playthrough.gd`: drives the real UI for 3 days on four routes. Results at last run: escape → escape ending, report → reported, bystander → bystander, sloppy (wrong items, ignored advice) → escape with referrals. Days end 1:11 PM / 2:24 PM / ~2:30 PM on the efficient route.
- `tests/scroll_test.gd`: 14 checks of list scrolling with synthetic mouse input (wheel step, drag from a button doesn't click it, fling, tap still clicks, position kept across rebuilds and Back).
- `tests/screens.gd`: 30 screenshots of every screen, reviewed by eye.
- Web build driven in headless Chromium with Playwright at 390×844: new game, intro, cases, shop, search, results, save persisted across reload, Continue resumes. No console errors.
- Linux build launched under xvfb without errors. Windows build exported but **not run** (no Windows/Wine here).

## 0.1.1: scrolling

Reported: scrolling felt weird. Causes found:
- Any action that costs time or changes the cart rebuilds the open page. Store, product and compare pages keep their scroller under the case strip, so AppView didn't find it and the list jumped to the top after every tap.
- Godot's wheel step is 1/8 page per unit of wheel factor, and the web build reports a browser wheel notch as factor ~3, so one notch moved ~40% of the screen.
- Godot only drag-scrolls when a touchscreen exists, so on desktop the lists could not be dragged, and a press that lands on a button never reaches the ScrollContainer.

Fix: `DragScroll` (scripts/ui/drag_scroll.gd), used by `UI.scroll`. It listens on its descendants' gui_input, drags with mouse or touch past a 10 px deadzone, cancels the button press via NOTIFICATION_SCROLL_BEGIN, flings, uses a fixed smoothed 120 px wheel step, and `restore()` re-applies a saved position after layout so rebuilt pages don't flash at the top. Checked in Chromium (desktop mouse + emulated touch) on the web export.

## 0.1.3: reviews after delivery, pay and debt, lateral answers

From Steve's playtest: reviews came before deliveries, the incentive to save money was missing, and items/reviews were too on-the-nose.

- **Ratings wait for the parcel.** Client feedback, star ratings, referrals and pay all happen when the last order for a case is delivered (`_send_feedback`). The daily Performance Review now scores spend and compliance on what you ordered today, and satisfaction/on-time only on ratings that arrived today. Undelivered cases show "In transit · arrives Fri". With no ratings, satisfaction scores 50% and on-time is assumed. When the demo ends, every parcel already shipped is delivered (epilogue), so the recap shows each case's real rating and the final balance. Expired cases still get referred.
- **Pay and debt** (`balance.json: pay`). You start owing $4,800 (onboarding $1,950 + the balance "transferred from Desk 4", i.e. 0416's). Each rated case pays $10 commission plus all unspent budget if rated 4★+. Under 4★ the savings are retained and a $20 referral fee is charged; going over budget deducts the overage; purchases for Gerald are recovered from wages. Desk 4 costs $40 a day. Shown in the top bar (OWED), case file, checkout ("Your pay if rated 4★+"), Office, the review's pay statement, and the end recap. A good 3-day run pays down roughly $700. Old saves get a wallet on load.
- **Lateral answers.** The cheapest 5★ answer is now the sideways one, and the obvious item is worse or pricier: Gary gets the 7 ft GIGADUCK pool float (stares Dale down; the privacy screens fail because Dale buys a stepladder), Adaeze gets an adult T-Rex costume so she does the roaring, Mrs. Voss gets swimmer's nose clips for Gerald, Bram gets motion-sensing desk lamps (the "Workplace Utilization Sensor" is labeled as such), the morale gift is a puppy visit. New case c012 "The Snooze" (Tue 10:45): Desmond sleeps through alarms; the answer is a fitness band whose coach wakes him at 4 AM. Requests and notes now describe the problem with a hint, not the product. Reviews that named the use case were rewritten; some now carry the clue that the obvious item fails (the stepladder review).
- Story text that assumed a delivery before it could happen was fixed (Okafor's clipboard email, Bram's context lines).

## 0.1.4: iOS scroll feel

Steve, on iPhone Safari via itch: scrolling still didn't feel native. Changes:
- DragScroll physics matched to UIScrollView: 1:1 tracking, deceleration 0.998/ms, flick speed from the last 100 ms of motion (the old 80 ms cut-off dropped flicks when frames ran slow), rubber-band overscroll (iOS formula, 0.55) and a critically damped spring back, a touch on a moving list catches it without tapping.
- Web: devicePixelRatio capped at 2 in the HTML head. A 3x iPhone was rendering 1350x2640 every frame; now 900x1760.
- Hidden FPS readout: tap the title-screen version 5 times.
- Not tested on a real iPhone (no device here); Chromium mobile emulation only. A "!is_inside_tree()" engine error during intro navigation in the web build predates this change (seen on 0.1.3 too).

## 0.1.7: case catalog fixes

From a player-side review of every case (solvability, discoverability, difficulty curve). Steve approved all eight fixes.
- **Curve.** c012 The Snooze moves to Mon 11:00 and c004 The Manager to Tue 11:00, so Monday is hinted laterals and Tuesday gets the harder one. c001 stays Monday (Gary's Tuesday email and the Dale headline depend on it).
- **c001.** Notes now mention Margaret's paddling pool by the fence (the key clue). Yellow screen is 4★ so case #1 has a non-referral literal answer. The GO AWAY gnome is scored (2★). All feedback is rewritten for Dale being missing since Monday evening; earlier text had him still looking over the fence days after he vanished.
- **Notes carry the key clue.** c004 adds "Doug also wants the electric bill down"; c012 adds "Doctor says he needs to walk more".
- **Scoring.** RoarMax 4→3★, ozone 5→4★ (the lateral nose clip is now the only 5★), plug-in air freshener 2★, door wedge 1★ with its own line. Cases can set `late_penalty` (like `early_penalty`); c007 uses 2, so missing the dry-ice window by hours is 3★.
- **Reviews.** Costume, desk lamps, nose clip and hasp reviews no longer name the use case.
- **c012.** The fitness band's name and keywords no longer say "alarm", so it isn't the top hit for "alarm clock"; it surfaces for fitness/step/walk/sleep.
- **c008.** New 5★ answer: VILLAINE reading monocle +2.00 (en_monocle, new `monocle` art). Adaeze now wants Comfort "a little afraid of her"; cat-eye readers drop to 4★.
- **Gerald's email.** `{gerald_found}` lines check `cN.got` (set when an order is delivered) instead of `cN.pids` (ordered), and a case's request text is frozen when it arrives. Previously Gerald described nose clips that land at 8 PM in his 12:15 PM email.

## Known issues / not done

- No iOS export.
- Windows executable is untested.
- Audio was never heard: the container has no sound device. Files were checked for length and level only.
- Music loops are ~23 s and repeat noticeably.
- Gameplay balance has been tuned against a bot, not people. A slow first-time reader may run out of day on Wednesday; the day still ends cleanly and unfinished cases carry over or expire.
- Touch input was tested via mouse emulation in Chromium, not on a physical phone.

## 0.1.8: pending vs delivered clarity
Steve (playtest of 0.1.7) liked the difficulty but couldn't tell which orders were still pending and which were done. Clarity fix only; no new information is revealed.
- Cases list groups: Needs action / Awaiting delivery / Delivered / Closed. An ordered case shows AWAITING DELIVERY (with "n/m IN" when it has several orders) until every order lands, then DELIVERED with the client's rating (the same rating that just arrived by mail).
- Awaiting cards show the next promised arrival (fixed time or window); never the hidden actual delivery time inside a window.
- Case file: order rows carry their own status chip; section header says how many are still awaiting; a line notes rating and pay land once every order is delivered.
- Orders app: "Pending delivery" (soonest promised arrival first) and "Delivered" (newest first, muted card) sections; status chip on the order detail page.
- A "Delivered: <case>" toast fires when an order lands during the shift.
- Helpers in game.gd: case_phase(), case_delivery(), pending_orders(). Tests: test_case_phase_tracks_delivery.

## 0.1.9: WHAAT? deals, Locker 4 and a standing order
Steve asked for a more fun loop: a daily-deal site (named WHAAT?), lightning sales, limited storage (unsanctioned is fine), and recurring clients. Multi-day open orders were skipped.

- **WHAAT?** (browser, under the approved vendors, marked NOT APPROVED). One daily deal and one 45-minute lightning deal per day (`data/deals.json`, stock in `products_whaat.json`, never shown in vendor search). First visit each day costs 3 min, buying costs 2 min. Purchases go on your own card: the price is added to what you owe. Everything ships overnight to Locker 4, 9:00 AM next business day. A toast announces each lightning deal; the item stays hidden ("???") until it starts.
- **Locker 4** (label still says 0416). 3 slots; an item takes a slot from purchase until it's sent or cleared. From any open case file, "Send to <client>" ships a locker item by Provision van in about 2 hours (6 min to pack). The order costs the case $0, so at 4★+ you keep the whole budget. Shown on the WHAAT? page, the case file and the Office.
- **Risk.** Facilities emails Tue 9:05 that Locker 4 is cleared Wed 2:00 PM; anything delivered before Wednesday is disposed of then (no refund). Wednesday deliveries survive.
- **Deals are future answers.** Mon daily: 50 lb googly eyes ($14) → 5★ for Agnes's goat on Wed (needs 2,000 eyes; retail can't get enough there in time and on budget). Mon lightning: glow-in-the-dark googly eyes ($3) → 5★ for Agnes after dark on Tue. Tue daily: 10 mattress bags ($6) → the bag slot on Continuity CC-2304. Tue lightning: fog machine ($11) → 5★ for The Viewing on Wed (retail fog machine can't arrive by 7 PM). Wednesday's two deals (Box of Regret, left-handed scissors) arrive Thursday: decoys.
- **Standing order: Agnes Thrupp** (kind `standing`, STANDING ORDER chip). Honesty-box egg stall; one case a day that escalates: c013 The Stall (Mon, eggs vanish only when nobody's watching → googly eyes), c014 After Dark (Tue, "same as before, but for the night-time" → glow eyes; floodlight is the 4★ literal), c015 the Goat (Wed, "same as before, but for the goat now": Gertrude stares customers away → cover the goat in eyes; fly mask is the 4★ literal). Each request stands on its own, so none assumes an earlier delivery.
- **c016 The Viewing** (Corinne Ashby, Wed 9:15, due 7 PM, $90): a face-shaped ceiling stain; listing says "atmospheric" → fog. 4★ literal: stain-block primer by ISD will-call. Tue 11:00 Ledger story hints at it.
- Tests: deal → locker → case flow and pay, locker capacity, sweep, deals-as-future-answers, vendor search excludes WHAAT?, locker save roundtrip. The escape playthrough buys four deals and sends four locker items (all 5★). test_reviews_wait_for_delivery now sums only c002's ledger lines (c016 expiring at 7 PM Wednesday added a referral fee to the debt delta).
