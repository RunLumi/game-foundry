# Yatzy Veranda: Offline — publish readiness

Generated 2026-12-30 by `tools/brand/publish_checklist.py` from files on disk. Automatic rows are recomputed; human rows change only via `docs/store/gates.json`. A checked box is not a release approval.

## Automatic (from the repo)

- [ ] SEO/GEO/ASO discovery contract (run tools/check_discovery.py --release yatzy-veranda; manual evidence review still required)
- [x] English store master `docs/store/en-US.json`
- [x] Store translations: 75 languages (target ≥ 60 of 76 mapped)
- [x] App icon 1024 wired in project.godot
- [x] Android adaptive icon layers
- [x] Google Play feature graphic 1024×500
- [x] Store screenshots captured from the real build: 8
- [x] Version set in project.godot
- [x] iOS + Android export presets
- [x] Bundled fonts with licence files (5 fonts, 4 licences)
- [x] Parlor kit vendored (motion, feedback, display, safe area)
- [x] QA gates present: contrast, 16 px text, safe area, 3,000-tap UI sweep
- [x] App Store Connect record
- [x] Google Play Console record

Run the test suite yourself before trusting this list: `tools/run_game_tests.sh games/yatzy-veranda`.

## Human gates (owner / players / devices)

- [ ] Account owner approved the English listing
- [ ] Native-speaker review of priority locales (at least en-GB, de, fr, es, ja)
- [ ] Played start-to-finish on a physical iPhone (safe area, text scale, VoiceOver spot-check)
- [ ] Played start-to-finish on a physical Android phone (TalkBack spot-check)
- [ ] Observed sessions with adults 40+ (record bands and denominators)
- [ ] Fonts, sounds, art and puzzle content rights confirmed (OFL files present, original art)
- [ ] App Privacy / Data safety answers entered by the account owner (Data Not Linked to You: Usage Data, Device ID; Play: App activity, Device or other IDs)
- [ ] Age-rating questionnaires completed by the account owner
- [ ] Apple 4.3 distinctness reviewed against the rest of the catalog
- [ ] Founder authorized submission of this specific build

## Next actions

1. SEO/GEO/ASO discovery contract (run tools/check_discovery.py --release yatzy-veranda; manual evidence review still required)
2. Account owner approved the English listing
3. Native-speaker review of priority locales (at least en-GB, de, fr, es, ja)
4. Played start-to-finish on a physical iPhone (safe area, text scale, VoiceOver spot-check)
5. Played start-to-finish on a physical Android phone (TalkBack spot-check)
6. Observed sessions with adults 40+ (record bands and denominators)
7. Fonts, sounds, art and puzzle content rights confirmed (OFL files present, original art)
8. App Privacy / Data safety answers entered by the account owner (Data Not Linked to You: Usage Data, Device ID; Play: App activity, Device or other IDs)
9. Age-rating questionnaires completed by the account owner
10. Apple 4.3 distinctness reviewed against the rest of the catalog
11. Founder authorized submission of this specific build
