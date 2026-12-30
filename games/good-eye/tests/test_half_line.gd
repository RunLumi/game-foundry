extends SceneTree

const Geometry = preload("res://scripts/split_geometry.gd")
const Factory = preload("res://scripts/shape_factory.gd")

var checks := 0
var failures := 0

func expect(ok: bool, description: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + description)

## Offsets of the shape's extreme points along the normal of this angle.
func projection_range(shape: PackedVector2Array, angle: float) -> Vector2:
    var radians: float = deg_to_rad(angle)
    var normal := Vector2(-sin(radians), cos(radians))
    var low: float = INF
    var high: float = -INF
    for point in shape:
        low = minf(low, point.dot(normal))
        high = maxf(high, point.dot(normal))
    return Vector2(low, high)

func _initialize() -> void:
    for index in range(Factory.COUNT):
        var shape: PackedVector2Array = Factory.make_level(index)
        for k in range(18):
            var angle: float = -90.0 + 10.0 * float(k)
            var offset: float = Geometry.half_offset(shape, angle)
            var result: Dictionary = Geometry.evaluate(shape, angle, offset)
            expect(result.get("valid", false) and absf(float(result.get("percent_a", 0.0)) - 50.0) <= 0.01,
                "half line splits in half: level %d at %d" % [index, int(angle)])

        var rng := RandomNumberGenerator.new()
        rng.seed = 1000 + index
        var found := 0
        var attempts := 0
        while found < 5 and attempts < 400:
            attempts += 1
            var angle: float = rng.randf_range(-90.0, 80.0)
            var span: Vector2 = projection_range(shape, angle)
            var offset: float = rng.randf_range(span.x, span.y)
            var result: Dictionary = Geometry.evaluate(shape, angle, offset)
            if not result.get("valid", false):
                continue
            found += 1
            var slice: PackedVector2Array = Geometry.missing_slice(shape, angle, offset)
            var percent: float = 100.0 * Geometry.area(slice) / Geometry.area(shape)
            expect(absf(percent - float(result["error"])) <= 0.02,
                "slice matches error: level %d, angle %.2f" % [index, angle])
        expect(found == 5, "found 5 valid random cuts on level %d" % index)

    var cases: Array = [
        [-90.0, ["right", "left"]],
        [-46.0, ["right", "left"]],
        [-44.0, ["lower", "upper"]],
        [0.0, ["lower", "upper"]],
        [44.0, ["lower", "upper"]],
        [46.0, ["left", "right"]],
        [80.0, ["left", "right"]],
    ]
    for case in cases:
        var names: Array[String] = Geometry.side_names(case[0])
        var wanted: Array = case[1]
        expect(names.size() == 2 and names[0] == wanted[0] and names[1] == wanted[1],
            "side names at %s" % str(case[0]))

    var empty_slice: PackedVector2Array = Geometry.missing_slice(Factory.make_level(0), 0.0,
        Geometry.half_offset(Factory.make_level(0), 0.0))
    expect(empty_slice.is_empty(), "no slice when the line is the half line")
    expect(Geometry.missing_slice(PackedVector2Array(), 0.0, 0.0).is_empty(), "no slice for empty shape")

    print("half line: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
