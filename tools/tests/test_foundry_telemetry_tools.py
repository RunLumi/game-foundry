"""Tests for the Godot telemetry vendoring and build-time config tools. Synthetic game dirs only."""
import base64
import os
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import sync_foundry_telemetry as sync  # noqa: E402
import telemetry_config as cfg  # noqa: E402

KEY = base64.urlsafe_b64encode(bytes(range(32))).decode().rstrip("=")  # test-only key
ENV = {"TELEMETRY_ENDPOINT": "https://telemetry.example.test", "TELEMETRY_KEY": KEY}
PRESETS = '[preset.1.options]\npackage/unique_name="Com.Example.Game"\n[preset.0.options]\napplication/bundle_identifier="com.example.ios"\n'


class ConfigTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.game = Path(self.tmp.name)
        (self.game / "export_presets.cfg").write_text(PRESETS, encoding="utf-8")

    def test_app_id_prefers_android_package_and_is_lowercase(self):
        self.assertEqual(cfg.app_id_from_presets(self.game), "com.example.game")

    def test_config_is_written_without_echoing_the_key(self):
        out = cfg.write(self.game, ENV, "v1", "production", None)
        text = out.read_text(encoding="utf-8")
        self.assertIn('app="com.example.game"', text)
        self.assertIn(KEY, text)  # the file holds the key; stdout/stderr never do
        if os.name != "nt":
            self.assertEqual(oct(out.stat().st_mode & 0o777), "0o600")

    def test_missing_environment_is_an_error_not_a_blank_file(self):
        with self.assertRaises(cfg.ConfigError):
            cfg.write(self.game, {}, "v1", "production", None)
        self.assertFalse((self.game / "telemetry.cfg").exists())

    def test_rejects_insecure_endpoint_short_key_bad_kid_bad_app_bad_environment(self):
        good = ("https://t.example.test", KEY, "v1", "com.example.game", "production")
        cfg.validate(*good)
        for bad in (
            ("http://t.example.test", KEY, "v1", "com.example.game", "production"),
            ("https://t.example.test", "AAAA", "v1", "com.example.game", "production"),
            ("https://t.example.test", KEY, "bad kid", "com.example.game", "production"),
            ("https://t.example.test", KEY, "v1", "Com.Example", "production"),
            ("https://t.example.test", KEY, "v1", "com.example.game", "prod"),
            ('https://t.example.test"x', KEY, "v1", "com.example.game", "production"),
        ):
            with self.assertRaises(cfg.ConfigError, msg=str(bad)):
                cfg.validate(*bad)

    def test_override_app_for_intentional_grouping(self):
        out = cfg.write(self.game, ENV, "v1", "staging", "com.example.group")
        self.assertIn('app="com.example.group"', out.read_text(encoding="utf-8"))


class EnvironmentTests(unittest.TestCase):
    def test_ci_secret_names_win_over_the_old_names(self):
        env = {"TELEMETRY_ENDPOINT": "https://telemetry.example.test/v1/ingest", "TELEMETRY_KEY": KEY,
               "TELEMETRY_KID": "k2", "FOUNDRY_TELEMETRY_ENDPOINT": "https://old.example.test"}
        # A full ingest URL is trimmed to the base URL because the client appends /v1/ingest.
        self.assertEqual(cfg.credentials(env), ("https://telemetry.example.test", KEY, "k2"))

    def test_verify_env_never_prints_the_key(self):
        import contextlib
        import io
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            self.assertEqual(cfg.verify_env({"TELEMETRY_ENDPOINT": "https://t.example.test", "TELEMETRY_KEY": KEY}, True), 0)
        self.assertNotIn(KEY, buf.getvalue())

    def test_missing_secrets_fail_only_when_required(self):
        self.assertEqual(cfg.verify_env({}, False), 0)
        self.assertEqual(cfg.verify_env({}, True), 1)
        self.assertEqual(cfg.verify_env({"TELEMETRY_ENDPOINT": "https://t.example.test", "TELEMETRY_KEY": "short"}, False), 1)


GODOT_PROJECT = """config_version=5

[application]

config/name="Demo"
run/main_scene="res://main.tscn"

[display]

window/size/viewport_width=414
"""

GAME_PRESETS = """[preset.0]

name="Web Playtest"
platform="Web"

[preset.0.options]

include_filter=""

[preset.1]

name="iOS"
platform="iOS"

[preset.1.options]

include_filter=""
application/bundle_identifier="com.example.demo"

[preset.2]

name="Android"
platform="Android"

[preset.2.options]

include_filter="extra/*"
package/unique_name="com.example.demo"
permissions/internet=false
"""


class SyncTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.game = self.root / "games" / "demo"
        (self.game / "scripts").mkdir(parents=True)
        (self.game / "project.godot").write_text(GODOT_PROJECT, encoding="utf-8")
        (self.game / "export_presets.cfg").write_text(GAME_PRESETS, encoding="utf-8")
        (self.game / "scripts" / "main.gd").write_text(
            'extends Control\nconst Telemetry := preload("res://scripts/telemetry/telemetry.gd")\n'
            "func _ready() -> void:\n\tTelemetry.switch_in(self)\n\tTelemetry.privacy_link_in(self)\n",
            encoding="utf-8",
        )

    def test_render_keeps_extends_first_and_adds_provenance(self):
        for src in sync.kit_files():
            lines = sync.render(src).splitlines()
            self.assertTrue(lines[0].startswith("extends"), src.name)
            self.assertIn("Vendored from shared/foundry-telemetry", lines[1])

    def test_kit_ships_only_runtime_files(self):
        names = {p.name for p in sync.kit_files()}
        self.assertEqual(names, {"telemetry.gd", "telemetry_core.gd", "telemetry_gcm.gd", "telemetry_store.gd", "telemetry_wire.gd"})

    def test_wiring_a_game_is_complete_and_idempotent(self):
        self.assertIn("autoload", sync.wire("demo", self.root, {}))
        self.assertEqual(sync.problems("demo", self.root), [])
        self.assertEqual(sync.wire("demo", self.root, {}), [])
        proj = (self.game / "project.godot").read_text(encoding="utf-8")
        # Godot keeps sections sorted: [autoload] sits between [application] and [display].
        self.assertLess(proj.index("[application]"), proj.index("[autoload]"))
        self.assertLess(proj.index(sync.AUTOLOAD_LINE), proj.index("[display]"))

    def test_native_presets_ship_config_and_android_gets_internet_web_stays_dark(self):
        sync.wire("demo", self.root, {})
        presets = (self.game / "export_presets.cfg").read_text(encoding="utf-8")
        web, ios, android = presets.split("[preset.1]")[0], *presets.split("[preset.1]")[1].split("[preset.2]")
        self.assertIn('include_filter=""', web)  # web builds never carry the key
        self.assertIn('include_filter="telemetry.cfg"', ios)
        self.assertIn('include_filter="extra/*, telemetry.cfg"', android)
        self.assertIn("permissions/internet=true", android)

    def test_drift_missing_autoload_and_missing_switch_are_reported(self):
        sync.wire("demo", self.root, {})
        (self.game / "scripts" / "telemetry" / "telemetry_core.gd").write_text("extends RefCounted\n", encoding="utf-8")
        (self.game / "project.godot").write_text(GODOT_PROJECT, encoding="utf-8")
        (self.game / "scripts" / "main.gd").write_text("extends Control\n", encoding="utf-8")
        found = " ".join(sync.problems("demo", self.root))
        for needle in ("telemetry_core.gd", "autoload", "Settings switch"):
            self.assertIn(needle, found)

    def privacy_problems(self, code: str) -> list[str]:
        (self.game / "scripts" / "main.gd").write_text(code, encoding="utf-8")
        return sync.privacy_link_problems(self.game)

    def test_a_game_without_a_privacy_link_is_reported(self):
        sync.wire("demo", self.root, {})
        for code in ("extends Control\n",
                     "extends Control\nfunc f():\n\tTelemetry.switch_in(self)\n",  # drawn by hand: nothing is placed
                     'extends Control\nconst U := "https://runlumi.app/games/privacy/"\n'):  # a URL is not a button
            self.assertIn("privacy policy link", " ".join(self.privacy_problems(code)), code)
            self.assertIn("privacy policy link", " ".join(sync.problems("demo", self.root)), code)

    def test_each_way_to_show_the_privacy_link_is_accepted(self):
        for code in ("extends Control\nfunc f():\n\tTelemetry.privacy_link_in(self)\n",
                     "extends Control\nfunc f():\n\tTelemetry.switch_after(motion)\n",
                     "extends Control\nfunc f():\n\tTelemetry.switch_in(column)\n",
                     "extends VBoxContainer\nfunc f():\n\tTelemetry.switch_in(self)\n",
                     'extends Control\nvar open_url := OS.shell_open\nconst U := "https://runlumi.app/games/privacy/"\n'
                     'func f():\n\tb.name = "PrivacyButton"\n'):
            self.assertEqual(self.privacy_problems(code), [], code)

    def test_the_vendored_toggle_code_alone_is_not_a_switch_or_a_link(self):
        kit = 'extends RefCounted\nconst N := "DisplayHighContrastToggle"\nstatic func attach_toggles(root):\n\tDisplay.attach_toggles(root)\n'
        (self.game / "scripts" / "feedback.gd").write_text(kit, encoding="utf-8")
        self.assertNotEqual(self.privacy_problems("extends Control\n"), [])
        self.assertNotEqual(sync.switch_problems(self.game), [])
        used = "extends Control\nfunc f():\n\tFeedback.attach_toggles(self)\n"
        self.assertEqual(self.privacy_problems(used), [])
        self.assertEqual(sync.switch_problems(self.game), [])

    def test_a_games_own_link_must_carry_the_name_the_kit_looks_for(self):
        code = ('extends Control\nvar open_url := OS.shell_open\nconst U := "https://runlumi.app/games/privacy/"\n'
                "func f():\n\tFeedback.attach_toggles(self)\n")
        self.assertIn("second one", " ".join(self.privacy_problems(code)))

    def test_kit_and_tool_agree_on_the_link(self):
        kit = (sync.KIT / "telemetry.gd").read_text(encoding="utf-8")
        self.assertIn(f'PRIVACY_URL := "{sync.PRIVACY_URL}"', kit)
        self.assertIn(f'PRIVACY_LABEL := "{sync.PRIVACY_LABEL}"', kit)
        missing = [loc for loc, table in sync.translations().items() if not table.get(sync.PRIVACY_LABEL)]
        self.assertEqual(missing, [])

    def test_hyphenated_locale_codes_are_translated(self):
        table = sync.translations()
        self.assertEqual(sync.text_for("zh-Hans", sync.PRIVACY_LABEL, table), table["zh_Hans"][sync.PRIVACY_LABEL])
        self.assertEqual(sync.text_for("no", sync.PRIVACY_LABEL, table), table["nb"][sync.PRIVACY_LABEL])

    def test_english_string_table_gets_the_switch_and_loses_the_old_footer(self):
        (self.game / "i18n").mkdir()
        (self.game / "i18n" / "strings.csv").write_text(
            "keys,en\n\"No ads, no account, no tracking. Plays offline.\",\"No ads, no account, no tracking. Plays offline.\"\n",
            encoding="utf-8",
        )
        sync.wire("demo", self.root, sync.translations())
        table = (self.game / "i18n" / "strings.csv").read_text(encoding="utf-8")
        self.assertIn(sync.SWITCH_LABEL, table)
        self.assertNotIn("no tracking. Plays offline.", table)
        self.assertEqual(sync.string_problems(self.game), [])

    def apple_root(self, tmp: str, platforms: tuple[str, ...]) -> tuple[Path, Path]:
        """A folder with one game that has these store presets."""
        root = Path(tmp)
        game = root / "games/demo"
        game.mkdir(parents=True)
        (game / "project.godot").write_text(f"[autoload]\n\n{sync.AUTOLOAD_LINE}\n\n[display]\n", encoding="utf-8")
        if platforms:
            (game / "export_presets.cfg").write_text("\n".join(
                f'[preset.{n}]\n\nplatform="{name}"\ninclude_filter=""\n\n[preset.{n}.options]\n\nsome/option=true\n'
                for n, name in enumerate(platforms)), encoding="utf-8")
        return root, game

    def test_a_game_without_an_iphone_build_needs_no_apple_addon(self):
        for platforms in ((), ("Web", "Android")):
            with tempfile.TemporaryDirectory() as tmp:
                root, game = self.apple_root(tmp, platforms)
                self.assertEqual(sync.apple_problems("demo", root), [])
                sync.wire("demo", root, sync.translations())
                self.assertFalse((game / sync.APPLE_ADDON).exists())

    def test_every_iphone_game_is_wired_for_apple_without_a_flag(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, game = self.apple_root(tmp, ("Web", "iOS", "Android"))
            found = " ".join(sync.apple_problems("demo", root))
            for part in ("add-on", "min_ios_version", "product_interaction", "device_id", "coarse_location", "test_apple_net.gd"):
                self.assertIn(part, found)
            self.assertIn("Apple add-on", sync.wire("demo", root, sync.translations()))
            self.assertEqual(sync.apple_problems("demo", root), [])
            self.assertEqual(sync.wire("demo", root, sync.translations()), [])
            presets = (game / "export_presets.cfg").read_text(encoding="utf-8")
            for _start, _end, platform in sync.preset_sections(presets):
                block = presets[_start:_end]
                self.assertEqual("privacy/collected_data" in block, platform == "iOS", platform)
                self.assertEqual("min_ios_version" in block, platform == "iOS", platform)

    def test_wrong_iphone_answers_are_reported_and_corrected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, game = self.apple_root(tmp, ("iOS",))
            presets = game / "export_presets.cfg"
            presets.write_text(
                presets.read_text(encoding="utf-8") + 'application/min_ios_version="14.0"\nprivacy/collected_data/device_id/collected=false\n',
                encoding="utf-8",
            )
            sync.wire("demo", root, sync.translations())
            self.assertEqual(sync.apple_problems("demo", root), [])
            self.assertEqual(presets.read_text(encoding="utf-8").count("device_id/collected="), 1)
            self.assertEqual(presets.read_text(encoding="utf-8").count("min_ios_version="), 1)
            presets.write_text(
                presets.read_text(encoding="utf-8").replace("device_id/linked_to_user=false", "device_id/linked_to_user=true"),
                encoding="utf-8",
            )
            self.assertEqual(len(sync.apple_problems("demo", root)), 1)

    def test_a_newer_minimum_ios_is_kept(self):
        text = '[preset.0]\n\nplatform="iOS"\n\n[preset.0.options]\n\napplication/min_ios_version="16.0"\n'
        self.assertIn('min_ios_version="16.0"', sync.with_apple_settings(text))

    def test_apple_addon_is_ordered_and_checked(self):
        with tempfile.TemporaryDirectory() as tmp:
            root, game = self.apple_root(tmp, ("iOS",))
            project = game / "project.godot"
            sync.wire("demo", root, sync.translations())
            sync.wire("demo", root, sync.translations())
            self.assertEqual(project.read_text(encoding="utf-8").count("FoundryAppleNet="), 1)
            (game / sync.APPLE_ADDON / "apple_net.gd").write_text("extends Node\n", encoding="utf-8")
            self.assertEqual(len(sync.apple_problems("demo", root)), 1)
            sync.wire("demo", root, sync.translations())
            self.assertEqual(sync.apple_problems("demo", root), [])
            project.write_text(f"[autoload]\n\n{sync.APPLE_AUTOLOAD}\n{sync.AUTOLOAD_LINE}\n", encoding="utf-8")
            self.assertEqual(len(sync.apple_problems("demo", root)), 1)

    def test_unity_game_is_refused(self):
        (self.root / "games" / "unity-game").mkdir(parents=True)
        with self.assertRaises(ValueError):
            sync.wire("unity-game", self.root, {})


if __name__ == "__main__":
    unittest.main()
