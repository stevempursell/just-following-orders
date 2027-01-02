# Releases: Just Following Orders

Every build that left the PC, and where it went. How releases work is in `docs/standards/git-workflow.md`. Where this game goes is set in `game.json`.

## Set-up

Until every line that applies is ticked, keep `"handsOff": false` in `game.json`. Steve says when to change it.

- [x] `game.json` is filled in: itch page, platforms, tests, and whether it goes to Apple
- [ ] The tests run on a pull request and pass
- [ ] `main` needs the `test` check to pass before merging (public repos; private ones need GitHub Pro, so Claude checks the result itself)
- [ ] An itch rollback has been tried once on a hidden channel
- [ ] Kept builds have a second copy off this PC
- [ ] **Apple games, public repo:** the `testflight` environment has its four secrets, Steve as required reviewer, and only allows `main`

## Log

One row per upload, added by `tools/game.mjs`. Keep the wording `iOS, build N`, because the TestFlight workflow reads it.

| Version | Where | Commit | Date | Notes |
|---|---|---|---|---|
| 0.3.0 | itch, html5 | - | 2026-12-22 | Four weeks, 620 products. Godot 4.5.1. No tag |
| 0.3.0 | itch, windows | - | 2026-12-22 |  |
| 0.3.0 | itch, linux | - | 2026-12-22 |  |
| 0.3.1 | iOS, build 1 | d3dac42 | 2026-12-22 | First iPhone build, TestFlight only. Same content as 0.3.0, on Godot 4.7.2 |
| 0.3.2 | iOS, build 2 | b2ca64a | 2026-12-24 | New app icon, and the bottom tabs stay up in the browser. TestFlight only |
| 0.4.0 | itch, html5 | ff6e1c5 | 2026-12-29 | Fixes the wheel and trackpad scroll that snapped back to the top. First itch build with in-game fake ads and perks, employee IDs and the new icon |
| 0.4.0 | itch, windows | ff6e1c5 | 2026-12-29 |  |
| 0.4.0 | itch, linux | ff6e1c5 | 2026-12-29 |  |
| 0.4.0 | iOS, build 3 | ff6e1c5 | 2027-01-01 | TestFlight |
