extends RefCounted

const Fight = preload("res://native/run.gd")
const UI = preload("res://native/interface.gd")
const RelicArt = preload("res://native/relic_art.gd")
const TONES := {"common":Color("adac94"),"uncommon":Color("8dc1ae"),
	"rare":Color("c3a6df"),"legendary":Color("e8ba78")}

var host: Control
var run: Fight


func _init(game_view: Control, game_run: Fight) -> void:
	host = game_view
	run = game_run


func fill(page: VBoxContainer) -> void:
	match run.state.screen:
		"chapter_relic": chapter_choices(page)
		"shop": shop_page(page)
		"event": event_page(page)
		"event_result": result_page(page)
		"chest": chest_page(page)
		"relic_reward": relic_rewards(page)


func chapter_choices(page: VBoxContainer) -> void:
	var row := UI.hbox(12)
	page.add_child(row)
	for id: String in run.state.chapter_relic_offers:
		var data: Dictionary = Fight.Relics.CHAPTER_ITEMS[id]
		var accent: Color = data.accent
		var choice: Button = host.button("", "chapter_relic_" + id, choose_chapter_relic.bind(id), 238)
		choice.custom_minimum_size.y = 360
		choice.add_theme_stylebox_override("normal", UI.box(Color("222625"), accent.darkened(.47), 8))
		choice.add_theme_stylebox_override("hover", UI.box(Color("302f2b"), accent, 8))
		choice.add_theme_stylebox_override("pressed", UI.box(Color("393329"), accent, 8))
		choice.tooltip_text = "%s · %s" % [data.name, Fight.Relics.description(data)]
		row.add_child(choice)
		var margin := UI.inset(14, 12)
		UI.fill(margin, choice)
		var details := UI.vbox(7)
		margin.add_child(details)
		var art := picture(RelicArt.texture(id), Vector2(118, 118))
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		details.add_child(art)
		var title := UI.label(data.name, 27, accent)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		details.add_child(title)
		var benefit := paragraph(data.benefit, 15, UI.PAPER)
		benefit.custom_minimum_size.y = 72
		details.add_child(benefit)
		details.add_child(UI.rule(accent.darkened(.60)))
		var tradeoff := paragraph(data.tradeoff, 14, UI.TEAL if id == "envy" else UI.BRASS)
		tradeoff.size_flags_vertical = Control.SIZE_EXPAND_FILL
		details.add_child(tradeoff)
		var select := UI.label("选取", 15, accent)
		select.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		details.add_child(select)
		UI.ignore_mouse(margin)


func choose_chapter_relic(id: String) -> void:
	if not host.busy and run.choose_chapter_relic(id):
		host.reveal_acquired_relics(host.animate_then_refresh.bind(""))


func shop_page(page: VBoxContainer) -> void:
	page.custom_minimum_size.x = 610
	page.add_child(UI.label("持有 %d 金币   ·   本章第 %d / %d 次造访" %
		[run.state.gold, run.state.shops_visited, Fight.ChapterMap.SHOP_LIMIT], 14, UI.BRASS))
	for i in run.state.shop.size():
		var item: Dictionary = run.state.shop[i]
		var row := UI.hbox(12)
		var panel := UI.panel(UI.DEEP if item.sold else UI.RAISED, UI.LINE, 7, 8)
		page.add_child(panel)
		panel.add_child(row)
		var details := UI.vbox(2)
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name := ""
		var effect := ""
		var art: Texture2D
		match item.kind:
			"card":
				var card := Fight.Cards.data(item)
				name = card.name
				effect = Fight.Cards.describe(card)
				art = UI.CardArt.texture(card)
			"relic":
				if not item.id.is_empty():
					name = Fight.Relics.ITEMS[item.id].name
					effect = Fight.Relics.ITEMS[item.id].text
					art = RelicArt.texture(item.id)
				else:
					name = "宝物"
					effect = "商人没有能出售给你的宝物。"
			"materials":
				name = "材料包"
				var materials: Array[String] = []
				for drop: Dictionary in item.loot:
					materials.append(Fight.Cards.BOOK[drop.id].name)
				effect = "各 1 份 · " + "、".join(materials)
				art = UI.CardArt.texture(Fight.Cards.BOOK[item.loot[0].id])
			"removal":
				name = "删牌服务"
				effect = "永久移除一张牌组中的牌。"
			"potion":
				name = Fight.POTIONS[item.id][0]
				effect = Fight.POTIONS[item.id][1]
				art = UI.CardArt.texture({"name":name})
		if art != null:
			row.add_child(picture(art, Vector2(53, 48)))
		else:
			row.add_child(host.chip("药" if item.kind == "potion" else "匠"))
			row.get_child(0).custom_minimum_size = Vector2(53, 48)
		row.add_child(details)
		details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		details.add_child(UI.label(name, 17, UI.MUTED if item.sold else UI.PAPER))
		details.add_child(paragraph(effect, 13))
		var blocked := run.shop_blocker(i)
		var caption := "%d 金" % item.price
		if not blocked.is_empty():
			caption = "已售" if item.sold and item.price else blocked
			if item.price and not item.sold:
				caption += " · %d 金" % item.price
		var purchase: Button = host.button(caption, "buy_%d" % i, shop_pick.bind(i), 112, blocked.is_empty())
		purchase.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		purchase.disabled = not blocked.is_empty()
		row.add_child(purchase)
	page.add_child(host.button("离开商店", "leave_shop", end_shop, 0, true))


func shop_pick(index: int) -> void:
	if host.busy or not run.shop_blocker(index).is_empty():
		return
	if prompt_whetstone():
		return
	if run.state.shop[index].kind == "removal":
		host.show_deck_picker("选择要移除的牌", func(_card: Dictionary) -> bool: return true, buy.bind(index), "shop_card")
	else:
		buy(-1, index)


func buy(deck_index: int, stock_index: int) -> void:
	if host.busy or not run.buy(stock_index, deck_index):
		return
	complete_receipt()


func end_shop() -> void:
	if prompt_whetstone():
		return
	run.leave_shop()
	close_and_settle()


func event_page(page: VBoxContainer) -> void:
	var event: Dictionary = run.state.event
	var data: Array = Fight.EVENT_BOOK[event.id]
	page.custom_minimum_size.x = 518
	page.add_child(paragraph(data[1], 18, UI.PAPER))
	if event.id == "twin":
		page.add_child(paragraph("材料从库存扣除，参与的招式牌在下一战暂时移出抽牌堆。", 13))
	for option: Array in data[2]:
		var action: String = option[0]
		var text: String = option[1]
		match action:
			"shortcut": text = text % (run.shortcut_advance() - 1)
			"bet30": text = text % run.gold_reward(60)
			"bet60": text = text % run.gold_reward(150)
			"card": text = text % run.gold_reward(20)
			"dig": text = text % run.gold_reward(50)
		var item: Button = host.button(text, "event_" + action, pick_event.bind(action), 0, action != "leave")
		var blocked := run.event_blocker(action)
		if not blocked.is_empty():
			item.text += "\n" + blocked
			item.tooltip_text = blocked
			item.disabled = true
		page.add_child(item)


func pick_event(action: String) -> void:
	if host.busy:
		return
	match action:
		"swap":
			var modal: VBoxContainer = host.ask("流浪匠人 · 选一张想换得的牌")
			host.add_offer(modal, run.state.event.cards, pick_trader_card, "trader")
		"card":
			host.show_deck_picker("献祭一张牌", func(_card: Dictionary) -> bool: return true,
				finish_with_card.bind(action), "event_card")
		"epic":
			host.show_deck_picker("献出一张史诗牌", func(card: Dictionary) -> bool: return card.id in Fight.Catalog.EPIC,
				finish_with_card.bind(action), "event_epic")
		"combine": twin_picker()
		_: take_event(action)


func pick_trader_card(index: int) -> void:
	var name: String = Fight.Cards.data(run.state.event.cards[index]).name
	host.show_deck_picker("用一张牌交换%s" % name, func(_card: Dictionary) -> bool: return true,
		trade.bind(index), "trade_card")


func trade(deck_index: int, stock_index: int) -> void:
	take_event("swap", stock_index, deck_index)


func finish_with_card(index: int, action: String) -> void:
	take_event(action, index)


func twin_picker(first: int = -1) -> void:
	var title := "双生熔炉 · 选第一道配方" if first < 0 else "双生熔炉 · 选第二道配方"
	var modal: VBoxContainer = host.ask(title)
	if first >= 0:
		modal.add_child(UI.label("第一道已选%s" % Fight.Cards.RECIPES[first].name, 14, UI.BRASS))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(535, 358)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal.add_child(scroll)
	var list := UI.vbox(5)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for index: int in run.twin_choices(first):
		var data: Dictionary = Fight.Cards.RECIPES[index]
		var card := Fight.Cards.product(data.name, data.stats)
		var ingredients: Array[String] = []
		for id: String in data.cells.values():
			ingredients.append(Fight.Cards.BOOK[id].name)
		var callback := twin_picker.bind(index) if first < 0 else take_event.bind("combine", first, index)
		var title_line := "%s · %s" % [card.name, data.shape]
		if first >= 0:
			title_line += " · 合成后打出 %d 费" % Fight.Cards.fusion_play_cost(run.twin_moves(first, index))
		var item: Button = host.button("%s\n%s" % [title_line, " + ".join(ingredients)], "twin_%d" % index, callback)
		UI.set_card_icon(item, card, 39)
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.tooltip_text = Fight.Cards.describe(card)
		list.add_child(item)


func take_event(action: String, first: int = -1, second: int = -1) -> void:
	if host.busy or not run.choose_event(action, first, second):
		return
	complete_receipt()


func result_page(page: VBoxContainer) -> void:
	page.custom_minimum_size.x = 430
	page.add_child(paragraph(run.state.result_text, 18, UI.PAPER))
	var combined: Dictionary = run.state.upcoming.get("combined", {})
	if run.state.event.get("id") == "twin" and not combined.is_empty() and combined.card.name in run.state.result_text:
		page.add_child(UI.illustration(combined.card, Vector2(160, 152)))
	var notice: String = run.state.get("inventory_notice", "")
	if not notice.is_empty():
		page.add_child(paragraph(notice, 14, UI.COPPER))
	page.add_child(host.button("继续攀登", "event_continue", continue_route, 260, true))


func chest_page(page: VBoxContainer) -> void:
	page.custom_minimum_size.x = 385
	page.add_child(paragraph("铜扣下透出余烬的微光。", 17, UI.PAPER))
	page.add_child(host.button("打开宝箱", "open_chest", open_cache, 0, true))


func open_cache() -> void:
	if run.claim_chest():
		complete_receipt()


func continue_route() -> void:
	if prompt_whetstone():
		return
	run.continue_exploration()
	close_and_settle()


func relic_rewards(page: VBoxContainer) -> void:
	page.custom_minimum_size.x = 478
	page.add_child(UI.label("选择一件宝物带走", 22))
	for i in run.state.relic_reward.size():
		var id: String = run.state.relic_reward[i]
		var row := UI.hbox(9)
		page.add_child(row)
		row.add_child(relic_entry(id))
		var pick: Button = host.button("领取", "relic_reward_%d" % i, select_relic.bind(i), 66, true)
		row.add_child(pick)
	page.add_child(host.button("跳过宝物", "skip_relic", select_relic.bind(-1)))


func select_relic(index: int) -> void:
	if run.take_relic_reward(index):
		complete_receipt()


func show_relics() -> void:
	if host.busy:
		return
	var view: VBoxContainer = host.ask("宝物")
	var regular: Array = run.state.relics
	var chapter: Array = run.state.chapter_relics
	if regular.is_empty() and chapter.is_empty():
		view.add_child(UI.label("精英、首领、商店和部分事件会提供宝物。", 14, UI.MUTED))
		return
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(490, mini(375, (regular.size() + chapter.size()) * 83 + 64))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	view.add_child(scroll)
	var list := UI.vbox(5)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	if not chapter.is_empty():
		list.add_child(UI.label("章节宝物", 17, UI.BRASS))
		for id: String in chapter:
			list.add_child(relic_entry(id))
	list.add_child(UI.label("随身宝物  %d / %d" % [regular.size(), Fight.Relics.LIMIT], 17, UI.BRASS))
	for id: String in regular:
		list.add_child(relic_entry(id, run.relic_progress(id)))
	if run.state.get("whetstone_pending", false):
		view.add_child(host.button("选择要强化的攻击牌", "whetstone", choose_whetstone, 0, true))
	if run.state.has("inventory_notice"):
		view.add_child(paragraph(run.state.inventory_notice, 14, UI.COPPER))


func relic_entry(id: String, progress: String = "") -> PanelContainer:
	var data := Fight.Relics.item(id)
	var accent: Color = data.get("accent", TONES.get(data.tier, UI.BRASS))
	var item := UI.panel(Color("252d2d"), accent.darkened(.5), 6, 6)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UI.hbox(11)
	item.add_child(row)
	row.add_child(picture(RelicArt.texture(id), Vector2(48, 48)))
	var text := UI.vbox(3)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var title := "%s  ·  %s" % [data.name, Fight.Relics.TIERS[data.tier]]
	if not progress.is_empty():
		title += "  ·  " + progress
	text.add_child(UI.label(title, 16, accent))
	text.add_child(paragraph(Fight.Relics.description(data), 13))
	return item


func choose_whetstone() -> void:
	host.show_upgrade_picker(true)


func prompt_whetstone() -> bool:
	if not run.state.get("whetstone_pending", false):
		return false
	choose_whetstone()
	return true


func show_potions() -> void:
	if host.busy or run.state.screen != "battle":
		return
	var view: VBoxContainer = host.ask("药水")
	var fight: Dictionary = run.state.fight
	view.add_child(UI.label("每场战斗可用 1 瓶。强酸目标为%s。" % Fight.ENEMIES[fight.enemies[fight.target].id].name, 14, UI.MUTED))
	for i in run.state.potions.size():
		var data: Array = Fight.POTIONS[run.state.potions[i]]
		var use: Button = host.button("%s · %s" % [data[0], data[1]], "potion_%d" % i, use_potion.bind(i))
		UI.set_card_icon(use, {"name":data[0]}, 42)
		use.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var blocked := run.potion_blocker(i)
		use.disabled = not blocked.is_empty()
		use.tooltip_text = blocked
		view.add_child(use)


func use_potion(index: int) -> void:
	if not host.busy and run.use_potion(index, run.state.fight.target):
		host.close_dialog()
		host.animate_then_refresh("play")


func close_and_settle(cue: String = "route") -> void:
	host.close_dialog()
	host.settle(cue)


func complete_receipt() -> void:
	close_and_settle()
	host.reveal_acquired_relics(prompt_whetstone)


func paragraph(value: String, font_size: int, color: Color = UI.MUTED) -> Label:
	var label := UI.label(value, font_size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func picture(texture: Texture2D, extent: Vector2) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.custom_minimum_size = extent
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art
