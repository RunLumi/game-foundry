extends RefCounted
## Every sentence the play screen says, as complete English sentences for I18n.t. Host is main.gd.

const I18n = preload("res://scripts/i18n.gd")
const Gallery = preload("res://scripts/gallery.gd")


static func title(h) -> String:
	return I18n.t(Gallery.PICTURES[h.index()]["title"])


static func sentence(h) -> String:
	if h.is_done():
		return I18n.t(Gallery.PICTURES[h.index()]["line"])
	if h.board.peek:
		return I18n.t("The picture on the lid. Tap Picture to go on.")
	match h.said:
		"wrong":
			return I18n.t("Not there. It is back in its drawer.")
		"nothing":
			return I18n.t("Choose a piece in the drawer first.")
		"hint":
			return I18n.t("Marked. Press Hint again to set it.")
		"hint_set":
			return I18n.t("Set. You would have found it.")
		"figure":
			return I18n.t("A figure piece. It fits nowhere else.")
		"drawer":
			return I18n.t("That drawer is empty.")
	if h.chosen >= 0:
		return I18n.t("Now tap its place, or drag it there.")
	if h.is_first() and not h.moved:
		return I18n.t("Tap a piece in the drawer, then tap its place.")
	return progress(h)


static func progress(h) -> String:
	return I18n.t("%d of %d pieces set.") % [h.board.is_set.size(), h.board.pieces.size()]
