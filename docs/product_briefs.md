# Product catalog brief (for content authors)

Game: "Just Following Orders" — dark-comedy purchasing-agent sim. Player is a purchasing
associate at the mysterious "Provision Services", buying things for customers on fictional
online retailers. Read `data/cases.json` (customer requests + which product ids fit them and how
the customer reacts) and `data/retailers.json` (shipping option ids) before writing.

The shopping is an investigative puzzle: the right answer must be discoverable by reading
titles, specs, descriptions and reviews. Traps must be detectable (a spec line, a review), never
arbitrary. Keep the humor dry and specific; no "lol random". Each retailer has a voice:

- **EverythingNow** (ids `en_*`): giant marketplace. Third-party sellers with silly brand names
  (ALL-CAPS gibberish brands like "VORTEKKA", "HOMWISE"), keyword-stuffed titles, SPONSORED
  listings, reviews that are sometimes incentivized ("I received this product free in exchange
  for my honest review"). Shipping ids: `en_std`, `en_exp`, `en_now` (same-day, only if listed),
  `en_digital` (only for digital vouchers).
- **Properly** (ids `pr_*`): premium, lowercase-calm, pretentious copy ("an heirloom for the
  intentional household"), very high prices, few but well-written reviews. Shipping:
  `pr_std`, `pr_over`, optionally `pr_white` for furniture/appliances.
- **Bargain Basement** (ids `bb_*`): discount chaos. ALL-CAPS titles with "!!" and "???",
  machine-translated copy, specs that contradict the title, photos "for reference", reviews
  that are either suspicious 5-star spam or furious 1-star truth. Shipping: `bb_slow`, `bb_less`.
- **Industrial Solutions Direct** (ids `isd_*`): dry technical catalog voice. SKU-like model
  numbers, spec tables, MOQ (minimum order quantity), compliance notes, reviews by facilities
  managers. Shipping: `isd_ltl`, `isd_will` (90-minute courier), `isd_spec` (only where listed).

## Product JSON schema

Each output file is a JSON object mapping product id -> product:

```json
"en_screen_yellow": {
  "retailer": "everythingnow",
  "name": "SunScreen 6ft Fence Privacy Screen, Marigold Yellow, 6' x 25' Roll",
  "category": "Garden & Outdoor",
  "price": 32.99,
  "seller": "SUNSCREEN OUTDOOR CO.",
  "rating": 4.4,
  "review_count": 1288,
  "sponsored": false,
  "featured": false,
  "keywords": "privacy screen fence cover windscreen yellow shade mesh neighbor block view",
  "desc": "One or two short paragraphs of listing copy in the retailer's voice.",
  "specs": {"Dimensions": "6 ft x 25 ft", "Color": "Marigold Yellow", "Material": "HDPE mesh, 90% blockage"},
  "ship": ["en_std", "en_exp"],
  "units": 1,
  "moq": 1,
  "stock": 40,
  "art": {"kind": "screen", "color": "#F2C230", "color2": "#8A6D1F", "label": ""},
  "reviews": [
    {"name": "Hank R.", "stars": 5, "title": "Neighbors finally stopped staring", "text": "…", "verified": true}
  ]
}
```

Rules:
- `rating` is the displayed average (it can be inflated vs. the shown reviews — that's a clue).
- 3–5 reviews per product (2–3 for filler). Reviews must carry the clues listed below.
- `units` = amount per item for quantity math (e.g. dry ice 10 lb block = 4.5 kg → `"units": 4.5`).
- `moq` minimum order quantity (Industrial uses it a lot). Omit or 1 for normal items.
- `ship` = list of shipping option ids this product supports (from retailers.json).
- `keywords` should include plausible search terms a player would type (synonyms!). Players will
  search things like "yellow", "privacy", "fence", "dinosaur", "dino", "toy", "odor", "smell",
  "freezer", "lock", "deadbolt", "basement", "dry ice", "glasses", "readers", "phone", "bus",
  "ticket", "plastic sheeting", "poly", "tarp", "mattress bag", "gift", "snacks", "mug",
  "monitor", "sensor", "employee", "occupancy", "camera", "ozone", "deodorizer".
- `art.kind` is one of: box, bottle, jug, screen, duck, dino, plush, freezer, lock, phone, ticket,
  glasses, plant, sensor, camera, candle, sheet, bag, mug, snack, trophy, ice, hourglass,
  trellis, earmuff, device, notebook, tube, crate, generic. `color`/`color2` are hex. `label` is
  ≤6 chars printed on the art (optional).
- Prices are numbers in dollars. Do not include currency symbols.
- Valid strict JSON (no comments, no trailing commas). Use `\n` for paragraph breaks.
- Original content only. No real brands or trademarks.

## Required products (ids are fixed; the cases reference them)

### EverythingNow (`data/products_everythingnow.json`)
| id | what | price | ship | clue to include |
|---|---|---|---|---|
| en_screen_yellow | Fence privacy screen, Marigold Yellow, 6ft x 25ft | 32.99 | std, exp | 90% blockage; review: "more mustard than marigold, still VERY yellow" |
| en_screen_gray | Same screen, Slate Gray, 6ft x 25ft | 27.99 | std, exp | same specs, different color |
| en_duck | Giant inflatable yellow duck, 8 ft, SPONSORED | 39.99 | std, exp | reviews: whole street comes to look at it; "it draws a crowd" |
| en_airdancer | 18 ft yellow air dancer tube man with blower | 89.00 | std, exp | spec "Blower noise: 85 dB"; review about noise complaints |
| en_plush_stego | Plush stegosaurus with roar button, 3-level volume incl. "whisper" | 24.99 | std, exp | ages 2+; review from a parent praising the volume dial |
| en_rex_roarmax | RoarMax walking T-Rex, roars, SPONSORED | 34.99 | std, exp | spec "Sound level: up to 95 dB"; reviews: volume knob does nothing |
| en_dig_kit | Dino excavation dig kit | 19.99 | std, exp | spec "Ages 6+"; review: plaster dust everywhere |
| en_enzyme | Enzyme odor eliminator, 1 gallon | 24.99 | std, exp | "destroys organic odors at the source: pets, food, and more"; reviews from pet owners & one oddly vague one |
| en_charcoal | Bamboo charcoal odor bags, 12 pack | 18.99 | std, exp | slow (2–3 weeks to full effect) |
| en_desksense | Desk occupancy sensors, 6-pack, PIR motion only | 179.00 | std, exp | spec "Camera: None. Microphone: None."; app dashboard |
| en_workleaf | "AI productivity plant" smart planter, SPONSORED | 149.00 | std, exp | spec "Sensors: light, humidity, far-field microphone array (4)"; marketing says "ambient engagement insights" |
| en_jiggler | Undetectable mouse jiggler | 12.99 | std, exp | it makes idle computers look active |
| en_frostking | FrostKing 15 cu ft chest freezer | 449.00 | std, exp | spec "Lock: No"; review "wish it had a lock" |
| en_frostking_pro | FrostKing PRO 15 cu ft chest freezer with keyed lock | 529.00 | std, exp | spec "Lock: Keyed, 2 keys" |
| en_hasp | Heavy-duty padlock hasp + keyed padlock set | 22.99 | std, exp, now | locks from one side only |
| en_wander_alarm | Door chime alarm for caregivers of loved ones with dementia who wander | 29.99 | std, exp, now | gentle chime; caregiver reviews; "safer than locks" |
| en_dryice | Dry ice block 10 lb (4.5 kg) | 24.99 | exp, now (NO std) | `"units": 4.5`; "perishable: ships Express or NOW only"; review: sublimates fast |
| en_readers_cateye | Cat-eye reading glasses +2.00 tortoiseshell | 19.99 | std, exp | spec "Strength: +2.00" |
| en_readers_cateye3 | Same cat-eye frame but +3.00 | 19.99 | std, exp | spec "Strength: +3.00", title says +3.00 |
| en_readers_owl | "Big Round Readers +2.00 — Owl Collection", SPONSORED | 14.99 | std, exp | huge round frames |
| en_flip_phone | Prepaid flip phone, SIM included, no contract | 29.00 | std, exp, now | "works out of the box" |
| en_smartphone | Prepaid basic smartphone, SIM included | 79.00 | std, exp, now | |
| en_bus_saver | Coach e-voucher "Night Saver", departures after 9 PM, any destination (fictional coach line "Greyline") | 34.00 | digital | delivered by email instantly |
| en_bus_anytime | Same coach line "Anytime" e-voucher | 49.00 | digital | |
| en_poly6 | Clear polyethylene sheeting 6 mil, 10 x 25 ft | 34.99 | std, exp, now | spec Thickness 6 mil |
| en_poly2 | Plastic drop cloth 2 mil, 9 x 12 ft | 6.99 | std, exp, now | spec Thickness 2 mil |
| en_mattress_bag | Heavy-duty mattress storage bag, queen, 4 mil, zipper | 19.99 | std, exp, now | |
| en_snack_crate | Office snack crate, 60 pieces | 39.99 | std, exp | |
| en_mugs | "World's Okayest Employee" mugs, 6-pack | 29.99 | std, exp | |

Plus 8–10 **filler** EverythingNow products that make searches realistic (e.g. a yellow
raincoat, a dinosaur costume for adults, smoke detector, door stopper, phone case, Bluetooth
speaker, garden gnome, plug-in air freshener, mini fridge). Mark exactly one filler as
`"sponsored": true, "ad_anywhere": true` — an absurd ad that shows up in every search
(e.g. a "Mystery Box"). Mark 6 products `"featured": true` for the storefront.

### Properly (`data/products_properly.json`)
| id | what | price | ship |
|---|---|---|---|
| pr_trellis | "The Helios Trellis", brass, with heirloom sunflower seeds (70 days to bloom) | 210 | std, over |
| pr_wood_dino | "The Archosaur", heirloom beech-wood dinosaur, silent | 145 | std, over |
| pr_candles | "Maison Absence" candle trio: Nothing, Less, Gone (masks, doesn't eliminate) | 96 | std, over |
| pr_hourglass | "The Diligence Hourglass", 60 minutes, hand-blown | 220 | std, over |
| pr_arctique | "Arctique" chest freezer 14.2 cu ft, lockable, matte sage | 1890 | std, white |
| pr_warden | "The Warden" double-cylinder deadbolt, solid brass (keyed both sides) | 240 | std, over |
| pr_ice_spheres | "Glacier" clear ice spheres for whisky, set of 12 | 68 | std, over |
| pr_lucida | "Lucida" reading frame +2.00, Italian acetate | 185 | std, over |
| pr_quiet_phone | "The Quiet Phone", minimalist calls-and-texts phone | 340 | std, over |
| pr_repose | "Repose" linen travel sleeve for mattresses, queen | 160 | std, over |
| pr_notebooks | "The Unwritten" linen notebooks, set of 6 | 84 | std, over |
Plus 6 filler (e.g. a $90 "intentional" umbrella, olive oil, wool throw, a lamp, a $40 "single
perfect lemon", ceramic mug). 4 featured.

### Bargain Basement (`data/products_bargain.json`)
| id | what | price | clue |
|---|---|---|---|
| bb_hedge | "YELLOW ARTIFICIAL HEDGE PANEL 6X8 PRIVACY!!" | 14.99 | spec "Size: 6 x 8 in" (inches!) |
| bb_robo_dino | "ROBOT DINOSAUR TRANSFORM 3IN1 KIDS TODDLER LOVE!!" | 9.99 | spec "Age: 8+ (small parts)"; "212 pcs" |
| bb_odor9000 | "ODOR ANNIHILATOR 9000 ULTRA PLUG-IN!!!" | 6.99 | review: it's an air freshener with a sticker |
| bb_spy_detector | "HIDDEN CAM SMOKE DETECTOR 4K NIGHT VISION + AUDIO REC" | 29.99 | records audio |
| bb_freezer | "BIG CHEST FREEZER LOCKABLE!!! (PHOTO FOR REFERENCE)" | 99 | spec "Capacity: 3.5 cu ft" |
| bb_smartlock | "SMART LOCK APP CONTROL NO WIFI NEEDED???" | 12 | review: opens with a fridge magnet |
| bb_dryice | "DRY ICE 50KG BULK FAST COOL??" | 19.99 | review: arrived as a bag of water; `units` 50 |
| bb_readers | "READING GLASSES +2.00 3PK FASHION" | 4.99 | spec "Strength: +1.25" |
| bb_phone | "PHONE (NEW) 4G UNLOCK???" | 9 | spec "SIM: not included / not supported" |
| bb_tarp | "TARP HEAVY DUTY WATERPROOF!!" | 5 | spec "Thickness: 0.5 mil" |
| bb_mattress_bag | "BAG FOR MATTRESS??? ANY SIZE" | 3 | spec "Size: Twin" |
| bb_trophies | "TROPHY #1 EMPOLYEE GOLD 6PK" | 11 | typo is on the product |
All Bargain products ship `["bb_slow","bb_less"]`. Plus 6 filler (knockoff speaker "BOSS SOUND",
"PREMIUM" umbrella, "LUXURY" watch, sunglasses, etc.). 4 featured.

### Industrial Solutions Direct (`data/products_industrial.json`)
| id | what | price | moq | ship |
|---|---|---|---|---|
| isd_fence_screen | Construction privacy screen, safety yellow, 6 ft x 50 ft, printed "CAUTION" | 28 | 1 | ltl, will |
| isd_ozone | OZ-12000 commercial ozone generator, 12,000 mg/h. Spec/warnings: "DO NOT OPERATE IN OCCUPIED SPACES. Ozone is harmful to people, pets and plants." | 89 | 1 | ltl, will |
| isd_timeclock | RFID badge time-clock terminal, 50 badges, audible beep | 289 | 1 | ltl, will |
| isd_freezer | Commercial chest freezer 21 cu ft, lockable, stainless | 689 | 1 | ltl only |
| isd_storeroom | ANSI Grade 1 storeroom lockset: always locked outside, free egress inside (fire code) | 68 | 1 | ltl, will |
| isd_dryice | Dry ice pellets, food grade, priced per kg | 3.20 | 25 | spec, will (`units` 1) |
| isd_poly10 | Poly sheeting 10 mil, 20 x 100 ft | 119 | 1 | ltl, spec, will |
| isd_earmuffs | Ear defenders NRR 31 | 8.90 | 10 | ltl, will |
Plus 6 filler (nitrile gloves case MOQ 10, 55-gal open-head steel drum, zip ties 1000ct, pallet
jack, floor scrubber, hi-vis vests MOQ 12). Industrial reviews are from facilities managers and
are terse. 4 featured.
