extends "res://tests/base.gd"
## WCAG 2.x contrast of every text and ground pair: 4.5 to 1, and 7 to 1 for High contrast.

const Palette = preload("res://scripts/palette.gd")


static func _lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)


static func ratio(a: Color, b: Color) -> float:
    var la: float = 0.2126 * _lin(a.r) + 0.7152 * _lin(a.g) + 0.0722 * _lin(a.b)
    var lb: float = 0.2126 * _lin(b.r) + 0.7152 * _lin(b.g) + 0.0722 * _lin(b.b)
    return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func run() -> void:
    expect(absf(ratio(Color.BLACK, Color.WHITE) - 21.0) < 0.01, "black on white is 21:1")
    expect(Palette.TEXT_PAIRS.size() >= 4 and Palette.HC_TEXT_PAIRS.size() >= 3, "pairs are listed")
    for pair in Palette.TEXT_PAIRS:
        expect(ratio(pair[0], pair[1]) >= 4.5, "%s %.2f:1 >= 4.5:1" % [pair[2], ratio(pair[0], pair[1])])
    for pair in Palette.HC_TEXT_PAIRS:
        expect(ratio(pair[0], pair[1]) >= 7.0, "%s %.2f:1 >= 7:1" % [pair[2], ratio(pair[0], pair[1])])
    finish("contrast")
