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
- `tests/screens.gd`: 30 screenshots of every screen, reviewed by eye.
- Web build driven in headless Chromium with Playwright at 390×844: new game, intro, cases, shop, search, results, save persisted across reload, Continue resumes. No console errors.
- Linux build launched under xvfb without errors. Windows build exported but **not run** (no Windows/Wine here).

## Known issues / not done

- No iOS export.
- Windows executable is untested.
- Audio was never heard: the container has no sound device. Files were checked for length and level only.
- Music loops are ~23 s and repeat noticeably.
- Gameplay balance has been tuned against a bot, not people. A slow first-time reader may run out of day on Wednesday; the day still ends cleanly and unfinished cases carry over or expire.
- Touch input was tested via mouse emulation in Chromium, not on a physical phone.
