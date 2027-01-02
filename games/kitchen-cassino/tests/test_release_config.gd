extends "res://tests/base.gd"
## What a build of this version must carry: name, version, portrait, the renderer, the
## statistics autoload and review add-on, the icons, and the review release number. The store
## settings are checked when export_presets.cfg is there.

const Main = preload("res://scripts/main.gd")
const VERSION := "1.0.0"
const BUILD := 1
const BUNDLE := "com.streamentry.kitchencassino"


func run() -> void:
	expect(ProjectSettings.get_setting("application/config/name") == "Kitchen Table Cassino", "the name in the app")
	expect(ProjectSettings.get_setting("application/config/version") == VERSION, "version %s" % VERSION)
	expect(Main.RELEASE == BUILD, "the review request counts build %d" % BUILD)
	expect(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/main.tscn", "the main scene")
	expect(int(ProjectSettings.get_setting("display/window/handheld/orientation")) == 1, "portrait")
	expect(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile") == "gl_compatibility", "the compatibility renderer")
	expect(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "Android's Back is handled by the game")
	expect(root.has_node("FoundryTelemetry"), "the statistics autoload")
	expect(ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray()).has("res://addons/foundry_review/plugin.cfg"), "the review add-on")
	for name in ["icon.png", "icon_fg.png", "icon_bg.png"]:
		var image := Image.load_from_file(ProjectSettings.globalize_path("res://" + name))
		expect(image != null and image.get_size() == Vector2i(1024, 1024), "%s is 1024 square" % name)
		if name == "icon.png" and image != null:
			expect(image.detect_alpha() == Image.ALPHA_NONE, "icon.png has no transparency")
	for path in ["res://fonts/OFL-Bitter.txt", "res://fonts/OFL-Commissioner.txt", "res://assets/sfx/CREDITS.txt"]:
		expect(FileAccess.file_exists(path), "the licence file %s" % path)
	if not FileAccess.file_exists("res://export_presets.cfg"):
		print("test_release_config: no export_presets.cfg yet; store settings not checked")
		return
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg").replace("\r", "")
	expect(presets.contains('application/bundle_identifier="%s"' % BUNDLE) and presets.contains('package/unique_name="%s"' % BUNDLE),
		"both stores use %s" % BUNDLE)
	expect(presets.contains("version/code=%d\n" % BUILD) and presets.contains('application/version="%d"' % BUILD), "build %d on both" % BUILD)
	expect(presets.contains('version/name="%s"' % VERSION) and presets.contains('application/short_version="%s"' % VERSION), "version %s on both" % VERSION)
	expect(presets.count('include_filter="telemetry.cfg"') == 2, "both store builds carry the statistics settings")
	expect(presets.contains("ITSAppUsesNonExemptEncryption</key><false/>") == FileAccess.file_exists("res://addons/foundry_apple_net/foundry_apple_net.gdextension"),
		"the encryption answer matches the Apple network add-on")
