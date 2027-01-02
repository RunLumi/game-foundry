extends SceneTree
## What a store build of this version must carry, read from the project and export settings:
## the name and ids, version 1.0.0 build 1, the wiring of the usage statistics (and that no
## telemetry.cfg is in the project), the privacy answers and the review add-on.
## Prints checks=N failures=M.
const Main = preload("res://scripts/main.gd")
const ID := "com.streamentry.nighttraindurak"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(30.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _done() -> void:
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


func _run() -> void:
	# A Windows checkout may hold these two files with CRLF line ends.
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg").replace("\r\n", "\n")
	var project := FileAccess.get_file_as_string("res://project.godot").replace("\r\n", "\n")
	var version: String = ProjectSettings.get_setting("application/config/version")
	expect(ProjectSettings.get_setting("application/config/name") == "Night Train Durak", "the game is called Night Train Durak")
	expect(presets.contains('package/name="Night Train Durak"'), "and so is the Android package")
	expect(presets.contains('application/bundle_identifier="%s"' % ID), "the iOS bundle id is %s" % ID)
	expect(presets.contains('package/unique_name="%s"' % ID), "the Android package is %s" % ID)
	expect(presets.count("com.streamentry.") == 2 and not presets.to_lower().contains("rooftop"), "no other game's id is in the presets")
	expect(version == "1.0.0", "version 1.0.0 (%s)" % version)
	expect(presets.contains('application/short_version="1.0.0"') and presets.contains('version/name="1.0.0"'), "both stores are told 1.0.0")
	expect(Main.RELEASE == 1 and presets.contains('application/version="1"') and presets.contains("version/code=1\n"), "build 1 on both stores, and in the review gate")
	expect(ProjectSettings.get_setting("display/window/size/viewport_width") == 375 and ProjectSettings.get_setting("display/window/size/viewport_height") == 600, "a 375 x 600 canvas")
	expect(ProjectSettings.get_setting("display/window/stretch/mode") == "canvas_items" and ProjectSettings.get_setting("display/window/stretch/aspect") == "expand", "that stretches by expanding")
	expect(ProjectSettings.get_setting("display/window/handheld/orientation") == 1, "portrait")
	expect(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "gl_compatibility", "the Compatibility renderer")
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
	var ticket := FileAccess.get_file_as_string("res://scripts/ticket_page.gd")
	expect(ticket.contains("Feedback.attach_toggles(") and ticket.contains("DisplayHighContrastToggle") and ticket.contains("Telemetry.switch_after("), "the Ticket places the statistics switch after High contrast")
	expect(ticket.contains('"PrivacyButton"') and FileAccess.get_file_as_string("res://scripts/palette.gd").contains("https://runlumi.app/games/privacy/"), "and its own Privacy policy button")
	# The store's own review request.
	expect(FileAccess.file_exists("res://addons/foundry_review/foundry_review.gdextension")
		and "res://addons/foundry_review/plugin.cfg" in ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray()), "the review add-on is in the build")
	var profile := RegEx.create_from_string('application/provisioning_profile_uuid_release="([0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12})?"')
	expect(profile.search(presets) != null, "the App Store profile is empty (to do at release) or a real profile id")
	for file in ["res://icon.png", "res://icon_fg.png", "res://icon_bg.png"]:
		expect(FileAccess.file_exists(file), "%s exists" % file)
	for lib in ["firebase", "admob", "appsflyer", "adjust", "facebook", "unityads"]:
		expect(not project.to_lower().contains(lib) and not presets.to_lower().contains(lib), "no %s in the build settings" % lib)
	_done()
