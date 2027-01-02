extends "res://tests/base.gd"
## What goes into the store builds.

const Main = preload("res://scripts/main.gd")


func run() -> void:
    var presets := ConfigFile.new()
    expect(presets.load("res://export_presets.cfg") == OK, "export_presets.cfg loads")
    expect(str(ProjectSettings.get_setting("application/config/version")) == "1.1.0", "project version 1.1.0")
    expect(Main.RELEASE == 10, "release number 10")
    var found: Array = []
    for i in range(8):
        var section: String = "preset.%d" % i
        if not presets.has_section(section):
            continue
        var platform: String = presets.get_value(section, "platform")
        if platform not in ["iOS", "Android"]:
            continue
        found.append(platform)
        var options: String = section + ".options"
        if platform == "iOS":
            expect(presets.get_value(options, "application/short_version") == "1.1.0", "iOS version 1.1.0")
            expect(str(presets.get_value(options, "application/version")) == "10", "iOS build 10")
        else:
            expect(presets.get_value(options, "version/name") == "1.1.0", "Android version 1.1.0")
            expect(int(presets.get_value(options, "version/code")) == 10, "Android code 10")
        var excluded: PackedStringArray = str(presets.get_value(section, "exclude_filter", "")).split(",", false)
        for i_ in range(excluded.size()):
            excluded[i_] = excluded[i_].strip_edges()
        for folder in ["tests", "tools", "dev", "docs"]:
            expect(excluded.has(folder + "/*"), "%s excludes %s/*" % [platform, folder])
        expect(presets.get_value(section, "export_filter") == "all_resources", platform + " exports all resources")
        for pattern in excluded:
            expect(not "art/full/00.webp".match(pattern) and not "art/small/00.webp".match(pattern) and not "art/grain.png".match(pattern),
                "%s keeps the art (%s)" % [platform, pattern])
    expect(found.size() == 2, "an iOS and an Android preset")
    var whole: String = FileAccess.get_file_as_string("res://export_presets.cfg")
    expect(not whole.contains("AD_ID"), "no advertising id permission")
    finish("release config")
