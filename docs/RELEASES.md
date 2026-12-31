# Releases

Every build that went to players or testers, and the tag it was built from.

## Cutting an iPhone build

1. Set the version in `project.godot` and in the iOS and Android presets (the unit tests check that they match). Raise the iOS `application/version` above the last build in the log. Every upload needs a new number, even for the same version.
2. Run the tests, merge to `main`, then tag that commit `v<version>` and push the tag.
3. On GitHub: **Actions → TestFlight → Run workflow**, on `main`, with the tag. Approve the upload when GitHub asks.
4. Apple processes the build, then it shows up in TestFlight. The workflow never submits it for App Store review.
5. Add the build to the log below, even if a later step failed after the upload. Write it as `iOS, build N`, because the workflow reads the highest number from here.

## Log

| Version | Where | Date | Notes |
| --- | --- | --- | --- |
| 0.3.0 | itch | 2026-12-22 | Four weeks, 620 products. Godot 4.5.1. No tag |
| 0.3.1 | iOS, build 1 | 2026-12-22 | First iPhone build, TestFlight only. Tag `v0.3.1`. Same content as 0.3.0, on Godot 4.7.2 |
| 0.3.2 | iOS, build 2 | 2026-12-24 | New app icon, and the bottom tabs stay up in the browser. TestFlight only. Tag `v0.3.2` |
| 0.4.0 | itch | 2026-12-29 | Fixes the wheel and trackpad scroll that snapped back to the top. First itch build with in-game fake ads and perks, employee IDs and the new icon. Built from `ff6e1c5`. No tag |
