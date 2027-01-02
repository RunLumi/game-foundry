# US free access check · 2 January 2027

[Package evidence and public links](us-download-prices.csv)

Checked 114 distinct Android IDs from the public snapshot, release ledger, additional Godot export presets and Mosselora. 57 Play listings showed Install and USD 0. The other 57 returned HTTP 404. US Apple lookup returned 72 free downloads with no in-app purchase label observed in their listing headers. This check supersedes the December price sample for these packages. It does not modify release states or the website’s older snapshot.

A blank price means unknown. A 404 can mean the package is unpublished or unavailable in this market. The Apple cross-check matches bundle IDs using the US lookup API and developer catalog. An absent purchase label cannot rule out an external account or checkout. No store prices, purchase rights or product IDs changed.

## Repeat the Android check

From the repo root, run `python3 tools/store_catalog/verify_play.py store/us-download-prices.csv`. The check reads Google Play's US SoftwareApplication offer for the matching package and publisher. It never writes to the store. Exit 1 means a paid download was found, 2 means incomplete coverage, 0 means every checked price was zero. Refresh the package inventory separately when adding products. Run `python3 -m unittest tools.store_catalog.test_play_price` for parser tests.

## Check the experience separately

For each candidate release, use a clean account with no purchases. Decline offers, go offline and finish a full round or puzzle. Start another, close the app and verify resume. Check that large text and controls remain available. For any paid content verify existing saves and restore purchases. Record device, build and outcome. Gameplay and native purchase flows were not tested by the price scan.
