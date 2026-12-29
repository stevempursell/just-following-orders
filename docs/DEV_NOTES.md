# Dev notes and decision log

Built autonomously in one overnight session. The brief said not to ask questions, so every call below was made on my own judgment and is recorded here so it can be reversed.

## Scope decisions

- **3-day slice (Mon Dec 7 – Wed Dec 9), not an open-ended week.** Enough to land an opening, an escalating middle, a reveal, a dilemma and an ending, all tested. `balance.json: demo_days` controls the length; the ending screen teases Thursday.
- **Godot 4.5.1 (4.7.2 since the December 2026 upgrade, see the end), GL Compatibility renderer, portrait 720×1280 with `canvas_items` stretch, `expand` aspect.** Compatibility gives the widest support (web, older phones, iOS).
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

## 0.1.10: a full workweek and the self-spending loop
Steve: three days was too crowded ("so many orders to track by day 2"), spread it over Mon–Fri; the game doesn't need an ending; and the core loop should be shopping for stuff you don't need, with nothing shown outside the office walls.

**Five days.** `demo_days` 5. 21 cases per run (22 written), 4/5/4/4/4 a day.
- Moved: c003 The Smell Mon→Tue (due Thu), c006 The Basement Tue→Wed (due Thu), c004 The Manager Tue→Wed (due Fri), c009 Gerald and c010 CC-2304 Wed→Thu (coach Thu 9:40 PM; sheeting due Fri 10 AM), c011 Morale Wed→Fri (due next Wed, since the puppy visit takes 3 business days). c001 stays Monday; c004 is still before c011.
- New: c017 Agnes "The Stall, the Clipboard" (Thu; a clipboard man counts who lives there; "same as before, but the other way round" → life-size cardboard man in the window), c018 Harold Bean "The Speech" (Thu; he can throw his voice → ventriloquist dummy), c020 Gary "The Neighbor Returns" (Fri; Dale is home, cold, won't look → Gary gets in a paddling pool in Margaret's hat), c021 Folake Adebayo "The Ceiling" (Fri; Flat 3 marches from 4 AM → slippers for him), and Continuity's Friday freezer: c019 CC-2311 for Desk 4, subject Associate 0417 (if you got Gerald out) or c022 CC-2312 for Desk 5, "0416 returning" (otherwise).
- Deals: Wed daily dummy → c018, Wed lightning cardboard man → c017, Thu daily monster slippers → c021, Thu lightning paddling pool → c020. Box of Regret and the scissors move to Friday as the decoys. For c015–c018, c020 and c021 the deal is the only on-time, on-budget 5★ (test-enforced); each has a 4★ same-day retail answer.
- Locker 4: a second Facilities sweep Fri 2 PM (announced Thu 9:05). `locker.sweeps` replaces `locker.sweep`.
- Story: Thursday gets Delia's "Big day", the coach news and Gary's note about a freezer going into number 22 (only if CC-2291 was delivered). Friday: Dale back in the Ledger, Gerald's news differs by what you did, Halvorsen's "Wednesday specimen" email, Agnes's "Nothing this week" (if c017 rated 4★+) or the unattended-stall story. Team photo (Thu) and all-hands in Annex B (Fri) interrupts.
- **No ending.** After Friday's review the old ending cards and epilogue are gone; the screen is a week-one recap ("Week two isn't written yet") and the outcome id is still recorded for tests. Mysteries stay open.

**Self-spending loop.**
- Wallet split: earnings land in **PAY**; the **balance** (OWED) gets the desk fee, WHAAT? purchases, interest and late fees. Nothing pays the balance automatically: Office → Pay $50 / $150 / all (2 min).
- **Interest** 1% per night on the balance, weekends counted (`pay.interest_nightly`).
- **Minimum payment** $150 by Friday 12:00 PM each week (`pay.min_payment`, `pay.min_due`). Statement Mon 9:05, reminder Thu 10:00 if unpaid. Missing it: $50 late fee, 50% of later earnings garnished to the balance, Associate Credit RESTRICTED (card declined for lightning deals and collector drops), and Facilities takes the priciest décor or collectible off the desk.
- **Provision Associate Store** (browser, `products_perks.json`, retailer `perks`): paid from PAY first, the rest goes on the balance; delivered to Desk 4 at 9 AM next business day (the speed-reading course is instant). Gear changes action costs via `G.action_cost()`: chair, second monitor (obsolete Thu when ProvisionOS 4.2 ships the UltraWide), Turbo 5G (Wed: "optimized", +2 min a search once 6G launches), headset (half-length interruptions), label maker, speed reading. Décor does nothing.
- **Desk Buddies** collectibles: 5 figures, one per 30-minute WHAAT? collector drop (Mon–Thu; the chase cat is Thu 3:40 PM). They land in Locker 4 (taking a slot, at risk from the sweeps) until you put them on the desk from the Office.
- **Desk 4** in the Office: a drawn cubicle with everything you own on it, plus gear status. Reactions by mail: Associate 0412 (Desk 3) on the monitor, the keyboard and obsolescence; Facilities about the old chair; Delia about the nameplate and Desk of the Week; People & Culture after 3+ décor items.
- Tests: 1,158 checks. Playthroughs (5 days): escape (all locker answers 5★, collects the sloth, buys a label maker, pays the minimum), report, bystander, sloppy (buys a keyboard and monitor on Monday, never pays: restricted, keyboard confiscated). `scroll_test` has 2 failures that also fail on main in this container (wheel step, fling), so they predate this change.

## 0.1.11: dark mode, Tacky, and one explanation per mechanic
Steve: needs a dark mode; too much repetition (Locker 4's rules were in about three places, verbose each time); teach mechanics with company emails or "a crappy version of Clippy", then: "An animated thumbtack Tacky".

**Dark mode.** Office → Settings and the title Settings: Display Light / Dark / Auto (default Auto). Auto reads `prefers-color-scheme` through JavaScriptBridge on web (Godot 4.5's web DisplayServer has no dark-mode query) and `DisplayServer.is_dark_mode()` elsewhere.
- `UI` palette colors are now static vars swapped by `UI.apply_palette()`; screens rebuild on change. New roles: `CARD` (white cards and inputs), `SLAB` (dark panels with white text, which used to be `INK` and broke once INK went light).
- `UI.tint()` maps pale surfaces (note paper, info boxes, delivered cards) to a dark surface of the same hue; `UI.tone()` maps dark text on them to a light one.
- Vendor sites keep their brand headers; page, cards, text and prices go dark (`_themes()` in app_browser.gd). properly. gets a dark header. Product art stays on white.
- `test_palettes_readable` checks WCAG contrast for both palettes, the tints and every vendor's card text and prices.

**Teach once.** Each rule now has one home:
- Workflow and time costs: PAL's "Getting started" email. Rules and pay: the Policy Handbook. Balance, interest, Friday minimum: Payroll's statement. WHAAT? and the locker address: WHAAT?'s email. Sweeps: Facilities' emails.
- **Tacky** (`scripts/ui/tacky.gd`, `data/tacky.json`): an animated red pushpin with googly eyes (drops in, bobs, blinks, talks with a typewriter bubble, frowns when unpinned). One tip per mechanic, once, the moment you meet it: first case list, first order awaiting delivery, first WHAAT? visit, first time Locker 4 stock shows in a case file, first Associate Store visit, and Thursday/Friday in the Office if the minimum isn't paid. Non-blocking; "Got it" or switching apps after 3 s dismisses; "Unpin Tacky" or the Office toggle turns it off. Seen tips are save flags (`tacky.<id>`). PAL's welcome email now mentions Tacky ("I did not request Tacky").
- Cut from the UI: the Cases "How this works" box, the WHAAT? warning paragraph, the case-file locker paragraph, the Associate Store info box, the Office pay-rules paragraph, the review's pay and interest lines, the long lightning/collector blurbs. Confirm dialogs are now one line plus minutes. Delia's welcome no longer restates time, budget and pay rules (and no longer claims the balance pays itself down, which was wrong since 0.1.10).
- Tests: 1,222 checks (palette contrast, tip data, Tacky shows each tip once and stays quiet when unpinned). `screens.tscn -- dark` writes dark screenshots to /tmp/shots_dark.

## 0.2.0: PAL Messenger, the new UI
Steve reviewed six alternate-UI prototypes (2026-12-17) and picked concept 2, PAL Messenger: "Option 2 should be the new UI design." He wanted vendor sites to open in a Safari-like window instead of an inline vendor strip. Game rules and content are unchanged; this is a UI rebuild.

- **Shell** (`desk.gd`): PAL-green status bar (day, owed, pay, clock, shift bar) and five tabs: Chats, Browser, Cart, Orders, Me. Banners drop in from the top (2 at most). Company events ring as a full-screen incoming call.
- **Chats** (`app_chats.gd`, replaces Inbox and Cases): one chat per case, grouped Needs you / Waiting on delivery / Done, then Provision senders (Delia, PAL, Payroll, Facilities, WHAAT?, notes from 0412). A case chat has a pinned card (budget left, due, notes, Locker 4 arrivals), the request as the client's first bubble, your orders as green bubbles (tap to track), delivery notices, and the client's replies and rating. Quick-reply chips: Shop for this case, Send from Locker 4 (a picker when there are several), Forward to Delia, Decline; Track order / Buy something else once ordered. The ⓘ button opens the full case file. Chats open at the latest message.
- **Mail routing**: ratings (`fb_`/`exp_` ids) go to their case; other client mail (kind `customer`) goes to that client's latest case that had arrived; everything else is grouped by sender. Every mail is in exactly one chat (tested).
- **Browser** (`app_browser.gd`): a Safari-style sheet. Top: Done (back to the chat you came from), page title, host. Bottom: address pill (lock + host, tap for Favorites), back, forward, cart (badge), favorites, chats. Tabs hide while it's open. Each site keeps its brand banner; hosts: everythingnow.com, properly.co, bargainbasement.biz, isd-supply.com, whaat.biz, intranet.provision.co, oakhavenledger.com, compare.provision.co. Start page is "Favorites".
- **Me**: the old Office, renamed. PAL's welcome email, Payroll's statement and Tacky's tips now say Chats / Shop / Me.
- Not changed: title, day card, evaluation and week recap screens; Tacky; cart, checkout and orders layouts (colors only).
- Tests: 1,241 checks (new: chat threads, browser sheet). Playthroughs pass on all four routes. `scroll_test` still has the same 2 pre-existing failures.

## 0.3.0: four weeks and 500 more products
Steve: "3 more weeks of in game missions", then "like 500 more items and make them seem as diverse as real e-commerce sites".

- **Catalog**: 500 new retail products in `data/products_<vendor>_more.json` (EverythingNow 280, Bargain Basement 83, properly. 72, Industrial Solutions 65), 620 in total, plus 10 Associate Store items and the WHAAT? stock for the new deals. Store pages list 12 at a time with "Show more", and long department lists collapse behind "All departments". Search caches results, weights partial matches lower and shows at most 3 sponsored hits. `ArtShapes` (`scripts/ui/art_shapes.gd`) adds the new drawing kinds as short shape strings; `tests/art_sheet.tscn` draws them all.
- **Weeks two to four** (Dec 14 to Jan 1): 61 cases (c101-c121, c201-c220, c301-c320), 12 new clients, two more Desk Buddies sets, five more locker sweeps, mail, news and calls. Weekly recap on Monday morning. There is still no ending: `demo_days` is 26 and Friday, Jan 1 shows the last recap. A save that finished week one carries on into week two.
- **Credit**: one on-time Friday payment lifts a restriction (the late fee stays). Clocking out before noon on Friday no longer dodges the payment.
- **Week-one cases** also score the sensible new products, so they don't get a flat 1 star.
- **c316 is tight on purpose but not a trap**: it arrives at 12:45 with two parts. EverythingNow's same-day cutoff is 2 PM and Industrial's will-call is 4 PM, so buy the warm thing first. The playthrough bot, which browses a little, misses the vest's cutoff when it buys the handle first.
- **Content rules enforced by tests**: every case has an on-time, on-budget answer found on the first page of a search (`tests/week_plan.gd` holds one worked answer per case); useful WHAAT? deals answer a later case; requests don't name the deal that solves them.
- **Tests**: see the PR for counts. The playthrough covers all 20 workdays on the four routes. `tests/shop_shots.tscn` screenshots the stores in week three. Balance is tuned against a bot, not a person.

## Godot 4.7.2 upgrade (from 4.5.1)
Done ahead of the mobile builds: Google Play requires target API 36, which 4.7 uses by default (4.5 uses 35), and the TestFlight workflow shared with Square One runs 4.7.2. No gameplay change; the version stays 0.3.0.
- **Antialiased lines are thinner in 4.7.** The engine now narrows them to make up for their soft edge, which thinned every icon and some product art. `UI.aa_width()` undoes it; use it for any antialiased `draw_line`/`draw_arc`/`draw_polyline`.
- **Paragraph gaps are a few pixels taller.** 4.7 applies line spacing after a hard line break too, where 4.5 skipped it. Long chat bubbles are slightly taller and more even. Left as is.

## Phone presets, Android Back, demo wording
- **ID**: `com.stevepursell.justfollowingorders` on both stores, following Square One's pattern (Steve's call). It can't change after the first store upload.
- **iPhone only for now** (`targeted_device_family=0`). The layout hasn't been checked on an iPad. iPad support can be added in a later version, but Apple doesn't let you take it away.
- **iOS team ID is blank on purpose**; the build fills it in, and Godot refuses to export without one. Keystores and passwords stay out too.
- **Android** builds an AAB for API 36, ARM only (32 and 64-bit). The adaptive icon is the studio mark shrunk to fit a round mask.
- **Back** (`quit_on_go_back` is off): `handle_back()` in `desk.gd` and `title.gd`. A layer that Back may close registers itself with `UI.on_back(layer, callback)`; one that doesn't (company calls, tonight's review, day cards, the Monday recap) ignores Back. New dialogs built with `_modal()` get it for free. Otherwise Back pops the page, then goes to Chats, then saves and goes to the title, then quits.
- **Wording**: no "demo" or "vertical slice" in player-facing text, because Apple rejects demos. `demo_days` in `balance.json` is only an internal name.

## 0.3.1: TestFlight workflow
Same game as `main` after the Godot upgrade and phone presets; the new number tells it apart from the 0.3.0 on itch, which is Godot 4.5.1. `.github/workflows/testflight.yml` is Square One's working Release Workflow with changes for a public repo: the export job runs repo code but gets no secrets (it exports with a placeholder team ID), the upload job gets the secrets but runs no repo code, and actions are pinned to commits. `docs/RELEASES.md` is the build log the workflow checks.

## Tabs stay up in the browser
Steve: "the bottom drawer of icons should stay even when in browser, and a second row above it should be the browser controls. I know that's not iOS but it's more user friendly." This replaces 0.2.0's rule that the tabs hide.
- The five tabs always show. The browser's controls are one row on top of them: back, forward, address (tap for Favorites), favorites. The old toolbar's cart and chat buttons are gone because Cart and Chats are tabs.
- Switching tabs keeps the open site. Tapping Browser while in it goes to Favorites, like the other tabs. Done still returns to the tab you came from.
- Tacky stands above the controls row in the browser.

## Fake ads and perks
From the plan doc "JFO ads and rewarded perks plan". Every advertiser is invented, nothing contacts a network, and no advert affects a rating. Copy, prices and timing live in `data/ads.json`.

- **`Ads` autoload** (`scripts/autoload/ads.gd`): `watch(placement, brand, on_done, mode)` plays a video through a provider. `on_done` runs only if it played to the end. `FakeAds` shows an `AdPlayer` card; a real network would be another provider with the same two methods. Offers, perks and hints save in `state.ads`, which is created on demand, so older saves load.
- **Schedule**: `Ads.daytime()` is false when ads must stay out of the working day. Then only the evening review has an advert and an offer. That is the rule on web (`schedule.after_hours_on`; Steve, 2026-12-21: the web build shows ads only after hours), and it's what the paid iPhone unlock will switch on. To test either one on any build, turn on the frame-rate readout (tap the conveyor art on the title screen five times), then use Me > Settings > Ads (test).
- **Browser**: two sponsored tiles on the start page, a sponsored row above EverythingNow results (it quotes the search), Bargain Basement banners and a prize box, print ads at Industrial Solutions, a skippable properly. campaign on the first visit each day, and an unskippable compliance video in the Associate Store. Taps lead to a landing page that Provision IT blocks. None of it costs time.
- **Offers**: a chat with Watch ad / Pay / No thanks. At most three a day with the evening one included, an hour apart, never the same one twice running, and only mid-morning after a delivery, at lunch, on Friday morning when the minimum is short, or on the review. An unanswered offer blocks the next one and ends with the day.
- **Perks**: overtime (+15 min, `G.day_end()`), one night without interest, +$15 on the next 4★ case, a fourth locker slot until Friday, a missed collector drop back for the day, 10% off one Bargain Basement or WHAAT? order, $30 toward Friday's minimum. The last two kinds can't be bought.
- **Ask Tacky**: names the department and vendor of the best answer you can still afford, never the product. One free a day, a second for a video. Hidden when Tacky is unpinned.
- **WHAAT? Sponsored Edition**: four new Desk Buddies, one a week. A video shows each one early; at 3 PM it opens to everyone.
- **Changed from the plan**: Desk Buddies drops aren't random, so "reroll" became the missed-drop offer. The commission bump went from $5 to $15, because its buy-out price was higher than the bonus. The print ads carry no clues.
- **Tests**: `tests/ad_shots.tscn` screenshots everything (add `-- dark`). The playthrough bot ignores offers and Sponsored Edition figures.

## Permanent employee IDs
Steve: "make it so every player has a unique employee ID and it's always theirs."
- **Format**: `0417-XXXXXX` (`scripts/core/employee_id.gd`). 0417 stays the associate number everyone is called by, because 0416 before you and 0418 after you carry the story. The six random characters (28^6, about 482 million) are the player's own; Steve wanted it short. No server checks them: the chance of any clash is about 0.1% among 1,000 players and 10% among 10,000.
- **Storage**: made once on first launch, in `user://employee_id.txt`, outside the save, so a new game doesn't touch it. Every save carries a spare copy, used only when that file is missing or damaged. Never write to `G.employee_id` or delete that file.
- **Shown** on the offer letter, Continuity's first email, Me and performance reviews. Use `{employee_id}` in mail and case text.
- **Not covered**: deleting the app, clearing browser data, or a second device. Those need Keychain/iCloud on iOS, or accounts.

## Fix: wheel and trackpad scrolling snapped back to the top
Steve: "when I scroll down, it instantly returns back to the top." When the wheel animation finished, `DragScroll` left `_animating` on, so the next frame ran the fling physics from a stale position: 0, or wherever the last drag ended. It had been there since 0.1.4, on every list, but only with a wheel or trackpad; touch and drag were fine. `scroll_test` missed it by checking after a fixed number of frames, so it now waits on the clock. That also cleared its long-standing failures.
