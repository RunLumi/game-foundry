extends RefCounted
## Good Eye's colours: the world of its icon. Cream page, near-black navy ink, and one strong
## cut paper at a time. Each chapter of ten boards has its own paper, thread and lighter
## second piece. Contrast is checked in tests/test_papers.gd.

const PAGE := Color("#FAF1E4")
const PAGE_ALT := Color("#F0E4D0")
const INK := Color("#17203A")
const MUTED := Color("#535A6E")
const COBALT := Color("#0A33F0")
const COBALT_DEEP := Color("#0626B8")
const WHITE := Color("#FFFFFF")
const LINE := Color("#17203A38")
const SHADE := Color("#17203A80")
const CLEAR := Color(0, 0, 0, 0)

## paper: the uncut shape and the larger name in the map; thread: the cut across it;
## light: the second piece after a cut; slice: the missing slice where the thread is too pale.
const PAPERS := [
	{"paper": Color("#0A33F0"), "thread": Color("#FF806C"), "light": Color("#8FA9FF"), "slice": Color("#FF5A44")},
	{"paper": Color("#0B6B50"), "thread": Color("#FFC94A"), "light": Color("#86CDB2")},
	{"paper": Color("#7A1F6B"), "thread": Color("#FFB08A"), "light": Color("#DDA0D2")},
	{"paper": Color("#A32A1C"), "thread": Color("#FFD98A"), "light": Color("#F2A596")},
	{"paper": Color("#1D2A55"), "thread": Color("#FFC94A"), "light": Color("#9DB0DC")},
]


## The papers of a chapter, counted from zero.
static func paper_of(chapter: int) -> Dictionary:
	return PAPERS[posmod(chapter, PAPERS.size())]
