extends RefCounted

const PAPER := Color("f4e8d7")
const MUTED := Color("adab9f")
const BRASS := Color("edbb82")
const COPPER := Color("ba8151")
const TEAL := Color("8dc9b5")
const LINE := Color("4c4b43")
const BASE := Color("171a1e")
const DEEP := Color("11161a")
const PANEL := Color("21262a")
const RAISED := Color("2b3033")
const DANGER := Color("e2967c")
const HAND_CARD_SIZE := Vector2(144, 140)
const CardArt = preload("res://native/card_art.gd")
const Drag = preload("res://native/drag_button.gd")
const Cards = preload("res://native/cards.gd")


static var grain: ShaderMaterial
static var title_font: Font

static func paper_ink() -> ShaderMaterial:
	if grain == null:
		grain = ShaderMaterial.new()
		grain.shader = preload("res://native/paper.gdshader")
	return grain


static func web_font(path: String) -> FontFile:
	var font := FontFile.new()
	font.data = FileAccess.get_file_as_bytes(path)
	return font


static func box(color: Color, border: Color = Color.TRANSPARENT, radius: int = 10, padding: int = 0) -> StyleBoxFlat:
	var flat := StyleBoxFlat.new()
	flat.bg_color = color
	flat.border_color = border
	if border != Color.TRANSPARENT:
		flat.set_border_width_all(1)
	flat.set_corner_radius_all(radius)
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		flat.set_content_margin(side, padding)
	return flat


static func build_theme() -> Theme:
	var theme := Theme.new()
	if OS.has_feature("web"):
		theme.default_font = web_font("res://native/fonts/ui-sans.fontbin")
	else:
		var font := SystemFont.new()
		font.font_names = ["Microsoft YaHei UI", "Noto Sans CJK SC", "PingFang SC", "Microsoft YaHei", "Segoe UI"]
		font.font_weight = 500
		theme.default_font = font
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_color", "Button", PAPER)
	theme.set_color("font_hover_color", "Button", Color("fff1d7"))
	theme.set_color("font_pressed_color", "Button", Color("fff1d7"))
	theme.set_color("font_disabled_color", "Button", Color("92948b"))
	theme.set_color("font_focus_color", "Button", PAPER)
	theme.set_stylebox("normal", "Button", box(RAISED, LINE, 6, 8))
	theme.set_stylebox("hover", "Button", box(Color("343c3e"), COPPER, 6, 8))
	theme.set_stylebox("pressed", "Button", box(Color("3c4544"), BRASS, 6, 8))
	theme.set_stylebox("focus", "Button", box(Color.TRANSPARENT, BRASS, 6))
	theme.set_stylebox("disabled", "Button", box(Color("22272a"), Color("383e3d"), 6, 8))
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_stylebox("normal", "LineEdit", box(DEEP, LINE, 6, 10))
	theme.set_stylebox("focus", "LineEdit", box(Color.TRANSPARENT, BRASS, 6))
	var scroll := box(DEEP, LINE, 4, 4)
	var thumb := box(Color("656052"), Color("77735d"), 4, 4)
	for type: String in ["HScrollBar", "VScrollBar"]:
		theme.set_stylebox("scroll", type, scroll)
		theme.set_stylebox("grabber", type, thumb)
		theme.set_stylebox("grabber_highlight", type, box(Color("a78760"), COPPER, 4, 4))
		theme.set_stylebox("grabber_pressed", type, thumb)
	return theme


static func label(text: String, size: int = 15, color: Color = PAPER) -> Label:
	var item := Label.new()
	item.text = text
	if size >= 18:
		if title_font == null:
			if OS.has_feature("web"):
				title_font = web_font("res://native/fonts/ui-serif.fontbin")
			else:
				var heading_font := SystemFont.new()
				heading_font.font_names = ["STZhongsong", "Noto Serif CJK SC", "SimSun", "Songti SC", "Microsoft YaHei"]
				heading_font.font_weight = 700
				title_font = heading_font
		item.add_theme_font_override("font", title_font)
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


static func action(text: String, id: String, width: float = 0, prominent: bool = false) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(width, 35)
	btn.set_meta("action", id)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if prominent:
		var surface := box(Color("e8b27b"), Color("f4cb98"), 6, 8)
		surface.set_border_width(SIDE_BOTTOM, 2)
		btn.add_theme_stylebox_override("normal", surface)
		btn.add_theme_stylebox_override("hover", box(Color("f1c48e"), Color("ffddaa"), 6, 8))
		btn.add_theme_stylebox_override("pressed", box(Color("d9a36e"), BRASS, 6, 8))
		btn.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, Color("fff0ca"), 6))
		for color: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			btn.add_theme_color_override(color, Color("221d19"))
	return btn


static func quiet(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", box(Color.TRANSPARENT, Color.TRANSPARENT, 6, 8))
	btn.add_theme_color_override("font_color", MUTED)


static func rule(color: Color = LINE) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func panel(color: Color = PANEL, border: Color = LINE, radius: int = 11, padding: int = 12) -> PanelContainer:
	var holder := PanelContainer.new()
	holder.add_theme_stylebox_override("panel", box(color, border, radius, padding))
	return holder


static func hbox(gap: int = 8) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	return row


static func vbox(gap: int = 8) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	return column


static func inset(horizontal: int, vertical: int) -> MarginContainer:
	var margin := MarginContainer.new()
	for edge: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, horizontal)
	for edge: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, vertical)
	return margin


static func spacer() -> Control:
	var node := Control.new()
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func illustration(card: Dictionary, extent: Vector2) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.texture = CardArt.texture(card)
	portrait.custom_minimum_size = extent
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return portrait


static func set_card_icon(button: Button, card: Dictionary, width: int = 30) -> void:
	button.icon = CardArt.texture(card)
	button.add_theme_constant_override("icon_max_width", width)


static func fill(child: Control, parent: Control) -> void:
	parent.add_child(child)
	child.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func card(instance: Dictionary, index: int, active: bool, fused: bool, affordable: bool = true, hand: bool = true) -> Button:
	var data := Cards.data(instance)
	var product: bool = data.has("product")
	var palette: Dictionary = {
		"attack": Color("ac6141"), "defense": Color("617b8b"), "material": Color("8a7656"), "skill": Color("548a7e"),
		"ability": Color("8a6aa8")
	}
	var border: Color = COPPER if product else palette[data.kind]
	var bg := Color("d4bb95") if data.kind == "material" else Color("e8d6b6")
	if product:
		bg = Color("ecc58f")
	if active:
		bg = Color("ffe0a8")
		border = BRASS
	var item := Drag.new()
	item.custom_minimum_size = HAND_CARD_SIZE if hand else Vector2(151, 168)
	item.material = paper_ink()
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	item.add_theme_stylebox_override("normal", box(bg, border, 8))
	item.add_theme_stylebox_override("hover", box(bg.lightened(.13), BRASS, 8))
	var selected := box(bg.lightened(.16), BRASS, 8)
	selected.set_border_width_all(2)
	item.add_theme_stylebox_override("pressed", selected)
	item.set_meta("action", ("card_%d" % index) if hand else ("reward_%d" % index))
	item.tooltip_text = "%s · %d 精力\n%s" % [data.name, data.cost, Cards.describe(data, fused)]
	if hand and not product and not instance.get("temporary", false):
		item.payload = {"hand": instance.uid}
		item.ghost_text = data.name
		item.ghost_panel = box(bg, BRASS, 5, 4)
	var padding := 5 if hand else 6
	var insets := inset(padding, padding)
	fill(insets, item)
	var inner := vbox(2 if hand else 3)
	insets.add_child(inner)
	var portrait := illustration(data, Vector2(0, 51 if hand else 76))
	inner.add_child(portrait)
	var over := hbox()
	fill(over, portrait)
	var coin := label("材" if data.kind == "material" else str(data.cost), 16, BRASS if affordable else DANGER)
	coin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coin.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	coin.custom_minimum_size = Vector2(25, 24)
	coin.add_theme_stylebox_override("normal", box(Color("151a1bdd"), border, 5, 1))
	coin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	over.add_child(coin)
	over.add_child(spacer())
	if hand:
		var hotkey := label(str((index + 1) % 10), 11, MUTED)
		hotkey.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		hotkey.add_theme_stylebox_override("normal", box(Color("151a1bdd"), LINE, 4, 3))
		over.add_child(hotkey)
	var name_label := label(data.name, 16 if hand else 17, Color("231f20"))
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	inner.add_child(name_label)
	var desc := label(Cards.describe(data, fused), 12 if hand else 13, Color("362f30"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.max_lines_visible = 2
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	inner.add_child(desc)
	var tags: String = "本回合复制品" if instance.get("temporary", false) else ("一次性造物" if product else (
		"贡献 %d" % Cards.contribution(data) if hand and data.kind != "ability" else Cards.TYPES[data.kind]))
	if instance.get("borrowed", false):
		tags = "仅限本场"
	if not data.tags.is_empty():
		tags += "  /  " + "  ".join(data.tags)
	inner.add_child(label(tags, 11, Color("584531")))
	ignore_mouse(insets)
	return item


static func ignore_mouse(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Node in node.get_children():
		if child is Control:
			ignore_mouse(child)


static func clear(parent: Node) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
