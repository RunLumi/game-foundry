mode: improve

# 20270102-1604: Chalk Sixty-Six, from the Windows build to App Review

**Why this mode.** The last run (persimmon-go, 13:06) was `improve`, so this one would be NEW. Forced to IMPROVE by rule (b): Chalk Sixty-Six, built by a NEW run on the Windows PC, had been sent to neither store. Night Train Durak is also unsent, but its record says the owner decides first, so it was left alone.

**Also done first.** Merged the open pull requests RunLumi/game-foundry 858, 860 and 861.

## Changes
No gameplay change, and not the task's five improvements: this run was the release work the build still lacked.

1. Both App Store banners (Codex built-in image generation, no personal data; `store/assets/chalk-sixty-six/app-store-banners/`).
2. Store pictures cut from eight to five: two were scrolled pages cut mid-line, and the tally showed a lopsided marriage count (23 against 39).
3. iOS signing profile added to `export_presets.cfg`.
4. Review notes shortened in App Store Connect: the tool appended the whole description and cut item 6 at the 4,000 limit.

Left as it is, on purpose: German-suited cards (the largest known gap against Austrian rivals) need new suit names in 36 languages; that is the next improvement to consider.

## Tests
Godot 4.7.2 on the Mac, headless, every `games/chalk-sixty-six/tests/test_*.gd`: all rc=0, no SCRIPT ERROR, Parse Error or FAIL lines. CI: see the pull request.

## Builds (commit 2feb5d642, statistics configuration included)
- IPA SHA-256 `bc24e386941c8dbdb1eb54e41950a427c670fdb974f2fdf9cc06f3279a9870c2`
- AAB SHA-256 `0e583dc654130eaafae7bcaa361ee0a6cf1af5f60e0d90d76f376cecc1b99b59`

## Stores
- **App Store:** record 6855403704 created. Listing in 38 locales (no Vietnamese), five pictures, both banners in version 1.0.0, free, automatic release. App Privacy published: Data Not Linked to You (Coarse Location, Device ID, Product Interaction), analytics, no tracking. Age rating all none, content rights: no third-party content. Submitted 2027-01-02, submission `763f3cd2-5ee6-4137-afe2-d81f0cb0f7a6`, read back WAITING_FOR_REVIEW. **Not live.**
- **Google Play:** app creation refused (weekly limit for new apps). The two declarations on the form were ticked; no app was created. Nothing else sent.

## Not verified
Any phone, tablet or simulator; banner Preview on iPhone and iPad; how the shipped build behaves offline on a device; sound and haptics; VoiceOver and TalkBack; players; native review of 35 languages; rivals in play.

## Next
Read Apple's answer. Next week create the Play app (older waiting games first) and send it. Deploy is not needed: https://runlumi.app/games/chalk-sixty-six/ already answers 200.
