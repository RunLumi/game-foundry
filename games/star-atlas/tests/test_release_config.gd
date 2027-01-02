extends SceneTree
## What a store build of this version must carry, checked against the export settings.

var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("FAIL: " + label)
		failures += 1


func _initialize() -> void:
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	var version: String = ProjectSettings.get_setting("application/config/version")
	check(presets.contains('version/name="%s"' % version) and presets.contains('application/short_version="%s"' % version),
		"statistics report the store version on both platforms")
	check(presets.contains("ITSAppUsesNonExemptEncryption</key><false/>") and FileAccess.file_exists("res://addons/foundry_apple_net/foundry_apple_net.gdextension"),
		"the encryption answer comes with Apple's own encryption")
	for kind in ["product_interaction", "device_id", "coarse_location"]:
		for answer in ["collected=true", "linked_to_user=false", "used_for_tracking=false", "collection_purposes=1"]:
			check(presets.contains("privacy/collected_data/%s/%s" % [kind, answer]),
				"the privacy manifest declares the usage statistics: %s %s" % [kind, answer])
	check(presets.contains('application/min_ios_version="15.0"'), "the minimum iOS fits the Apple network add-on")
	var profile := RegEx.create_from_string('application/provisioning_profile_uuid_release="[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}"')
	check(profile.search(presets) != null, "the iOS build names its App Store profile")
	check(presets.contains("permissions/internet=true"), "Android may send the usage statistics")
	check(presets.count('include_filter="telemetry.cfg"') == 2, "both store builds carry the statistics settings")
	# Both stores show the same queen on a blue square.
	check(presets.contains('launcher_icons/main_192x192="res://icon_android.png"'), "Android has its own icon")
	check(presets.count("icon_android.png, icon_mono.png, ") == 2, "the icon picture itself is not packed with the game")
	var shown := Image.load_from_file(ProjectSettings.globalize_path("res://icon_android.png"))
	check(shown != null and shown.get_size() == Vector2i(192, 192), "the Android icon is 192 pixels wide")
	var layer := Image.load_from_file(ProjectSettings.globalize_path("res://icon_bg.png"))
	check(layer != null and layer.get_size() == Vector2i(432, 432), "the adaptive layer is 432 pixels wide")
	check(presets.contains('launcher_icons/adaptive_monochrome_432x432="res://icon_mono.png"'),
		"themed icons show our crown, not the robot of the engine")
	var mono := Image.load_from_file(ProjectSettings.globalize_path("res://icon_mono.png"))
	check(mono != null and mono.get_size() == Vector2i(432, 432) and mono.get_pixel(0, 0).a == 0.0 and mono.get_pixel(216, 240).a == 1.0,
		"the themed icon is a shape on nothing")
	var phone := Image.load_from_file(ProjectSettings.globalize_path("res://icon.png"))
	check(phone != null and phone.get_size() == Vector2i(1024, 1024) and phone.detect_alpha() == Image.ALPHA_NONE,
		"the iPhone icon is 1024 pixels wide and has no holes")
	if phone != null:
		var blue_phone := phone.get_pixel(213, 256)
		check(blue_phone.b > 0.6 and blue_phone.b > blue_phone.r + 0.3, "the iPhone shows the queen on the blue square too")
	if shown != null and layer != null:
		var blue_icon := shown.get_pixel(40, 48)
		var blue_layer := layer.get_pixel(132, 144)
		for colour: Color in [blue_icon, blue_layer]:
			check(colour.b > 0.6 and colour.b > colour.r + 0.3, "the queen lies on the blue square in both icons")
	print("test_release_config failures = ", failures)
	quit(1 if failures else 0)
