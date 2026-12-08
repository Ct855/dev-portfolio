extends RefCounted

const Relics = preload("res://native/relics.gd")
const SHEETS := [preload("res://native/illustrations/relic_1.webp"), preload("res://native/illustrations/relic_2.webp")]
const CHAPTER := {
	"greed":preload("res://native/illustrations/chapter_relics/greed.webp"),
	"wrath":preload("res://native/illustrations/chapter_relics/wrath.webp"),
	"lust":preload("res://native/illustrations/chapter_relics/lust.webp"),
	"sloth":preload("res://native/illustrations/chapter_relics/sloth.webp"),
	"gluttony":preload("res://native/illustrations/chapter_relics/gluttony.webp"),
	"envy":preload("res://native/illustrations/chapter_relics/envy.webp"),
	"pride":preload("res://native/illustrations/chapter_relics/pride.webp"),
}
const CELL := 256

static var icons := {}


static func texture(id: String) -> Texture2D:
	if CHAPTER.has(id):
		return CHAPTER[id]
	if icons.has(id):
		return icons[id]
	var index := Relics.ITEMS.keys().find(id)
	if index < 0:
		return null
	var tile := index % 12
	var icon := AtlasTexture.new()
	@warning_ignore("integer_division")
	icon.atlas = SHEETS[index / 12]
	@warning_ignore("integer_division")
	icon.region = Rect2(tile % 4 * CELL, tile / 4 * CELL, CELL, CELL)
	icon.filter_clip = true
	icons[id] = icon
	return icon
