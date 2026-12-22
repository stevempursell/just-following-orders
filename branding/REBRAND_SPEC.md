# In-game rebrand spec: Not Ideal Studios → KnotTheory Games

For the Square One, Gasp (Fable) and Just Following Orders dev agents. Apply in each game's own repo on a branch, and do not touch the website (notideal-studios), which is handled separately.

## Canonical strings

| Use | Old | New |
|---|---|---|
| Studio / company name (credits, About, splash, metadata) | Not Ideal Studios | **KnotTheory Games** |
| Logo wordmark (artwork only) | n/a | KNOT THEORY GAMES |
| Copyright line | © 20xx Not Ideal Studios | © 2026 KnotTheory Games |
| Tagline (optional, splash/credits/about) | n/a | Every problem has a solution. |

In text, write "KnotTheory Games" as one word. The two-word "KNOT THEORY" form appears only inside the logo artwork. Before changing it, search case-insensitively for `not ideal`, `notideal`, `not-ideal` and `not_ideal`, in UTF-8 and UTF-16LE (Unreal .uasset/.umap).

## Palette

These hex values are approximate. They were sampled from the brand-sheet raster, so replace them if exact values become available.

| Name | Hex | Use |
|---|---|---|
| Curiosity Lime | #CFE123 | logo mark, accents, primary buttons |
| Moss Green | #60602F | secondary accents |
| Notebook Paper | #FCE0B5 | wordmark, body text on dark |
| Discovery Red | #EB5D36 | alerts, highlights (sparingly) |
| Splash background | #2E2B28 | full-bleed fill behind splash art |
| Icon background | #222120 | fill behind the icon mark |

## Asset pack (this folder)

- `splash/splash_1920x1080.png`, `splash_2560x1440.png`: desktop studio splash
- `splash/splash_portrait_1080x1920.png`: portrait / mobile
- `splash/splash_ios_2732x2732.png`: iOS launch image (center-safe)
- `logo/lockup_full_dark.png`: mark + wordmark + tagline (credits screen, About)
- `logo/lockup_notagline_dark.png`: mark + wordmark
- `logo/mark_dark.png`: knot mark only
- `icon/icon_1024.png` … `icon_16.png`, `icon/icon.ico`: square, unmasked (the OS applies rounded corners)

**Limitation:** these are crops of the 1536×1024 brand sheet, upscaled 1.1–2.7×. They are fine for splash screens and credits at 1080p. They look soft at 4K and as a 1024 store icon, and there is no transparent or vector version. Swap them in once the high-res or vector logo source exists. The filenames will stay the same.

## Unreal (Gasp / Fable, other gasp-* projects)

1. `Config/DefaultGame.ini`, `[/Script/EngineSettings.GeneralProjectSettings]`: set `CompanyName=KnotTheory Games`, `CopyrightNotice=© 2026 KnotTheory Games`, and update `CompanyDistinguishedName` / `Homepage` if they are set. **Leave `ProjectName`/`ProjectID` unchanged.**
2. Studio splash: replace the studio logo texture in the startup/splash widget or level with `splash/splash_1920x1080.png`. For the engine-level splash (Project Settings › Windows › Splash), use the same image.
3. Credits and main-menu "About" widgets: replace the text, and the logo texture with `logo/lockup_full_dark.png`.
4. Windows game icon (Project Settings › Windows › Game Icon): `icon/icon.ico`.
5. Grep `.uasset`/`.umap` for the old name in UTF-16LE. Any hits must be fixed in the editor (localization tables, widget text), not by binary edits.

## Godot (Square One iOS)

1. `project.godot`: `application/boot_splash/image` = `splash/splash_portrait_1080x1920.png` (or the landscape one, to match orientation), and `boot_splash/bg_color` = `Color(0.18, 0.17, 0.157, 1)` (#2E2B28). Set `application/config/icon` to `icon/icon_1024.png`.
2. `export_presets.cfg`: update any copyright/company display fields, and set the iOS icon slots from the `icon/` sizes (Godot can generate the rest from the 1024).
3. **Do not change `application/bundle_identifier`** (or Android `package/unique_name`) if the app is already on App Store Connect or TestFlight. A new bundle ID makes it a new app. Display-name changes are safe.
4. Search `.tscn`, `.gd` and `.tres` for credits/about strings.

## Just Following Orders

The game has its own app icon since 2026-12-22 (a parcel with eyes in the handle hole). Vector sources are in `game_icon/`; the exported files are `assets/branding/icon_1024.png`, `icon.ico` and the two `android_icon_*` layers. Don't replace them with the studio mark in `icon/`, which stays the studio's own. `icon_small.svg` (no lettering or label) is used for the 16, 32 and 48 px sizes in `icon.ico`.

Only versioned build folders and zips (0.1.x–0.2.0) were found under `F:\Dev\jfo - challenge`, with no engine project. Apply the same text and asset swaps in the source project wherever it lives. If the studio name is baked into the shipped builds, it changes only from the next build onward.

## Don't change without the owner's sign-off

- Bundle IDs and package names, store app records, save-file paths or user-data folder names that include the old studio name (changing them orphans existing saves), and Steam/itch app IDs.
- If a save/config path contains "NotIdeal", report it and leave it as is.
