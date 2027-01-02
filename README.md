# Just Following Orders

A dark-comedy purchasing simulation. You are Associate 0417 at Provision Services, a remote procurement firm. Clients send requests; you shop four online retailers against budgets, deadlines and fine print, and you are graded on it. Some of the requests are not what they seem.

Godot 4.7.2, GDScript, portrait phone layout (720×1280 design, scales to any portrait window). Four working weeks (Dec 7 to Jan 1), each closing on a recap. There is no story ending: the debt keeps going.

## Play it

- **Godot editor:** open this folder in Godot **4.7.2** and press F5.
- **Exported builds** (not committed; `build/` is gitignored). Export from the editor or headless:
  ```
  godot --headless --path . --export-release Web     build/web/index.html
  godot --headless --path . --export-release Windows build/windows/JustFollowingOrders.exe
  godot --headless --path . --export-release Linux   build/linux/JustFollowingOrders.x86_64
  ```
  Export templates for 4.7.2 must be installed. The web build is single-threaded (no COOP/COEP headers needed), so any static server works: `python3 -m http.server -d build/web 8060`.
- **Phones:** the `iOS` and `Android` presets use the ID `com.stevepursell.justfollowingorders`. Never change it after the first store upload. `node tools/game.mjs version` raises the version and the store build numbers together.
  ```
  godot --headless --path . --export-release iOS build/ios/JustFollowingOrders.ipa   # writes an Xcode project; set the Apple team ID in the preset first
  godot --headless --path . --install-android-build-template --export-release Android build/android/JustFollowingOrders.aab   # needs Java 17, the Android SDK and a keystore
  ```
  iPhone builds normally come from the TestFlight workflow on GitHub instead, so no Mac is needed: see `docs/standards/git-workflow.md`.

  Keep the team ID, keystore and passwords out of the repo. Godot reads the keystore from `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` and `_PASSWORD`.

## How to play

1. Open the client's chat in **Chats**. Every case is a conversation: the request, a pinned case file (budget, deadline, notes) and some ambiguity.
2. Tap **Shop for this case**, pick a retailer, search or browse, inspect listings, read reviews, compare.
3. Add to cart, then **Checkout**: charge it to a case and pick a shipping speed. Deadline badges tell you if it meets the date.
4. Every action costs in-game minutes. The day ends at 5:00 PM (or when you clock out in **Office**), and you get a Performance Review.
5. Saving is automatic after every action. **Continue** on the title screen resumes.

## Tests

`node tools/game.mjs test` runs the checks that GitHub runs on every pull request: the first two below. Releases are in `docs/standards/git-workflow.md`.

```
godot --headless --path . res://tests/test_runner.tscn          # 557 unit/integration checks
godot --headless --path . res://tests/scroll_test.tscn          # wheel, trackpad and touch scrolling
xvfb-run -a godot --path . res://tests/playthrough.tscn -- escape   # full 3-day bot: escape | report | bystander | sloppy
xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/screens.tscn   # 30 screenshots to /tmp/shots
```

## Layout

- `scripts/core/` pure logic: calendar, shipping quotes, search, evaluator, condition language.
- `scripts/autoload/` `Data` (JSON loader), `G` (game state, time, saves), `Ads` (fake adverts, offers, perks), `Sfx` (audio).
- `scripts/ui/` code-built UI: PAL Messenger shell (desk.gd), five tabs (Chats, Browser, Cart, Orders, Me), a Safari-style browser for vendor sites (its controls sit above the tabs), story and evaluation screens.
- `data/` all content as JSON: retailers, products, cases, customers, story, balance.
- `assets/` fonts (OFL/Apache, licenses included), synthesized audio, icon.
- `tools/make_audio.py` regenerates all SFX and music.
- `docs/DEV_NOTES.md` design decisions and known issues.
