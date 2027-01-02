extends RefCounted
## Longer texts and the small lists that pages and the page of the walk share. Keys are the English
## text; i18n/ui holds the other languages.

const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/slowstep_rules.gd")


static func prompts() -> Array:
    return [
        I18n.t("Notice something blue."), I18n.t("Feel your heel touch down."),
        I18n.t("Hear the farthest sound."), I18n.t("Let your shoulders drop."),
        I18n.t("Notice the air on your skin."), I18n.t("Look ahead, not down."),
        I18n.t("Feel the ground take your weight."), I18n.t("Count nothing. Just walk."),
        I18n.t("Notice one thing that moves."), I18n.t("Let your breath find its own pace."),
    ]


static func why(reason: String) -> String:
    match reason:
        "fast":
            return I18n.t("A little quick: the ink ran.")
        "uneven":
            return I18n.t("An uneven step: the ink ran.")
        "late":
            return I18n.t("A long pause: pale ink.")
    return ""


static func marks(state: Dictionary) -> String:
    return I18n.t("Clear %d · Pale %d · Blots %d") % [Rules.count(state, "clean"), Rules.count(state, "loose"),
        Rules.count(state, "smudge") + (state["extra_blots"] as Array).size()]


static func pace(key: String) -> String:
    match key:
        "walking":
            return I18n.t("Everyday")
        "slow":
            return I18n.t("Very slow")
    return I18n.t("Slow")
