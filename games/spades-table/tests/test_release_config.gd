extends SceneTree
## What a store build of this version must carry, checked against the export settings and the
## project window (the base window is 375x640, as the table layout was fitted there).

const Main = preload("res://scripts/main.gd")
const VERSION := "1.1.0"
const BUILD := 4
const BUNDLE := "com.streamentry.spadestable"
const BASE_W := 375
const BASE_H := 640
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("FAIL: " + label)
		failures += 1


func _initialize() -> void:
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	var version: String = ProjectSettings.get_setting("application/config/version")
	check(version == VERSION, "the project is version %s (%s)" % [VERSION, version])
	check(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == BASE_W and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == BASE_H, "the base window is %dx%d" % [BASE_W, BASE_H])
	check(Main.RELEASE == BUILD, "RELEASE is build %d" % BUILD)
	check(presets.contains("version/code=%d\n" % BUILD), "build %d is the Android version code" % BUILD)
	check(presets.contains('application/version="%d"' % BUILD), "build %d is the iOS build number" % BUILD)
	check(presets.contains('version/name="%s"' % VERSION) and presets.contains('application/short_version="%s"' % VERSION),
		"statistics report the store version %s on both platforms" % VERSION)
	check(presets.contains('application/bundle_identifier="%s"' % BUNDLE) and presets.contains('package/unique_name="%s"' % BUNDLE),
		"both stores use the bundle id %s" % BUNDLE)
	check(presets.contains("ITSAppUsesNonExemptEncryption</key><false/>") and FileAccess.file_exists("res://addons/foundry_apple_net/foundry_apple_net.gdextension"),
		"the encryption answer comes with Apple's own encryption")
	for kind in ["product_interaction", "device_id"]:
		for answer in ["collected=true", "linked_to_user=false", "used_for_tracking=false", "collection_purposes=1"]:
			check(presets.contains("privacy/collected_data/%s/%s" % [kind, answer]),
				"the privacy manifest declares the usage statistics: %s %s" % [kind, answer])
	check(presets.contains('application/min_ios_version="15.0"'), "the minimum iOS fits the Apple network add-on")
	var profile := RegEx.create_from_string('application/provisioning_profile_uuid_release="[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}"')
	check(profile.search(presets) != null, "the iOS build names its App Store profile")
	check(presets.contains("permissions/internet=true"), "Android may send the usage statistics")
	check(presets.contains("permissions/vibrate=true"), "Android may play the haptics the game asks for")
	check(presets.count('include_filter="telemetry.cfg"') == 2, "both store builds carry the statistics settings")
	print("test_release_config failures = ", failures)
	quit(1 if failures else 0)
