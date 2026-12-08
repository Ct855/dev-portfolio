extends Control

signal start_requested
signal custom_requested
signal resume_requested
signal gallery_requested
signal back_requested
signal sound_requested
signal music_requested
signal quit_requested
signal ui_clicked

const UI = preload("res://native/interface.gd")
const Cards = preload("res://native/cards.gd")
const Library = preload("res://native/card_library.gd")
const Idle = preload("res://native/idle_motion.gd")
const HALL = preload("res://native/illustrations/bell_foundry.webp")
const HERO = preload("res://native/illustrations/hero.webp")
const TAB_LABELS := {"cards": "卡牌", "monsters": "怪物", "relics": "宝物"}
const TAB_GROUPS := {
	"cards": Library.GROUPS,
	"monsters": ["全部", "普通", "精英", "首领"],
	"relics": ["全部", "普通", "罕见", "稀有", "传说", "章节"],
}
const TAB_HINTS := {"cards": "搜索已解锁牌名", "monsters": "搜索已解锁怪物", "relics": "搜索已解锁宝物"}

var page := ""
var sound_button: Button
var music_button: Button
var gallery_items: Array = []
var tabs: Dictionary = {}
var tab := "cards"
var tab_buttons: Dictionary = {}
var grid: GridContainer
var scroll: ScrollContainer
var detail: VBoxContainer
var group: OptionButton
var search: LineEdit
var unlocked: CheckButton
var count: Label
var focused_key := ""
var thumbnails: Dictionary = {}
var menu_artisan: TextureRect
var menu_phase := .55


func make_button(title: String, id: String, on_press: Callable, width: int = 0, emphasized: bool = false) -> Button:
	var control := UI.action(title, id, width, emphasized)
	control.pressed.connect(func() -> void: ui_clicked.emit())
	control.pressed.connect(on_press)
	return control


func _process(delta: float) -> void:
	if page == "menu" and is_visible_in_tree():
		var profile: Dictionary = Idle.PROFILES.hero
		menu_phase = fposmod(menu_phase + delta * TAU / profile.period, TAU)
		menu_artisan.rotation = Idle.sway_angle(profile, menu_phase)


func align_menu_pivot(artisan: TextureRect) -> void:
	var texture_size := HERO.get_size()
	var fit := minf(artisan.size.x / texture_size.x, artisan.size.y / texture_size.y)
	var drawn_size := texture_size * fit
	var support_foot: Vector2 = Idle.PROFILES.hero.pivot
	artisan.pivot_offset = (artisan.size - drawn_size) * .5 + drawn_size * support_foot


func background(is_menu: bool) -> void:
	var image := TextureRect.new()
	image.texture = HALL
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.modulate = Color("ccb8a2") if is_menu else Color("746957")
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.fill(image, self)
	var shade := Gradient.new()
	shade.offsets = PackedFloat32Array([0, .39, .73, 1])
	shade.colors = PackedColorArray([Color("0c1118ff"), Color("14191efc"), Color("161a1f59"), Color("11161a6b")]) if is_menu else (
		PackedColorArray([Color("11161aff"), Color("171a1feb"), Color("181b1fe3"), Color("1c1a1fda")]))
	var texture := GradientTexture2D.new()
	texture.gradient = shade
	texture.fill_to = Vector2(1, .12)
	var overlay := TextureRect.new()
	overlay.texture = texture
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.fill(overlay, self)


func menu(can_resume: bool, checkpoint: String, sound: bool, music_enabled: bool) -> void:
	page = "menu"
	UI.clear(self)
	background(true)
	var artisan := TextureRect.new()
	artisan.texture = HERO
	artisan.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artisan.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	artisan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_artisan = artisan
	artisan.resized.connect(align_menu_pivot.bind(artisan))
	add_child(artisan)
	artisan.anchor_left = .45
	artisan.anchor_right = .95
	artisan.anchor_top = .10
	artisan.anchor_bottom = .92
	align_menu_pivot(artisan)
	var left := UI.vbox(13)
	add_child(left)
	left.anchor_left = .09
	left.anchor_right = .376
	left.anchor_top = .16
	left.add_child(UI.label(ProjectSettings.get_setting("application/config/name"), 67))
	left.add_child(UI.label("余烬工坊", 29, UI.BRASS))
	var rule := UI.rule(Color("a47954"))
	rule.custom_minimum_size.x = 96
	rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(rule)
	var actions := UI.vbox(8)
	left.add_child(actions)
	var resume := make_button("继续攀登  →", "resume_run", func() -> void: resume_requested.emit(), 284, can_resume)
	resume.custom_minimum_size.y = 52
	resume.disabled = not can_resume
	var start := make_button("开始新局" if can_resume else "开始新局  →", "start_run", func() -> void: start_requested.emit(), 284, not can_resume)
	start.custom_minimum_size.y = 52 if not can_resume else 43
	if can_resume:
		actions.add_child(resume)
		actions.add_child(UI.label(checkpoint, 14, UI.MUTED))
	actions.add_child(start)
	var custom := make_button("自定义游戏", "custom_run", func() -> void: custom_requested.emit(), 284)
	custom.custom_minimum_size.y = 43
	actions.add_child(custom)
	if not can_resume:
		actions.add_child(resume)
	var catalog := make_button("图鉴", "open_gallery", func() -> void: gallery_requested.emit(), 284)
	catalog.custom_minimum_size.y = 43
	actions.add_child(catalog)
	var controls := UI.hbox(8)
	left.add_child(controls)
	sound_button = make_button("音效", "front_sound", func() -> void: sound_requested.emit(), 85)
	UI.quiet(sound_button)
	controls.add_child(sound_button)
	music_button = make_button("音乐", "front_music", func() -> void: music_requested.emit(), 85)
	UI.quiet(music_button)
	controls.add_child(music_button)
	set_audio(sound, music_enabled)
	var exit := make_button("退出游戏", "quit_game", func() -> void: quit_requested.emit(), 83)
	UI.quiet(exit)
	controls.add_child(exit)
	(resume if can_resume else start).grab_focus.call_deferred()


func set_audio(sound: bool, music_enabled: bool) -> void:
	if page == "menu" and is_instance_valid(sound_button) and is_instance_valid(music_button):
		sound_button.text = "音效 开" if sound else "音效 关"
		music_button.text = "音乐 开" if music_enabled else "音乐 关"


func gallery(cards: Array, monsters: Array, relics: Array) -> void:
	page = "gallery"
	focused_key = ""
	tabs = {"cards": cards, "monsters": monsters, "relics": relics}
	tab_buttons.clear()
	UI.clear(self)
	background(false)
	var margin := UI.inset(26, 24)
	UI.fill(margin, self)
	var screen := UI.vbox(12)
	margin.add_child(screen)
	var top := UI.hbox(17)
	screen.add_child(top)
	var back := make_button("← 返回", "gallery_back", func() -> void: back_requested.emit(), 94)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(back)
	top.add_child(UI.label("图鉴", 35))
	for key: String in ["cards", "monsters", "relics"]:
		var tab_button := make_button(TAB_LABELS[key], "gallery_tab_" + key, switch_tab.bind(key), 86)
		tab_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tab_button.toggle_mode = true
		tab_buttons[key] = tab_button
		top.add_child(tab_button)
	top.add_child(UI.spacer())
	count = UI.label("", 15, UI.BRASS)
	top.add_child(count)
	var filter_panel := UI.panel(UI.PANEL, UI.LINE, 7, 8)
	screen.add_child(filter_panel)
	var filters := UI.hbox(12)
	filter_panel.add_child(filters)
	group = OptionButton.new()
	group.custom_minimum_size = Vector2(146, 34)
	filters.add_child(group)
	search = LineEdit.new()
	search.placeholder_text = "搜索已解锁牌名"
	search.custom_minimum_size.x = 270
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.clear_button_enabled = true
	filters.add_child(search)
	unlocked = CheckButton.new()
	unlocked.text = "只看已解锁"
	unlocked.button_pressed = true
	filters.add_child(unlocked)
	var body := UI.hbox(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	screen.add_child(body)
	var shelf := UI.panel(Color("191e21f5"), UI.LINE, 8, 12)
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(shelf)
	var list := UI.vbox(6)
	shelf.add_child(list)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(scroll)
	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 9)
	scroll.add_child(grid)
	var info := UI.panel(Color("28231ff5"), Color("896c50"), 8, 16)
	info.custom_minimum_size.x = 302
	body.add_child(info)
	detail = UI.vbox(9)
	info.add_child(detail)
	scroll.resized.connect(reflow_grid)
	group.item_selected.connect(func(_index: int) -> void: refresh_gallery())
	search.text_changed.connect(func(_text: String) -> void: refresh_gallery())
	unlocked.toggled.connect(func(_only: bool) -> void: refresh_gallery())
	switch_tab("cards")
	back.grab_focus.call_deferred()


func switch_tab(key: String) -> void:
	tab = key
	focused_key = ""
	gallery_items = tabs.get(key, [])
	for other: String in tab_buttons:
		tab_buttons[other].set_pressed_no_signal(other == key)
	group.clear()
	for label: String in TAB_GROUPS[key]:
		group.add_item(label)
	group.select(0)
	search.placeholder_text = TAB_HINTS[key]
	refresh_gallery()


func reflow_grid() -> void:
	var scroll_width := scroll.get_v_scroll_bar().get_combined_minimum_size().x
	grid.columns = maxi(1, floori((scroll.size.x - scroll_width + 9.0) / 160.0))


func refresh_gallery() -> void:
	UI.clear(grid)
	thumbnails.clear()
	reflow_grid()
	scroll.scroll_vertical = 0
	var found := 0
	var known := 0
	var first: Dictionary = {}
	var selected: Dictionary = {}
	var category: String = group.get_item_text(maxi(0, group.selected))
	var keyword := search.text.strip_edges()
	for entry: Dictionary in gallery_items:
		if entry.unlocked:
			known += 1
		if (category != "全部" and category != entry.group) or (unlocked.button_pressed and not entry.unlocked):
			continue
		if not keyword.is_empty() and (not entry.unlocked or not entry.name.contains(keyword)):
			continue
		found += 1
		if first.is_empty():
			first = entry
		if entry.key == focused_key:
			selected = entry
		var thumb: Button
		if entry.unlocked:
			thumb = entry_thumb(entry)
			thumb.pressed.connect(show_entry.bind(entry))
		else:
			thumb = make_button("%s\n未解锁" % entry.group, "locked_card", show_entry.bind(entry), 151)
			thumb.custom_minimum_size.y = 168
			thumb.modulate = Color("ad9f9b")
		thumb.set_meta("action", "library_" + entry.key)
		thumb.toggle_mode = true
		thumbnails[entry.key] = thumb
		grid.add_child(thumb)
	count.text = "已解锁 %d / %d　·　显示 %d" % [known, gallery_items.size(), found]
	if not selected.is_empty():
		show_entry(selected)
	elif not first.is_empty():
		show_entry(first)
	else:
		UI.clear(detail)
		detail.add_child(UI.label("暂无内容", 22))
		detail.add_child(UI.label("调整筛选条件查看图鉴", 14, UI.MUTED))


func entry_thumb(entry: Dictionary) -> Button:
	if tab == "cards":
		return UI.card(entry.instance, 0, false, false, true, false)
	var thumb := UI.action("", "library_" + entry.key, 151)
	thumb.custom_minimum_size = Vector2(151, 168)
	var insets := UI.inset(8, 8)
	UI.fill(insets, thumb)
	var column := UI.vbox(4)
	insets.add_child(column)
	column.add_child(picture(entry.texture, true))
	var title := UI.label(entry.name, 15, entry.get("accent", UI.PAPER))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(title)
	UI.ignore_mouse(insets)
	return thumb


func picture(texture: Texture2D, expand: bool = false) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.custom_minimum_size = Vector2(0, 96) if expand else Vector2(244, 190)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL if expand else Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art


func show_entry(entry: Dictionary) -> void:
	if thumbnails.has(focused_key):
		thumbnails[focused_key].set_pressed_no_signal(false)
	focused_key = entry.key
	thumbnails[focused_key].set_pressed_no_signal(true)
	UI.clear(detail)
	detail.add_child(UI.label(entry.group, 15, UI.BRASS))
	if not entry.unlocked:
		detail.add_child(UI.label("未解锁", 31))
		wrapped(detail, locked_hint(entry))
		return
	match tab:
		"monsters":
			detail.add_child(picture(entry.texture))
			detail.add_child(UI.label(entry.name, 30))
			detail.add_child(UI.label("生命 %d" % entry.hp, 15, UI.TEAL))
			wrapped(detail, entry.hint)
			if not entry.moves.is_empty():
				detail.add_child(UI.label("行动循环", 16, UI.BRASS))
				for move: String in entry.moves:
					wrapped(detail, move)
			if not entry.phase_moves.is_empty():
				detail.add_child(UI.label(entry.phase_label, 16, UI.BRASS))
				for move: String in entry.phase_moves:
					wrapped(detail, move)
		"relics":
			detail.add_child(picture(entry.texture))
			detail.add_child(UI.label(entry.name, 30, entry.get("accent", UI.PAPER)))
			detail.add_child(UI.label(entry.tier, 15, UI.TEAL))
			wrapped(detail, entry.text)
		_:
			detail.add_child(UI.illustration(entry.card, Vector2(244, 227)))
			detail.add_child(UI.label(entry.card.name, 30))
			var role: String = Cards.TYPES[entry.card.kind]
			if entry.card.kind != "material":
				role += "　·　%d 精力" % entry.card.cost
			detail.add_child(UI.label(role, 15, UI.TEAL))
			wrapped(detail, Cards.describe(entry.card))
			if entry.has("shape"):
				detail.add_child(UI.label("阵形　" + entry.shape, 14, UI.BRASS))


func locked_hint(entry: Dictionary) -> String:
	if tab == "monsters":
		return "在战斗中遇到该怪物后解锁。"
	if tab == "relics":
		return "在攀登中获得或遇到该宝物后解锁。"
	if entry.group == "材料":
		return "选入材料牌堆后解锁。"
	if entry.group == "合成":
		return "在熔合台完成对应配方后解锁。"
	return "在攀登中获得该卡牌后解锁。"


func wrapped(container: VBoxContainer, text: String) -> void:
	var info := UI.label(text, 15, UI.MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	container.add_child(info)
