mode: fix

# Characters an iPhone leaves blank: checked in every Godot game (2026-12-30)

**Task.** Card suits printed as text were missing on iPhones. The card games were handled in [the suits run](20261230-0015-card-suits-ios.md). This run looks for the same fault in all other games, adds the missing tests and a guard for the whole repository. `games/evergrove` was not touched.

## What iOS and Android really draw
A small probe app drew 26 characters in five fonts (engine font, system "sans-serif", Helvetica Neue, Georgia, bundled Atkinson Hyperlegible).

| Character | iPhone simulator, iOS 18.5 | Android 36 emulator | Mac |
| --- | --- | --- | --- |
| → ← ↑ ↓ ✓ ✗ ★ ● ○ ◉ ◆ ■ □ │ ━ Ⅱ ≈ · | drawn | drawn | drawn |
| ♠ ♥ ♦ ♣ ☀ ⚠ ▶ | **blank**, except the suits in Georgia, which has them | drawn, suits and sun as colour emoji | drawn |
| ◌ | box with its code, except in Georgia | drawn | drawn |

- So the fault is with emoji-type characters, and only on iPhones. Arrows, ticks, stars and circles are safe without a bundled font.
- `TextServer` says the seven blank characters are present (glyph found, nothing painted), so a test that asks Godot cannot see the fault. The picture showed it.

## Found and fixed
| Game | Fault on iPhone | Now |
| --- | --- | --- |
| Akari Evening | the lamp (☀) and the warning sign (⚠) were blank: a placed lamp was an empty yellow square | the sun is a drawn shape; the warning line starts with "!" |
| Marble Fork (not on a store) | a legal landing (◌) was a box with a code | "+" |
| Twin Target (not on a store) | the marker of the chosen target and card (▶) was blank | "›" |
| Hopstitch, Long Acre, Millpond, Persimmon Go, Reversi, Turncoat Shogi | carried the old shared card file, not used by the game | current file |

Akari was built before and after the fix and run on the iOS 18.5 simulator: lamps blank before, suns after. English only.

No other game prints such a character in scripts, scenes or string tables. 26 games were also opened headless in their test states: apart from the arrow in Battleship Harbor's help line, which iOS draws, and the Arabic, Hebrew, Persian, Urdu and Bengali names in Tangram Atelier's language list, every character was in a bundled font. Those language names were not looked at on a phone.

## Found on the way: statistics missing from the iPhone privacy manifest
The first Akari 1.0.2 package sent usage statistics but did not list them in `PrivacyInfo.xcprivacy`, and still used Godot's own encryption while answering that none is used. Akari now has the three data types, Apple's encryption add-on, iOS 15 as the minimum and `test_release_config`. By a search of `export_presets.cfg`, 59 other games with telemetry have the same missing entries. Most of their live builds are older; fix it in each game before its next iPhone build.

## Tests
- New: `test_symbols` for Hanafuda Garden and Akari Evening (Akari's also runs in CI); `tools/tests/test_bundled_symbols.py` fails if any Godot game prints an emoji-type character its fonts lack, also when written as an escape.
- All twelve card games now have `test_symbols`.
- Limits of the guard: it checks the fonts a game ships, not the one a label uses, and it does not see that a shape is really painted.

## Store state, read by API on 2026-12-30 19:00 (UTC+7)
- **iPhone, waiting for review with drawn suits:** Canasta, Crazy Eights, Cribbage, Euchre, FreeCell, Gin Rummy, Hearts, Pinochle, TriPeaks.
- **Pyramid:** 1.0.1 is live without suits; 1.1.0 (3) has the fix and was never uploaded to Apple.
- **Spades:** 1.1.0 (4) is prepared and stays unsent: Apple rejected the game over simulated gambling, which is the owner's decision.
- **Hanafuda:** live 1.0.1; its flower cards never printed suits, so no update is needed.
- **Akari Evening:** 1.0.0 (4) is waiting for its first review on the App Store **with blank lamps**. 1.0.2 (9) in this change has the fix. Its Android version draws the lamp.

## Not checked
Real iPhones and Android phones (none was attached), iOS versions other than 18.5, and native review of any language.

## Releases
- **Pyramid Table 1.1.0 (3)**, built from code identical to main 719770c11 (CI green). Google Play: Data safety sent, bundle, English listing, 86 translations and 8 pictures committed to production on 2026-12-30, for Google to review. App Store: build uploaded, version 1.1.0 opened with automatic release, 50 languages and 8 pictures in place. **Not submitted:** App Privacy must first say what the build sends, and App Store Connect was signed out in the browser pane.
- **Akari Evening 1.0.2 (9):** nothing sent. The waiting 1.0.0 would have to be withdrawn first, which is the owner's decision, and App Privacy must be changed as well.
