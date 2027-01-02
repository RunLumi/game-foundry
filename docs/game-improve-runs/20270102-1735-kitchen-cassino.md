mode: improve

# 20270102-1735: Kitchen Table Cassino, from the Windows build to App Review

**Why this mode.** The run before (chalk-sixty-six, 16:04) was `improve`, so this one would be NEW. Forced to IMPROVE by rule (b): two games built by NEW runs on the Windows PC, Kitchen Cassino (10:31) and Erne Spotter (14:47), had been sent to neither store. Cassino is the older. Erne Spotter is still unsent.

**Open pull requests.** RunLumi/game-foundry 866 (Region Digits) was left open: it belongs to the launch-factory task, is marked building-only and has no play screen yet.

## Changes
No gameplay change and not the task's five improvements: this run was the release work the build still lacked.

1. Both App Store banners (`store/assets/kitchen-cassino/app-store-banners/`). Table backgrounds: Codex built-in `image_gen`, no personal data, prompts kept in `src/`. Cards and peg: the game's own drawing code (`games/kitchen-cassino/art/render_banner_parts.gd`), composed by `src/compose.py`, so no card is drawn by an image model.
2. iOS signing profile added to `export_presets.cfg`.
3. Main's Android Back fix (RunLumi/game-foundry 867) merged before the Android bundle was rebuilt.

Store pictures and listing text are the ones the build run made. Checked: the ten of diamonds has ten pips (the two extra diamonds are the corner indices). Seen and left: in the icon and banners the corner suit is larger than the pips, which reads oddly at large sizes.

## Tests
Godot 4.7.2 on the Mac, headless, every `games/kitchen-cassino/tests/test_*.gd` after merging main: 24 of 24 rc=0, no SCRIPT ERROR, Parse Error or FAIL lines. CI: all nine checks passed on 54dc66389 (pull request RunLumi/game-foundry 869).

## Builds (statistics configuration included)
- IPA from a01694bc5, SHA-256 `9635f12133b6cba2bd0a21dee7400dd1372194af6a15a156b995824ec8c8caf9`. It predates the Android Back fix; iPhones have no Back button.
- AAB from 54dc66389 (with the fix), SHA-256 `2085293ee4e6b00d4c68b313911f684549a863b63d9f0de160063a8fc8c7ef5b`. Not uploaded.

## Stores
- **App Store:** record 6855424592 created. Listing in 37 locales (no Vietnamese), eight pictures (iPhone 6.9"), both banners chosen in version 1.0.0, free, all countries except China mainland, automatic release. App Privacy published: Data Not Linked to You (Coarse Location, Device ID, Product Interaction), analytics, no tracking. Age rating all none, content rights: no third-party content. Submitted 2027-01-02 about 18:15 (UTC+7), submission `39a66038-2cd4-4014-b24d-72fdf8572ff9`, read back WAITING_FOR_REVIEW with build 1 attached. **Not approved, not live.**
- **Google Play:** nothing sent. Google refused a new app today (weekly limit, recorded by the 16:04 run), so no second try.

## Not verified
Any phone, tablet or simulator; banner Preview on iPhone and iPad; offline behaviour on a device; sound and haptics; VoiceOver and TalkBack; players of any age; native review of 35 languages; rivals in play. The game is not shown to be better than its strongest rival.

## Next
Read Apple's answer. Finish Erne Spotter the same way. Create the Play app when the weekly limit opens (older waiting games first) with the bundle above or a newer one.
