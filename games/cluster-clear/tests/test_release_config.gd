extends "res://tests/harness.gd"
## What a store build is made from: names, identifiers, versions, the privacy switches and the
## files that must not ship.


func run() -> void:
	label = "release_config"
	expect(ProjectSettings.get_setting("application/config/name") == "Cluster Clear", "the name")
	expect(ProjectSettings.get_setting("application/config/version") == "1.0.0", "the version")
	expect(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "back is handled")
	var presets := ConfigFile.new()
	expect(presets.load("res://export_presets.cfg") == OK, "export presets read")
	var found := {}
	for section in presets.get_sections():
		if section.ends_with(".options") or not presets.has_section_key(section, "name"):
			continue
		var name: String = presets.get_value(section, "name")
		var options := section + ".options"
		found[name] = true
		if name == "iOS":
			expect(presets.get_value(options, "application/bundle_identifier") == "com.streamentry.clusterclear", "bundle id")
			expect(presets.get_value(options, "application/short_version") == "1.0.0", "iOS version")
			expect(String(presets.get_value(options, "application/version")) == "1", "iOS build")
		if name == "Android":
			expect(presets.get_value(options, "package/unique_name") == "com.streamentry.clusterclear", "package id")
			expect(int(presets.get_value(options, "version/code")) == 1, "version code")
			expect(presets.get_value(options, "version/name") == "1.0.0", "version name")
		if name in ["iOS", "Android"]:
			var left_out: String = presets.get_value(section, "exclude_filter")
			for part in ["tests/*", "tools/*", "docs/*"]:
				expect(left_out.contains(part), "%s leaves out %s" % [name, part])
			expect(String(presets.get_value(section, "include_filter")).contains("telemetry.cfg"), "%s can hold the release config" % name)
	expect(found.has("iOS") and found.has("Android"), "both phone presets")
	expect(not FileAccess.file_exists("res://telemetry.cfg"), "no key is in the source")
	var store: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://docs/store/en-US.json"))
	expect(store is Dictionary, "the store text reads")
	expect(String(store["apple"]["name"]).length() <= 30 and String(store["apple"]["subtitle"]).length() <= 30, "name and subtitle fit")
	expect(String(store["apple"]["keywords"]).to_utf8_buffer().size() <= 100, "keywords fit")
	expect(String(store["google_play"]["short_description"]).length() <= 80, "short description fits")
	var files := DirAccess.get_files_at("res://docs/store/i18n")
	expect(files.size() == 36, "36 store languages (%d)" % files.size())
	for file in files:
		var t: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://docs/store/i18n/" + file))
		expect(t is Dictionary, "%s reads" % file)
		if not t is Dictionary:
			continue
		expect(not file.begins_with("vi"), "no Vietnamese")
		expect(String(t["subtitle"]).length() <= 30, "%s subtitle %d" % [file, String(t["subtitle"]).length()])
		expect(String(t["keywords"]).to_utf8_buffer().size() <= 100, "%s keywords" % file)
		expect(String(t["short_description"]).length() <= 80, "%s short %d" % [file, String(t["short_description"]).length()])
		expect(String(t["description"]).length() <= 4000, "%s description" % file)
		expect(String(t["promotional_text"]).length() <= 170, "%s promotional %d" % [file, String(t["promotional_text"]).length()])
