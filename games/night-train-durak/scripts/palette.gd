extends RefCounted
## Night Train Durak: the "compartment at night" tokens (DESIGN.md, Identity). Data only.

const NIGHT := Color("#10182B")        # the window
const NIGHT_FAR := Color("#1B2742")    # hills against the sky
const NIGHT_NEAR := Color("#0A101D")   # embankment
const LAMP := Color("#F2B45A")         # lamp amber
const LAMP_DIM := Color("#5A4A33")     # a station not yet reached
const TABLE := Color("#E9DFC8")        # laminate cream
const TABLE_SHADE := Color("#D9CDB0")
const RIM := Color("#8C949C")          # metal rim
const RIM_LIGHT := Color("#C4CAD0")
const RIM_DARK := Color("#5B636B")
const LEATHER := Color("#6E2A2A")      # seat leather, oxblood
const LEATHER_DARK := Color("#4A1A1B")
const LEATHER_LIGHT := Color("#8A3A38")
const PAPER := Color("#F5EFD9")        # ticket paper
const PAPER_SHADE := Color("#E4DCC0")
const INK := Color("#1E2430")
const INK_SOFT := Color("#4A5160")
const GREEN := Color("#2E7D5B")        # signal green
const GREEN_DARK := Color("#1F5C42")
const RED := Color("#B5382E")          # signal red
const CREAM_TEXT := Color("#F7F1DF")   # text on night and leather

const CARD := Color("#FCF9F0")
const CARD_EDGE := Color("#B9B09A")
const CARD_RED := Color("#B3261E")
const CARD_BLACK := Color("#1B202B")
const CARD_GREEN := Color("#1F6E4A")   # clubs in the four-colour deck
const CARD_BLUE := Color("#1D5A9E")    # diamonds in the four-colour deck
const HC_RED := Color("#8F0A05")
const HC_BLACK := Color("#000000")
const HC_GREEN := Color("#004D26")
const HC_BLUE := Color("#00347F")
const SKIN := Color("#EBC79E")
const HAIR := Color("#3A2A22")
const TEA := Color("#B5622A")
## Coat of the court figures, by suit: clubs, diamonds, hearts, spades.
const COATS := [Color("#2F5D4A"), Color("#A9712B"), Color("#8E2F33"), Color("#2A3A5C")]
const PANELS := [Color("#EAF0E2"), Color("#F6EBD0"), Color("#F6E4DC"), Color("#E4E8F0")]

const DISPLAY_FONT := "res://fonts/Oswald-Variable.ttf"
const TEXT_FONT := "res://fonts/Commissioner-Variable.ttf"

const TRAVEL_MS := 160
const SWEEP_MS := 260
const STEP_MS := 520          # how long one computer move stays on screen before the next
const MAX_COLUMN := 460.0     # widest play column; wider screens centre it
const ROUTE_LAMPS := 7        # station lamps shown in the window
const PRIVACY_URL := "https://runlumi.app/games/privacy/"
const TERMS_URL := "https://runlumi.app/games/terms/"
