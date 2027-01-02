extends "res://tests/harness.gd"
## What a store build of this version must carry, read from the project and export settings:
## the name and ids, version 1.0.0 build 1, portrait on a 375-wide canvas, the wiring of the
## usage statistics (and that no telemetry.cfg is in the project), the iPhone privacy answers,
## the review add-on, the fonts with their licences, and no third-party SDK.
const Main = preload("res://scripts/main.gd")
const ID := "com.streamentry.chalksixtysix"


func run() -> void:
	label = "release config"
	# A Windows checkout may hold these two files with CRLF line ends.
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg").replace("\r\n", "\n")
	var project := FileAccess.get_file_as_string("res://project.godot").replace("\r\n", "\n")
	var version: String = ProjectSettings.get_setting("application/config/version")
	expect(ProjectSettings.get_setting("application/config/name") == "Chalk Sixty-Six", "the game is called Chalk Sixty-Six on the phone")
	expect(presets.contains('package/name="Chalk Sixty-Six"'), "and so is the Android package")
	expect(presets.contains('application/bundle_identifier="%s"' % ID), "the iOS bundle id is %s" % ID)
	expect(presets.contains('package/unique_name="%s"' % ID), "the Android package is %s" % ID)
	expect(presets.count("com.streamentry.") == 2 and not presets.to_lower().contains("durak"), "no other game's id is in the presets")
	expect(version == "1.0.0", "version 1.0.0 (%s)" % version)
	expect(presets.contains('application/short_version="1.0.0"') and presets.contains('version/name="1.0.0"'), "both stores are told 1.0.0")
	expect(Main.RELEASE == 1 and presets.contains('application/version="1"') and presets.contains("version/code=1\n"), "build 1 on both stores, and in the review gate")
	expect(ProjectSettings.get_setting("display/window/size/viewport_width") == 375 and ProjectSettings.get_setting("display/window/size/viewport_height") == 600, "a 375 x 600 canvas")
	expect(ProjectSettings.get_setting("display/window/stretch/mode") == "canvas_items" and ProjectSettings.get_setting("display/window/stretch/aspect") == "expand", "that stretches by expanding")
	expect(ProjectSettings.get_setting("display/window/handheld/orientation") == 1, "portrait")
	expect(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "gl_compatibility", "the Compatibility renderer")
	expect(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "Android's back button is handled by the game")
	# Usage statistics: the kit, its autoloads in order, the store settings, and no key in the project.
	expect(project.contains('FoundryTelemetry="*res://scripts/telemetry/telemetry.gd"\nFoundryAppleNet="*res://addons/foundry_apple_net/apple_net.gd"\n'), "the statistics autoload, then Apple's own sender")
	expect(root.get_node_or_null("/root/FoundryTelemetry") != null, "the statistics autoload runs")
	expect(not FileAccess.file_exists("res://telemetry.cfg"), "no telemetry.cfg in the project")
	expect(not root.get_node("/root/FoundryTelemetry").available(), "so this build sends nothing")
	expect(presets.count('include_filter="telemetry.cfg"') == 2, "both store builds carry the settings file written at release")
	var web := presets.substr(0, presets.find("[preset.1]"))
	expect(not web.contains("telemetry.cfg"), "the web preset never does")
	expect(presets.contains("permissions/internet=true") and presets.contains("permissions/vibrate=true"), "Android may send statistics and vibrate")
	expect(presets.contains("ITSAppUsesNonExemptEncryption</key><false/>") and FileAccess.file_exists("res://addons/foundry_apple_net/foundry_apple_net.gdextension"), "the encryption answer comes with Apple's own encryption")
	for kind in ["product_interaction", "device_id", "coarse_location"]:
		for answer in ["collected=true", "linked_to_user=false", "used_for_tracking=false", "collection_purposes=1"]:
			expect(presets.contains("privacy/collected_data/%s/%s" % [kind, answer]), "privacy manifest: %s %s" % [kind, answer])
	expect(presets.contains('application/min_ios_version="15.0"'), "iOS 15 or newer")
	expect(presets.count('exclude_filter="tests/*, tools/*, art/*, icon_fg.png, icon_bg.png, icon_mono.png, docs/*"') == 2, "tests, tools, art sources and docs stay out of the store builds")
	var slate := FileAccess.get_file_as_string("res://scripts/slate.gd")
	expect(slate.contains("Telemetry.switch_in(box)") and slate.contains('"PrivacyButton"') and slate.contains('"TermsButton"'), "the settings place the statistics switch and the two legal buttons")
	var chalk := FileAccess.get_file_as_string("res://scripts/chalk.gd")
	expect(chalk.contains('PRIVACY_URL := "https://runlumi.app/games/privacy/"') and chalk.contains('TERMS_URL := "https://runlumi.app/games/terms/"'), "which open the runlumi.app pages")
	# Only the allowlisted events are ever tracked.
	var allowed: Array = ["level_start", "level_complete", "hint_used", "tutorial_complete", "feature_used"]
	var rx := RegEx.create_from_string('_track\\("([a-z_]+)"')
	for file in ["main.gd", "table.gd", "slate.gd", "rule_card.gd", "bout.gd"]:
		for m in rx.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
			expect(allowed.has(m.get_string(1)), "%s tracks only allowlisted events (%s)" % [file, m.get_string(1)])
	for file2 in DirAccess.get_files_at("res://scripts"):
		if file2.ends_with(".gd"):
			var code := FileAccess.get_file_as_string("res://scripts/" + file2)
			for api in ["HTTPRequest", "HTTPClient", "StreamPeerTCP", "WebSocketPeer", "PacketPeerUDP"]:
				expect(not code.contains(api), "%s uses no network API (%s): only the vendored statistics kit may" % [file2, api])
	# The store's own review request.
	expect(FileAccess.file_exists("res://addons/foundry_review/foundry_review.gdextension")
		and "res://addons/foundry_review/plugin.cfg" in ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray()), "the review add-on is in the build")
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	expect(main_src.count("maybe_request_review(") == 1 and main_src.contains("review.record_completion("), "the review request has one place: after a finished, saved hand")
	var profile := RegEx.create_from_string('application/provisioning_profile_uuid_release="([0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12})?"')
	expect(profile.search(presets) != null, "the App Store profile is empty (to do at release) or a real profile id")
	for file3 in ["res://icon.png", "res://icon_fg.png", "res://icon_bg.png", "res://fonts/Caveat-Variable.ttf", "res://fonts/SourceSans3-Variable.ttf",
			"res://fonts/OFL-Caveat.txt", "res://fonts/OFL-SourceSans3.txt", "res://assets/sfx/CREDITS.txt"]:
		expect(FileAccess.file_exists(file3), "%s exists" % file3)
	for lib in ["firebase", "admob", "appsflyer", "adjust", "facebook", "unityads"]:
		expect(not project.to_lower().contains(lib) and not presets.to_lower().contains(lib), "no %s in the build settings" % lib)
