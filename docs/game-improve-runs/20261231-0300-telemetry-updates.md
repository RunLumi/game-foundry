mode: release

# Usage statistics in the older live games: store updates (2026-12-31)

**Task.** The owner asked for the shared usage statistics in every game, then for updates of the live games whose builds came before them. Code: PR 726 (coverage) and PR 731 (versions and listing text). Every package was built from 2111ca3a8, the head of PR 731, with all its checks passed.

## Sent

| Store | What | State on 2026-12-31 |
| --- | --- | --- |
| Google Play | 27 games, to production with the Data safety form and listing text | Production holds the new version code in all 27. Public page updated for Farkle Table, Hitori Grove, Orbit Decay and Stomplands; the other 23 not yet |
| App Store | Farkle Table 1.0.2 (9), Tangram Atelier 1.3.1 (14), Mancala Shore 1.0.5 (12), Daily Logic Mystery 1.0.2 (9), UNFOLLOW 1.0.3 (9) | Waiting for review, automatic release after approval |
| App Store | Header and search banner for the same five | Waiting for review, one submission per game |

Versions, builds and submission ids are in `store/release-status.csv`. Mancala Shore got no Google Play update: its live 1.0.4 already reports statistics.

The other older iPhone games are held. The owner chose small batches because of Apple's spam rule (4.3). Send the next batch only after Apple has answered on these five; stop and tell the owner at a new 4.3 rejection.

## Declarations

- **App Privacy**, same answers for all five, published before the versions were submitted: Coarse Location, Device ID and Product Interaction; used for Analytics only; not linked to the user's identity; not used for tracking. Each page was read back and says "Data Not Linked to You". The live versions, which send nothing, show this label too until the updates are out.
- **Google Play Data safety:** approximate location, app interactions and device or other IDs; collected, not shared, encrypted in transit, for analytics; players can switch it off.

## Checked

- Game tests: 595 of 595 files passed; six timed out while the machine was busy and passed when run again.
- iPhone packages: version, telemetry config, privacy manifest (three data types, no tracking), iOS 15 minimum, Apple encryption add-on.
- Android bundles: version, signature, telemetry config, no advertising ID permission.
- Banners: looked at in full size and at search-result size; dice faces, pit counts and one wrong building were corrected first.

## Not checked

Real iPhones and Android phones; the banners in Preview in App Store Connect; native review of any language; that the new builds report from players' phones, which only the statistics after release can show.

## Fixed on the way

`asc_listing_text.py` stopped at a listing without promotional text (UNFOLLOW has none). It now leaves that field alone; `tools/tests/test_asc_listing_text.py` covers both cases.

## Next

1. Read Apple's answers. After approval, choose the approved banners for the live version under Header and Search Results.
2. Read the 23 public Google Play pages again.
3. Then prepare the next iPhone batch, with both banners for each game.
