extends Control

const Fight = preload("res://native/run.gd")
const Cards = preload("res://native/cards.gd")
const UI = preload("res://native/interface.gd")
const Stage = preload("res://native/stage.gd")
const Drag = preload("res://native/drag_button.gd")
const Front = preload("res://native/front_pages.gd")
const Library = preload("res://native/card_library.gd")
const HandFan = preload("res://native/hand_fan.gd")
const Arrow = preload("res://native/target_arrow.gd")
const DeckShuffle = preload("res://native/deck_shuffle.gd")
const CardTransfer = preload("res://native/card_transfer.gd")
const RouteMap = preload("res://native/route_map.gd")
const ExpeditionPages = preload("res://native/expedition_pages.gd")
const SoundBank = preload("res://native/sound_bank.gd")
const RelicArt = preload("res://native/relic_art.gd")
const CombatHud = preload("res://native/combat_hud.gd")
const CombatStatus = preload("res://native/combat_status.gd")
const RewardCloseup = preload("res://native/reward_closeup.gd")
const SAVE := "user://run.save"
const SETTINGS := "user://settings.cfg"
const MUSIC_TRACK = preload("res://native/music/great_labyrinth.ogg")

var game := Fight.new()
var expedition := ExpeditionPages.new(self, game)
var library := Library.new()
var gallery_return_to_run := false
var selected := -1
var selected_material := -1
var recipe_index := 0
var busy := false
var fast_mode := false
var sound := true
var music_enabled := true
var current_screen := ""
var worked_floor := -1
var sound_bank: SoundBank
var music_player: AudioStreamPlayer
var root: VBoxContainer
var content: VBoxContainer
var headline: HBoxContainer
var header_hp: Label
var header_floor: Label
var header_gold: Label
var relic_button: Button
var sound_button: Button
var music_button: Button
var turn_stamp: Label
var stage: Stage
var arena_view: Control
var actor_overlay: Control
var actors: Array = []
var encounter: Label
var recent_log: Label
var workbench: VBoxContainer
var forge_tiles: Array[Button] = []
var tray: VBoxContainer
var hand_fan: HandFan
var hand_count: Label
var draw_pile_button: Button
var discard_pile_button: Button
var end_turn_button: Button
var modal: Control
var dialog_dismiss: Callable
var acquired_relics: Array[String] = []
var front: Front
var arrow: Arrow
var deck_shuffle: DeckShuffle
var card_transfer: CardTransfer
var pointer_position := Vector2.ZERO

func _ready() -> void:
	fast_mode = "--qa" in OS.get_cmdline_user_args()
	theme = UI.build_theme()
	game.relic_acquired.connect(func(id: String) -> void: acquired_relics.append(id))
	sound_bank = SoundBank.new()
	add_child(sound_bank)
	sound_bank.set_enabled(sound and not fast_mode)
	if not fast_mode:
		library.load_progress()
		if restore() and library.discover_run(game.state):
			library.save_progress()
	sound_bank.set_enabled(sound and not fast_mode)
	var soundtrack := MUSIC_TRACK.duplicate() as AudioStreamOggVorbis
	soundtrack.loop = true
	music_player = AudioStreamPlayer.new()
	music_player.name = "BackgroundMusic"
	music_player.stream = soundtrack
	music_player.volume_db = -21.0
	add_child(music_player)
	apply_music_preference()
	make_shell()
	front = Front.new()
	UI.fill(front, self)
	front.start_requested.connect(request_new_run)
	front.custom_requested.connect(new_game)
	front.resume_requested.connect(resume_run)
	front.gallery_requested.connect(open_gallery)
	front.back_requested.connect(leave_gallery)
	front.sound_requested.connect(toggle_sound)
	front.music_requested.connect(toggle_music)
	front.ui_clicked.connect(func() -> void: tone("click"))
	front.quit_requested.connect(func() -> void: get_tree().quit())
	arrow = Arrow.new()
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.z_index = 50
	UI.fill(arrow, self)
	arrow.hide()
	deck_shuffle = DeckShuffle.new()
	deck_shuffle.z_index = 32
	UI.fill(deck_shuffle, self)
	card_transfer = CardTransfer.new()
	card_transfer.z_index = 31
	UI.fill(card_transfer, self)
	card_transfer.card_landed.connect(func(drawing: bool) -> void: tone("draw" if drawing else "discard"))
	deck_shuffle.shuffle_started.connect(func() -> void: tone("shuffle"))
	show_main_menu()


func restore() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		sound = cfg.get_value("audio", "enabled", true)
		music_enabled = cfg.get_value("audio", "music_enabled", sound)
	var file := FileAccess.open(SAVE, FileAccess.READ)
	if file == null:
		return false
	var snapshot: Variant = file.get_var()
	if not snapshot is Dictionary or snapshot.get("version") not in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, Fight.SAVE_VERSION] or not snapshot.has("fight") or not snapshot.has("deck"):
		return false
	game.load_snapshot(snapshot)
	return true


func persist() -> void:
	if game.state.is_empty():
		return
	var discovered := library.discover_run(game.state)
	if fast_mode:
		return
	var path := SAVE + ".tmp"
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_var(game.state)
	file.close()
	DirAccess.rename_absolute(path, SAVE)
	if discovered:
		library.save_progress()


func can_resume() -> bool:
	return not game.state.is_empty() and game.state.screen not in ["won", "lost"]


func show_main_menu() -> void:
	if busy:
		return
	close_dialog()
	if game.restore_battle_start():
		persist()
	var checkpoint := ""
	if can_resume():
		checkpoint = "第 %d 层 · 生命 %d / %d" % [game.state.floor + 1, game.state.hp, game.state.max_hp]
	root.hide()
	front.show()
	front.menu(can_resume(), checkpoint, sound, music_enabled)


func request_new_run() -> void:
	if can_resume():
		confirm_restart()
	else:
		start_random_game()


func resume_run() -> void:
	if not can_resume():
		return
	front.hide()
	root.show()
	refresh()
	if game.state.screen != "battle":
		expedition.prompt_whetstone()


func open_gallery() -> void:
	if busy:
		return
	close_dialog()
	gallery_return_to_run = not front.visible
	root.hide()
	front.show()
	front.gallery(library.entries(), enemy_entries(), relic_entries())


func enemy_entries() -> Array:
	var rows: Array = []
	for id: String in Fight.ENEMIES:
		var data: Dictionary = Fight.ENEMIES[id]
		var moves: Array = []
		for action: Dictionary in Fight.ENEMY_ACTIONS.get(id, []):
			moves.append(describe_move(action))
		var phase: Array = []
		for action: Dictionary in Fight.BOSS_OVERLOAD.get(id, []):
			phase.append(describe_move(action))
		rows.append({"key": id, "name": data.name, "hp": data.hp, "hint": data.hint,
			"group": enemy_group(id), "texture": Stage.ART.get(id, null), "moves": moves,
			"phase_moves": phase, "phase_label": data.get("phase_label", "第二阶段"),
			"unlocked": library.seen_enemies.has(id)})
	return rows


func enemy_group(id: String) -> String:
	if Fight.ENEMIES[id].get("boss", false):
		return "首领"
	for room: Dictionary in Fight.ChapterMap.ELITES + Fight.ChapterMap.ELITES_2:
		if room.enemies.has(id):
			return "精英"
	return "普通"


func relic_entries() -> Array:
	var rows: Array = []
	for source: Dictionary in [Fight.Relics.CHAPTER_ITEMS, Fight.Relics.ITEMS]:
		for id: String in source:
			var data: Dictionary = source[id]
			rows.append({"key": id, "name": data.name, "tier": Fight.Relics.TIERS[data.tier],
				"text": Fight.Relics.description(data), "group": Fight.Relics.TIERS[data.tier],
				"accent": data.get("accent", UI.BRASS), "texture": RelicArt.texture(id),
				"unlocked": library.seen_relics.has(id)})
	return rows


func describe_move(action: Dictionary) -> String:
	var parts: Array[String] = []
	if action.get("attack", 0):
		var hits: int = action.get("hits", 1)
		var amount := "%d ×%d" % [action.attack, hits] if hits > 1 else str(action.attack)
		parts.append(("范围攻击 %s" if action.get("wide", false) else "攻击 %s") % amount)
	for field: Array in [["block", "格挡"], ["heal", "回复"], ["dodge", "回避"], ["weak", "虚弱"], ["burn", "灼烧"], ["frail", "破绽"]]:
		if action.has(field[0]):
			parts.append("%s %d" % [field[1], action[field[0]]])
	if action.has("disrupt"):
		parts.append(Fight.DISRUPT_NAMES[action.disrupt])
	if action.get("strength", 0):
		parts.append("力量 +%d" % action.strength)
	if action.get("block_bonus", 0):
		parts.append("本场防御 +%d" % action.block_bonus)
	if action.get("cleanse", false):
		parts.append("净化")
	if action.get("rewind", false):
		parts.append("回溯")
	var title: String = action.get("name", "行动")
	return title if parts.is_empty() else "%s　·　%s" % [title, "  ·  ".join(parts)]


func leave_gallery() -> void:
	if gallery_return_to_run:
		front.hide()
		root.show()
		refresh()
	else:
		show_main_menu()


func tone(cue: String, volume_offset: float = 0.0, pitch: float = 1.0) -> void:
	if not sound or fast_mode or not is_instance_valid(sound_bank):
		return
	sound_bank.play(cue, volume_offset, pitch)


func button(text: String, name: String, callback: Callable, width: int = 0, main: bool = false) -> Button:
	var item := UI.action(text, name, width, main)
	item.pressed.connect(func() -> void: tone("click"))
	item.pressed.connect(callback)
	return item


func chip(text: String, background: Color = Color("2a302b"), edge: Color = UI.LINE, ink: Color = UI.BRASS) -> Label:
	var item := UI.label(text, 13, ink)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.add_theme_stylebox_override("normal", UI.box(background, edge, 6, 6))
	return item


func make_shell() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = UI.BASE
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.fill(backdrop, self)
	root = UI.vbox(0)
	UI.fill(root, self)
	var chrome := UI.panel(UI.DEEP, Color.TRANSPARENT, 0, 0)
	root.add_child(chrome)
	var rail := UI.inset(24, 9)
	chrome.add_child(rail)
	var top := UI.hbox(20)
	rail.add_child(top)
	var brand := UI.label(ProjectSettings.get_setting("application/config/name"), 23)
	brand.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(brand)
	var stats := UI.hbox(17)
	top.add_child(stats)
	header_hp = header_stat(stats, "生命", 83, UI.TEAL)
	header_floor = header_stat(stats, "楼层", 64)
	header_gold = header_stat(stats, "金币", 63, UI.BRASS)
	top.add_child(UI.spacer())
	var nav := UI.hbox(3)
	nav.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(nav)
	relic_button = button("宝物", "relics", expedition.show_relics, 72)
	sound_button = button("音效", "sound", toggle_sound, 68)
	music_button = button("音乐", "music", toggle_music, 68)
	for item: Button in [
			relic_button,
			button("牌组", "deck", func() -> void: show_cards("牌组", game.state.deck), 58),
			button("图鉴", "library", open_gallery, 58),
			button("路线", "route", show_route, 58),
			button("玩法", "rules", show_rules, 58),
			sound_button, music_button]:
		UI.quiet(item)
		nav.add_child(item)
	nav.add_child(button("主菜单", "menu", show_main_menu, 75))
	root.add_child(UI.rule(Color("51423a")))
	var shell := UI.inset(24, 12)
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(shell)
	var page := UI.vbox(10)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_child(page)
	headline = UI.hbox(10)
	headline.custom_minimum_size.y = 45
	page.add_child(headline)
	content = UI.vbox(12)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(content)


func header_stat(parent: Control, title: String, width: int, color: Color = UI.PAPER) -> Label:
	var column := UI.vbox(1)
	column.custom_minimum_size.x = width
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(column)
	column.add_child(UI.label(title, 11, UI.MUTED))
	var value := UI.label("", 17, color)
	column.add_child(value)
	return value


func set_header_health(hp: int, max_hp: int) -> void:
	header_hp.text = "%d / %d" % [hp, max_hp]
	header_hp.add_theme_color_override("font_color", UI.DANGER if hp * 3 <= max_hp else UI.TEAL)


func refresh() -> void:
	var state: Dictionary = game.state
	set_header_health(state.hp, state.max_hp)
	header_floor.text = "%02d / %02d" % [state.floor + 1, state.map.size()]
	header_gold.text = str(state.gold)
	relic_button.text = "宝物 %d" % (state.relics.size() + state.chapter_relics.size())
	if state.get("whetstone_pending", false):
		relic_button.text += " ·"
	update_audio_buttons()
	if current_screen != state.screen or worked_floor != state.floor or state.screen == "shop":
		UI.clear(content)
		current_screen = state.screen
		worked_floor = state.floor
		if state.screen == "battle":
			build_battle()
		else:
			build_intermission()
	heading()
	if state.screen == "battle":
		refresh_battle()


func heading() -> void:
	UI.clear(headline)
	var state: Dictionary = game.state
	var in_battle: bool = state.screen == "battle"
	headline.custom_minimum_size.y = 34 if in_battle else 45
	var title := ""
	match state.screen:
		"battle": title = game.node_for(state.fight.node).name
		"map": title = "%s · %s" % [Fight.ChapterMap.CHAPTER_LABELS[state.get("chapter", 1)], Fight.ChapterMap.CHAPTER_NAMES[state.get("chapter", 1)]]
		"chapter_relic": title = "选择章节宝物"
		"supplies": title = "开炉备料"
		"reward": title = "战斗胜利"
		"relic_reward": title = "宝物奖励"
		"material_reward": title = "补充材料"
		"rest": title = "余烬营地"
		"shop": title = "炉边商店"
		"event": title = Fight.EVENT_BOOK[state.event.id][0]
		"event_result": title = "宝箱已开启" if state.event.is_empty() else Fight.EVENT_BOOK[state.event.id][0]
		"chest": title = "封存宝箱"
		"won": title = "双炉熄灭"
		"lost": title = "火种熄灭"
	var name_label := UI.label(title, 27 if in_battle else 33)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	headline.add_child(name_label)
	headline.add_child(UI.spacer())
	if state.screen == "chapter_relic":
		var chapter := chip("%s · 选一件进入%s" % [Fight.ChapterMap.CHAPTER_LABELS[state.get("chapter", 1)], Fight.ChapterMap.CHAPTER_NAMES[state.get("chapter", 1)]], UI.PANEL, UI.LINE)
		chapter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		headline.add_child(chapter)
	if state.screen == "battle":
		turn_stamp = chip("第 %d 回合" % state.fight.turn, UI.PANEL, UI.LINE)
		turn_stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		headline.add_child(turn_stamp)


func build_battle() -> void:
	var row := UI.hbox(14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(row)
	var scene_frame := UI.panel(UI.DEEP, Color("645345"), 7, 1)
	scene_frame.clip_contents = true
	scene_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(scene_frame)
	var scene_stack := UI.vbox(0)
	scene_frame.add_child(scene_stack)
	arena_view = Control.new()
	arena_view.clip_contents = true
	arena_view.custom_minimum_size = Vector2(300, 302)
	arena_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scene_stack.add_child(arena_view)
	stage = Stage.new()
	stage.vitals_changed.connect(show_impact_vitals)
	stage.contact_sound.connect(play_contact_sound)
	UI.fill(stage, arena_view)
	actor_overlay = Control.new()
	actor_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.fill(actor_overlay, arena_view)
	arena_view.resized.connect(func() -> void: position_actors.call_deferred())
	var scene_bottom := UI.panel(UI.PANEL, Color.TRANSPARENT, 5, 4)
	scene_stack.add_child(scene_bottom)
	var footer := UI.hbox(11)
	scene_bottom.add_child(footer)
	var log_button := button("战斗记录", "log", show_log, 85)
	log_button.add_theme_font_size_override("font_size", 12)
	log_button.custom_minimum_size.y = 25
	UI.quiet(log_button)
	footer.add_child(log_button)
	recent_log = UI.label("", 13, UI.MUTED)
	recent_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recent_log.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(recent_log)
	var forge_wrap := UI.panel(UI.PANEL, Color("625243"), 8, 10)
	forge_wrap.custom_minimum_size.x = 318
	row.add_child(forge_wrap)
	workbench = UI.vbox(5)
	forge_wrap.add_child(workbench)
	var deck_wrap := UI.panel(UI.PANEL, UI.LINE, 8, 7)
	content.add_child(deck_wrap)
	tray = UI.vbox(3)
	deck_wrap.add_child(tray)


func refresh_battle() -> void:
	var f: Dictionary = game.state.fight
	var room := game.node_for(f.node)
	stage.cast_fight(f)
	UI.clear(actor_overlay)
	actors.clear()
	var aimed: Dictionary = f.enemies[f.target]
	encounter = chip("战斗遭遇", Color("192023e9"), Color("8a6650"))
	if room.type == "boss":
		var boss_data: Dictionary = Fight.ENEMIES[aimed.id]
		encounter.text = "首领战   /   " + (boss_data.phase_label if game.boss_overloaded(aimed) else boss_data.base_label)
	elif room.type == "elite":
		encounter.text = "精英遭遇"
	actor_overlay.add_child(encounter)
	encounter.position = Vector2(12, 10)
	encounter.reset_size()
	actor_widget(-1, "工匠", game.state.hp, game.state.max_hp, CombatStatus.player(game), false)
	for enemy: Dictionary in f.enemies:
		if enemy.hp > 0:
			actor_widget(enemy.index, Fight.ENEMIES[enemy.id].name, enemy.hp, enemy.max_hp,
				CombatStatus.enemy(game, enemy), enemy.index == f.target, CombatHud.forecast(game, enemy))
	recent_log.text = Fight.ENEMIES[aimed.id].hint if f.log.is_empty() else f.log[0]
	position_actors.call_deferred()
	draw_forge(f)
	draw_hand(f)


func actor_widget(index: int, person: String, hp: int, max_hp: int,
		statuses: Array[Dictionary], target: bool, forecast: Dictionary = {}) -> void:
	var intent: Control
	var click: Drag
	if index >= 0:
		var target_button := CombatHud.EnemyTarget.new()
		target_button.forecast = forecast
		target_button.tooltip_text = person + " · " + forecast.action
		click = target_button
	else:
		click = Drag.new()
	click.flat = true
	click.play_target = index
	click.card_dropped.connect(play_dragged_card)
	actor_overlay.add_child(click)
	if index >= 0:
		click.set_meta("action", "enemy_%d" % index)
		click.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click.pressed.connect(target_enemy.bind(index))
		intent = CombatHud.intent_badge(forecast, target)
		click.add_child(intent)
		intent.reset_size()
	else:
		click.focus_mode = Control.FOCUS_NONE
		click.tooltip_text = "将防御或技巧拖给工匠"
	var palette := Color("da7952") if index >= 0 else Color("79b3a5")
	var plate := UI.panel(Color.TRANSPARENT, Color.TRANSPARENT, 6, 4)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	click.add_child(plate)
	var text := UI.vbox(2)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(text)
	var heading := UI.hbox(2)
	text.add_child(heading)
	var name_label := UI.label(person, 12)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_label.size_flags_horizontal = Control.SIZE_FILL
	name_label.custom_minimum_size.x = person.length() * 12.0
	heading.add_child(name_label)
	var health := ProgressBar.new()
	health.max_value = max_hp
	health.value = hp
	health.show_percentage = false
	health.custom_minimum_size.y = 14
	health.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	health.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	health.add_theme_stylebox_override("background", UI.box(Color("34342e"), Color("524e43"), 3))
	health.add_theme_stylebox_override("fill", UI.box(palette.darkened(.24), Color.TRANSPARENT, 3))
	heading.add_child(health)
	var number := UI.label("%d / %d" % [hp, max_hp], 11)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.fill(number, health)
	UI.ignore_mouse(heading)
	var strip := CombatHud.strip()
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(strip)
	CombatHud.set_statuses(strip, statuses)
	actors.append({"idx": index, "plate": plate, "intent": intent, "click": click, "name": name_label,
		"bar": health, "number": number, "strip": strip, "statuses": statuses})


func show_impact_vitals(index: int, hp: int, block: int) -> void:
	for actor: Dictionary in actors:
		if actor.idx != index:
			continue
		actor.bar.value = hp
		actor.number.text = "%d / %d" % [hp, int(actor.bar.max_value)]
		var statuses: Array[Dictionary] = actor.statuses
		var previous := statuses.find_custom(func(item: Dictionary) -> bool: return item.id == "block")
		if (previous >= 0 and int(statuses[previous].value) != block) or (previous < 0 and block > 0):
			if previous >= 0:
				statuses.remove_at(previous)
			if block > 0:
				var details: String = CombatStatus.ENEMY_DETAILS.block if index >= 0 else ""
				statuses.push_front(CombatStatus.entry("block", str(block), details))
			CombatHud.set_statuses(actor.strip, statuses)
			position_actors.call_deferred(true)
		if index == -1:
			set_header_health(hp, game.state.max_hp)
		return


func play_contact_sound(cue: String) -> void:
	if cue == "silent":
		return
	if not is_instance_valid(sound_bank):
		return
	if sound_bank.has_cue(cue):
		tone(cue)
		return
	match cue:
		"buff", "debuff", "fall", "dodge", "heal":
			tone(cue)
			return
		"fire":
			cue = "elem_fire"
		"burst":
			cue = "explosion"
		"poison":
			cue = "dot_poison"
		"burn":
			cue = "dot_burn"
		"chain":
			cue = "chain_zap"
		"block":
			cue = "block_perfect"
		"bash":
			cue = "hit_shield"
		"thrust":
			cue = "hit_thrust"
		"heavy":
			cue = "hit_heavy"
		_:
			cue = "hit_slash"
	tone(cue)


func position_actors(_keep_clearance: bool = false) -> void:
	if current_screen != "battle" or not is_instance_valid(arena_view) or not is_instance_valid(stage):
		return
	var available := arena_view.size
	for item: Dictionary in actors:
		var x: float = stage.marker(item.idx, false).x
		var left := 3.0
		var right := available.x - 3.0
		for neighbour: Dictionary in actors:
			if neighbour.idx == item.idx:
				continue
			var other_x: float = stage.marker(neighbour.idx, false).x
			var middle := (other_x + x) * .5
			if other_x < x:
				left = maxf(left, middle + 3)
			else:
				right = minf(right, middle - 3)
		item["lane"] = Vector2(left, right)
		var preferred := 185.0 if item.idx < 0 else (143.0 if game.state.fight.enemies.size() == 3 else 163.0)
		var width := minf(preferred, maxf(40.0, right - left))
		item.plate.custom_minimum_size.x = width
		item.bar.custom_minimum_size.x = minf(92.0, width * .50)
		CombatHud.fit_strip(item.strip, maxf(0.0, width - 8.0))
		item.plate.reset_size()
	for item: Dictionary in actors:
		var foot: Vector2 = stage.marker(item.idx, false)
		var upper: Vector2 = stage.marker(item.idx, true)
		var lane: Vector2 = item.lane
		var plate: Control = item.plate
		var plate_position := Vector2(clampf(foot.x - plate.size.x * .5, lane.x, maxf(lane.x, lane.y - plate.size.x)),
			clampf(foot.y + 4, 4, maxf(4, available.y - plate.size.y - 2)))
		var upper_width := 0.0
		var intent_position := Vector2.ZERO
		if item.intent:
			var intent: Control = item.intent
			upper_width = intent.size.x
			intent_position = Vector2(clampf(upper.x - intent.size.x * .5, lane.x, maxf(lane.x, lane.y - intent.size.x)),
				maxf(38, upper.y - intent.size.y))
		var width := maxf(maxf(plate.size.x, upper_width), stage.actor_width(item.idx))
		var left := maxf(lane.x, foot.x - width * .5)
		var right := minf(lane.y, foot.x + width * .5)
		var top := intent_position.y if item.intent else maxf(0, upper.y)
		var target_origin := Vector2(left, top)
		item.click.position = target_origin
		item.click.size = Vector2(maxf(0, right - left), maxf(0, plate_position.y + plate.size.y - top))
		plate.position = plate_position - target_origin
		if item.intent:
			item.intent.position = intent_position - target_origin


func _process(_delta: float) -> void:
	if not is_instance_valid(arrow):
		return
	var payload: Variant = get_viewport().gui_get_drag_data()
	if front.visible or busy or current_screen != "battle" or not payload is Dictionary or not payload.get("playable", false):
		arrow.hide()
		return
	var origin: Vector2 = payload.origin
	var pointer := pointer_position
	var zone := Rect2()
	var shade := Color("a89785")
	for actor: Dictionary in actors:
		var hitbox: Rect2 = actor.click.get_global_rect()
		if actor.click.accepts(payload) and hitbox.has_point(pointer):
			zone = hitbox
			shade = Color("9ddcc9") if actor.idx == -1 else Color("ffad77")
			break
	# A card over the workbench is being positioned for fusion.
	if workbench.get_global_rect().has_point(pointer):
		arrow.hide()
		return
	var local := arrow.get_global_transform().affine_inverse()
	arrow.trace(local * origin, local * pointer, local * zone if zone.has_area() else Rect2(), shade)


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		pointer_position = get_viewport().get_canvas_transform().affine_inverse() * event.position
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		var window := get_window()
		window.mode = Window.MODE_WINDOWED if window.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
		get_viewport().set_input_as_handled()


func play_dragged_card(uid: int, target: int) -> void:
	if busy or front.visible or current_screen != "battle":
		return
	selected = uid
	selected_material = -1
	target_enemy(game.state.fight.target if target == -1 else target)


func recipe_choice(f: Dictionary) -> Dictionary:
	var all := Cards.options(f.board, f.base)
	return {} if all.is_empty() else all[recipe_index % all.size()]


func draw_forge(f: Dictionary) -> void:
	UI.clear(workbench)
	forge_tiles.clear()
	var title := UI.hbox()
	title.add_child(UI.label("熔合台", 23))
	title.add_child(UI.spacer())
	for item: Button in [button("秘术", "melt_arts", show_melt_arts, 50), button("配方表", "recipes", show_recipes, 65)]:
		UI.quiet(item)
		item.add_theme_font_size_override("font_size", 13)
		title.add_child(item)
	workbench.add_child(title)
	var recipes := Cards.options(f.board, f.base)
	var choice: Dictionary = {} if recipes.is_empty() else recipes[recipe_index % recipes.size()]
	var forge := game.fusion_preview(choice)
	var marked: Array = choice.get("indices", [])
	var threats: Array = []
	for enemy: Dictionary in f.enemies:
		if enemy.hp <= 0 or f.get("stasis", false) or enemy.get("paralyze", 0) or enemy.get("delay", false):
			continue
		var intent := game.intent(enemy)
		threats.append_array(intent.get("tiles", []))
		if intent.get("tile", -1) >= 0:
			threats.append(intent.tile)
	var rack := UI.panel(UI.DEEP, UI.LINE, 6, 5)
	workbench.add_child(rack)
	var rows := UI.vbox(4)
	rack.add_child(rows)
	for j in 3:
		var row := UI.hbox(4)
		rows.add_child(row)
		for col in 3:
			var i := j * 3 + col
			var tile := tile_button(f, i, marked.has(i), threats.has(i))
			forge_tiles.append(tile)
			row.add_child(tile)
	var baseline := UI.hbox()
	baseline.add_child(UI.label("拖入招式或材料，按相对位置排列" if f.base < 0 else "点击台面上的牌更换基底", 12, UI.MUTED))
	baseline.add_child(UI.spacer())
	if f.base >= 0:
		var retrieve := button("取回基底", "retrieve", return_base, 70)
		retrieve.custom_minimum_size.y = 28
		retrieve.add_theme_font_size_override("font_size", 11)
		retrieve.add_theme_stylebox_override("normal", UI.box(UI.RAISED, UI.LINE, 5, 4))
		retrieve.add_theme_stylebox_override("hover", UI.box(UI.RAISED.lightened(.08), UI.BRASS, 5, 4))
		retrieve.add_theme_stylebox_override("pressed", UI.box(UI.RAISED.lightened(.14), UI.BRASS, 5, 4))
		retrieve.disabled = not game.can_unstage(f.base)
		baseline.add_child(retrieve)
	else:
		baseline.custom_minimum_size.y = 28
	workbench.add_child(baseline)

	var result := UI.panel(Color("362c24") if not choice.is_empty() else UI.DEEP,
		Color("8c6747") if not choice.is_empty() else UI.LINE, 6, 7)
	workbench.add_child(result)
	var result_row := UI.hbox(7)
	result.add_child(result_row)
	if not choice.is_empty():
		var art := UI.illustration(choice.card, Vector2(54, 42))
		art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		result_row.add_child(art)
	var preview := UI.vbox(2)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_row.add_child(preview)
	var preview_title := UI.hbox(6)
	preview.add_child(preview_title)
	preview_title.add_child(UI.label("造物预览" if choice.is_empty() else choice.card.name, 16))
	if not choice.is_empty():
		var price := chip("打出 %d 费" % forge.cost, Color("48382b"), Color("8c6747"))
		preview_title.add_child(price)
	var note := "按命名配方摆放素材"
	var detail := ""
	if not choice.is_empty():
		var tongs: bool = not forge.refunds.is_empty()
		var values := Fight.Relics.main_values(choice.card)
		if forge.wager:
			var high := game.fusion_product_stats(choice, forge, Fight.Relics.WAGER_BONUS)
			var low := game.fusion_product_stats(choice, forge, Fight.Relics.WAGER_PENALTY)
			var chance := roundi(Fight.Relics.WAGER_CHANCE * 100.0)
			note = "%s · %d%% %s / %d%% %s" % [choice.shape, chance, forge_values(high, values), 100 - chance, forge_values(low, values)]
			detail = "\n匠人的赌注\n%d%% · %s\n%d%% · %s" % [chance, Cards.describe(high), 100 - chance, Cards.describe(low)]
		else:
			var preview_card := game.fusion_product_stats(choice, forge)
			var effects := Cards.describe(preview_card)
			note = "%s · %s" % [choice.shape, forge_values(preview_card, values) if effects.is_empty() else effects]
		if tongs:
			detail += "\n灼热的镊子 · 退还 %d 份材料" % forge.refunds.size()
		if forge.cost < choice.card.cost:
			detail += "\n学徒的护目镜 · 本场首铸打出费用 −1"
		if forge.mold:
			detail += "\n双刃的模具 · 本回合首铸主数值 +50%"
	elif f.board.filter(func(slot: Dictionary) -> bool: return slot.card != null).size() >= 2:
		note = "当前摆法与基底没有匹配配方"
	var description := UI.label(note, 12, UI.MUTED)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.max_lines_visible = 2
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	result.tooltip_text = note + detail if choice.is_empty() else "打出需 %d 精力\n%s%s" % [forge.cost, note, detail]
	preview.add_child(description)
	if recipes.size() > 1:
		var swap := button("换", "recipe", cycle_recipe, 31)
		swap.tooltip_text = "切换配方 %d / %d" % [recipe_index % recipes.size() + 1, recipes.size()]
		result_row.add_child(swap)
	var destinations: Array[String] = []
	if not forge.discard_tiles.is_empty():
		destinations.append("%d 张招式进弃牌堆" % forge.discard_tiles.size())
	if not forge.material_tiles.is_empty():
		var spent: int = forge.material_tiles.size() - forge.refunds.size()
		destinations.append("退还材料 ×%d" % forge.refunds.size() if spent == 0 else "消耗材料 ×%d" % spent)
	var movement := UI.label("招式进弃牌堆  ·  材料消耗" if destinations.is_empty() else "  ·  ".join(destinations), 12, UI.BRASS)
	workbench.add_child(movement)
	var blocked: String = forge.blocker
	var status := ""
	if not choice.is_empty():
		status = "立即入手" if forge.cooldown == 0 else "造物冷却 %d 回合" % forge.cooldown
	if not blocked.is_empty():
		status = blocked
	var cooling := ""
	if not f.cooling.is_empty():
		cooling = "冷却中 %d 张 · %s" % [f.cooling.size(), Cards.data(f.cooling[0].card).name]
		status = cooling if choice.is_empty() else "%s · 冷却中 %d 张" % [status, f.cooling.size()]
	if not status.is_empty():
		var timing := UI.label(status, 12, UI.TEAL if blocked.is_empty() or not cooling.is_empty() else UI.MUTED)
		if not cooling.is_empty():
			timing.mouse_filter = Control.MOUSE_FILTER_PASS
			timing.tooltip_text = cooling
		workbench.add_child(timing)
	var fill_space := Control.new()
	fill_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workbench.add_child(fill_space)
	var fuse_button := button("熔铸   ·   0 精力", "fuse", perform_fuse, 0, true)
	fuse_button.custom_minimum_size.y = 41
	fuse_button.disabled = not blocked.is_empty() or choice.is_empty()
	if choice.is_empty():
		fuse_button.tooltip_text = note
	workbench.add_child(fuse_button)


func forge_values(card: Dictionary, values: Dictionary) -> String:
	var parts: Array[String] = []
	if values.has("damage"):
		var damage: int = card.get("damage", 0)
		var hits: int = card.get("hits", 1)
		parts.append("%d 伤 ×%d" % [damage, hits] if hits > 1 else "%d 伤" % damage)
	if values.has("block"):
		parts.append("%d 挡" % Cards.block_gain(card))
	if values.has("delayed_blast"):
		parts.append("下回合全体 %d 伤" % card.get("delayed_blast", 0))
	return " · ".join(parts)


func tile_button(f: Dictionary, index: int, marked: bool, threat: bool) -> Button:
	var slot: Dictionary = f.board[index]
	var tile := Drag.new()
	tile.tile = index
	tile.set_meta("action", "tile_%d" % index)
	tile.allow_drop = slot.card == null and not slot.slag
	tile.custom_minimum_size.y = 39
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.disabled = slot.slag
	var edge := Color("45423a")
	var surface := Color("24292b")
	if slot.slag:
		tile.text = "炉渣"
		surface = Color("3d3028")
	elif slot.card != null:
		var card := Cards.data(slot.card)
		tile.text = card.name + (" · 基底" if f.base == index else "")
		tile.payload = {"board": index}
		tile.ghost_text = card.name
		tile.ghost_panel = UI.box(Color("392b21"), UI.BRASS, 4, 4)
		tile.tooltip_text = Cards.describe(card) + "\n右键取回"
		surface = Color("36332a")
	else:
		tile.text = "＋"
		tile.add_theme_color_override("font_color", Color("9a8d75"))
	if marked or f.base == index:
		edge = UI.COPPER
		surface = Color("4e3c2c")
	if threat:
		edge = Color("e18068")
		surface = Color("563a2f")
		if f.get("scorch_slot", -1) == index:
			tile.tooltip_text = "首领将在行动时烧毁此格的材料。" + ("\n" + tile.tooltip_text if not tile.tooltip_text.is_empty() else "")
	tile.add_theme_font_size_override("font_size", 12)
	tile.add_theme_stylebox_override("normal", UI.box(surface, edge, 6))
	tile.add_theme_stylebox_override("hover", UI.box(surface.lightened(.10), UI.BRASS, 6))
	tile.add_theme_stylebox_override("pressed", UI.box(surface.lightened(.16), UI.BRASS, 6))
	tile.add_theme_stylebox_override("disabled", UI.box(surface, Color("595046"), 6))
	tile.material = UI.paper_ink()
	if slot.card != null or slot.slag:
		var caption := tile.text
		tile.text = ""
		var picture := TextureRect.new()
		picture.texture = preload("res://native/illustrations/slag.webp") if slot.slag else UI.CardArt.texture(Cards.data(slot.card))
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if slot.slag else TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.modulate = Color("ffffff9c")
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.clip_contents = true
		UI.fill(picture, tile)
		var caption_label := UI.label(caption, 13)
		caption_label.add_theme_color_override("font_outline_color", Color("17171c"))
		caption_label.add_theme_constant_override("outline_size", 5)
		caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UI.fill(caption_label, tile)
	tile.pressed.connect(pick_tile.bind(index))
	tile.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			return_tile(index))
	tile.dropped.connect(drop_tile)
	return tile


func draw_hand(f: Dictionary) -> void:
	UI.clear(tray)
	draw_materials()
	var row := UI.hbox(15)
	row.name = "HandRow"
	tray.add_child(row)
	var piles := UI.vbox(7)
	piles.custom_minimum_size.x = 112
	piles.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(piles)
	draw_pile_button = button("抽牌 %d" % f.draw.size(), "draw", show_draw)
	draw_pile_button.tooltip_text = "查看剩余的抽牌"
	discard_pile_button = button("弃牌 %d" % f.discard.size(), "discard", func() -> void: show_cards("弃牌堆", f.discard))
	discard_pile_button.tooltip_text = "查看本场弃牌。抽牌堆清空后会洗回。"
	piles.add_child(draw_pile_button)
	piles.add_child(discard_pile_button)
	if not game.state.potions.is_empty():
		piles.add_child(button("药水 %d" % game.state.potions.size(), "potions", expedition.show_potions))
	var fan_zone := UI.vbox(0)
	fan_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(fan_zone)
	var shelf := UI.hbox(7)
	shelf.add_child(UI.label("手牌", 15))
	hand_count = UI.label("%d / %d" % [f.hand.size(), game.hand_limit()], 12, UI.MUTED)
	shelf.add_child(hand_count)
	if f.get("relic_echo_pending", false):
		shelf.add_child(UI.label("首张牌将回响", 12, UI.TEAL))
	fan_zone.add_child(shelf)
	hand_fan = HandFan.new()
	hand_fan.name = "Cards"
	hand_fan.custom_minimum_size.y = HandFan.ROW_HEIGHT
	hand_fan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_fan.drag_allowed = not busy
	hand_fan.active = selected
	hand_fan.chosen.connect(select_card)
	fan_zone.add_child(hand_fan)
	var played := populate_hand(f.hand, f.fused)
	hand_fan.arrange.call_deferred()
	var column := UI.vbox(8)
	column.custom_minimum_size.x = 152
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(column)
	column.add_child(energy_display(f.energy))
	var play_button := button("打出选中牌", "play", play_on_target)
	play_button.disabled = played.is_empty() or not game.can_play(played)
	column.add_child(play_button)
	end_turn_button = button("结束回合  →", "end", finish_turn, 0, true)
	end_turn_button.custom_minimum_size.y = 43
	end_turn_button.disabled = busy
	column.add_child(end_turn_button)
	var help := "拖牌到敌人或工匠出牌，拖到熔合台备料。数字键 1–0 选牌。"
	if not played.is_empty():
		help = "已选 %s · %s" % [played.name, "拖向敌人选择目标" if targets_enemy(played) else "拖向工匠"]
	elif selected_material >= 0:
		help = "已选材料 · 点击熔合台空格放置"
	elif f.get("backpack", false):
		help = "背包生效 · 本场战斗回合结束保留手牌"
	var guidance := UI.label(help, 12, UI.MUTED)
	guidance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guidance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	guidance.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	shelf.add_child(guidance)


func energy_display(current: int) -> PanelContainer:
	var capacity := game.turn_energy()
	var frame := UI.panel(Color("342b22"), Color("6e523b"), 6, 8)
	var row := UI.hbox(5)
	frame.add_child(row)
	row.add_child(UI.label("精力  %d" % current, 15, UI.BRASS))
	row.add_child(UI.spacer())
	for i in capacity:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(9, 9)
		pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pip.add_theme_stylebox_override("panel", UI.box(UI.BRASS if i < current else Color("514132"), Color("886644"), 4))
		row.add_child(pip)
	frame.tooltip_text = "常规回合精力 %d，当前剩余 %d。" % [capacity, current]
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	return frame


func populate_hand(instances: Array, fused: bool, incoming: Array = []) -> Dictionary:
	var positions := {}
	for entry: Dictionary in hand_fan.entries:
		var view: Button = entry.button
		var tween: Tween = entry.get("tween")
		if tween != null:
			tween.kill()
		positions[entry.data.hand] = {"position":view.position, "angle":view.rotation, "scale":view.scale, "size":view.size}
	hand_fan.entries.clear()
	hand_fan.hovered = -1
	hand_fan.pressed_slot = -1
	hand_fan.active = selected
	UI.clear(hand_fan)
	if instances.is_empty() and not busy:
		var empty := UI.label("手牌已空", 14, UI.MUTED)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UI.fill(empty, hand_fan)
	var played := {}
	for i in instances.size():
		var instance: Dictionary = instances[i]
		var data := Cards.data(instance)
		var is_active: bool = selected == instance.uid
		var playable := game.can_play(data)
		var card := UI.card(instance, i, is_active, fused, playable)
		var stageable: bool = not instance.has("result") and not instance.get("temporary", false) and Cards.has_recipe(instance.get("id", ""))
		hand_fan.append_card(card, {"hand":instance.uid, "name":data.name, "stageable":stageable,
			"playable":playable, "targeting":"enemy" if targets_enemy(data) else "self"})
		var earlier: Dictionary = positions.get(instance.uid, {})
		if not earlier.is_empty() and not incoming.has(instance.uid):
			card.position = earlier.position
			card.rotation = earlier.angle
			card.scale = earlier.scale
			card.size = earlier.size
			hand_fan.entries.back()["positioned"] = true
		if incoming.has(instance.uid):
			card.modulate.a = 0.0
		if is_active:
			played = data
	return played


func hand_views(uids: Array) -> Array[Button]:
	var views: Array[Button] = []
	for entry: Dictionary in hand_fan.entries:
		if uids.has(entry.data.hand):
			views.append(entry.button)
	return views


func targets_enemy(card: Dictionary) -> bool:
	if card.has("parts"):
		return card.parts.any(func(part: Dictionary) -> bool: return targets_enemy(part))
	if Cards.block_reduction_percent(card) > 0:
		return true
	for effect: String in ["damage", "weak", "burn", "delay", "poison", "poison_blast", "poison_double", "vulnerable",
		"paralyze", "chain_status", "attack_down", "block_lock", "miss", "oil"]:
		if card.get(effect, 0):
			return true
	return false


func draw_materials() -> void:
	var rack := UI.panel(UI.DEEP, Color("4b4338"), 6, 4)
	tray.add_child(rack)
	var row := UI.hbox(5)
	rack.add_child(row)
	row.add_child(UI.label("材料", 14, UI.BRASS))
	for index in game.state.material_slots.size():
		var slot: Dictionary = game.state.material_slots[index]
		var tile := Drag.new()
		tile.custom_minimum_size = Vector2(47, 29)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.set_meta("action", "material_%d" % index)
		if slot.count > 0:
			var data := Cards.data({"id": slot.material})
			tile.payload = {"material": index}
			tile.ghost_text = data.name
			tile.ghost_panel = UI.box(Color("392b21"), UI.BRASS, 4, 4)
			tile.tooltip_text = "%s ×%d · %s" % [data.name, slot.count, Cards.describe(data)]
			var margin := UI.inset(5, 3)
			UI.fill(margin, tile)
			var stack := UI.hbox(4)
			margin.add_child(stack)
			stack.add_child(UI.illustration(data, Vector2(23, 22)))
			var name_label := UI.label(data.name, 12)
			name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stack.add_child(name_label)
			var amount := UI.label(str(slot.count), 13, UI.BRASS)
			stack.add_child(amount)
			UI.ignore_mouse(margin)
			tile.pressed.connect(select_material.bind(index))
			if selected_material == index:
				tile.add_theme_stylebox_override("normal", UI.box(Color("5f4935"), UI.BRASS, 4, 3))
		else:
			tile.disabled = true
			tile.add_theme_stylebox_override("disabled", UI.box(Color("252526"), Color("514a42"), 4, 2))
		row.add_child(tile)
	var discard := button("丢弃所选", "discard_material", confirm_material_discard, 83)
	discard.disabled = selected_material < 0 or busy
	discard.custom_minimum_size.y = 29
	row.add_child(discard)


func select_material(index: int) -> void:
	if busy:
		return
	selected = -1
	selected_material = -1 if selected_material == index else index
	draw_hand(game.state.fight)


func confirm_material_discard() -> void:
	if busy or selected_material < 0:
		return
	var slot: Dictionary = game.state.material_slots[selected_material]
	var dialog := ask("丢弃 %s ×%d" % [Cards.BOOK[slot.material].name, slot.count])
	dialog.add_child(button("丢弃一份", "discard_one", discard_selected_material.bind(false)))
	dialog.add_child(button("丢弃整格", "discard_all", discard_selected_material.bind(true)))


func discard_selected_material(all: bool) -> void:
	if game.discard_material(selected_material, all):
		selected_material = -1
		close_dialog()
		settle("tile")


func build_intermission() -> void:
	var panel := UI.panel(UI.DEEP, Color("5f5144"), 8, 1)
	panel.clip_contents = true
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(panel)
	var page := Control.new()
	panel.add_child(page)
	var art := TextureRect.new()
	var state: Dictionary = game.state
	var latest := game.node_for(state.path.back()) if not state.path.is_empty() else {}
	var arena: String = latest.get("arena", "gate")
	art.texture = Stage.location_art(arena) if state.screen in ["reward", "relic_reward", "material_reward", "lost", "won"] else Stage.CAMP
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate = Color("8b8177")
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.fill(art, page)
	var shade := ColorRect.new()
	shade.color = Color("13181e48")
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.fill(shade, page)
	var middle := CenterContainer.new()
	UI.fill(middle, page)
	var printed := UI.panel(Color("202528f7"), Color("866849"), 9, 16 if state.screen == "chapter_relic" else 22)
	middle.add_child(printed)
	var boxes := UI.vbox(13)
	printed.add_child(boxes)
	match state.screen:
		"map":
			boxes.add_child(make_route(true))
		"reward":
			boxes.add_child(UI.label("招式牌奖励", 26))
			if state.reward_gold:
				boxes.add_child(UI.label("已获得 %d 金币" % state.reward_gold, 16, UI.BRASS))
			var note := "选一张招式牌，或跳过。"
			if game.must_take_card_reward():
				note = "色欲 · 请选择一张，会额外获得一张相同的升级牌。"
			note += "右键可预览卡牌与淬炼效果。"
			boxes.add_child(UI.label(note, 15, UI.MUTED))
			add_offer(boxes, state.reward, choose_reward, "reward")
			if not game.must_take_card_reward():
				var no_cards: bool = state.reward.is_empty()
				boxes.add_child(button("继续领取" if no_cards else "跳过卡牌", "skip", choose_reward.bind(-1)))
		"material_reward":
			boxes.add_child(UI.label("材料掉落", 27))
			for drop: Dictionary in state.material_reward:
				var material := Cards.data({"id": drop.id})
				var row := UI.hbox(8)
				row.add_child(UI.illustration(material, Vector2(36, 32)))
				row.add_child(UI.label("%s ×%d 已入库" % [material.name, drop.received], 15))
				if drop.received < drop.amount:
					row.add_child(UI.label("背包已满 · 丢弃 ×%d" % (drop.amount - drop.received), 12, UI.COPPER))
				boxes.add_child(row)
			boxes.add_child(button("继续", "take_material_drop", choose_material_reward, 260, true))
		"rest":
			boxes.add_child(UI.label("在余烬旁休整", 27))
			boxes.add_child(UI.label("选一项后继续攀登。", 15, UI.MUTED))
			var heal := button("休息 · 恢复 30% 生命", "heal", choose_rest.bind(-1), 275, true)
			if game.has_relic("pride"):
				heal.text = "休息不可用 · 傲慢"
				heal.disabled = true
			boxes.add_child(heal)
			var upgrade := button("淬炼一张牌", "upgrades", show_upgrade_picker, 275)
			upgrade.disabled = not state.deck.any(func(card: Dictionary) -> bool: return Cards.can_upgrade(card))
			boxes.add_child(upgrade)
			if game.has_relic("gluttony"):
				var feast := button("献出两张牌 · 生命上限 +6", "feast", pick_feast_cards, 275)
				feast.disabled = state.deck.size() < Fight.MIN_DECK + 2
				boxes.add_child(feast)
			else:
				var removal := button("移除一张牌", "remove", func() -> void: show_cards("移除一张牌", state.deck, true), 275)
				removal.disabled = state.deck.size() <= Fight.MIN_DECK
				boxes.add_child(removal)
			var sale_text := "出售一张牌 · 获得 %d 金币" % game.gold_reward(20)
			var sale := button(sale_text, "sell",
				func() -> void: show_deck_picker(sale_text,
					func(_card: Dictionary) -> bool: return true, choose_remove.bind(true), "sell_card"), 275)
			sale.disabled = state.deck.size() <= Fight.MIN_DECK
			boxes.add_child(sale)
			if game.has_relic("pride"):
				boxes.add_child(button("继续攀登", "leave_camp", leave_camp, 275))
		"won", "lost":
			boxes.add_child(UI.label("登顶成功" if state.screen == "won" else "本次攀登结束", 27))
			if state.screen == "lost" and not state.event.is_empty():
				boxes.add_child(UI.label(state.result_text, 15, UI.MUTED))
			boxes.add_child(UI.label("第 %d 层    胜利 %d 场    熔铸 %d 次    金币 %d    宝物 %d 件" %
				[state.floor + 1, state.wins, state.fused, state.gold, state.relics.size() + state.chapter_relics.size()], 15, UI.MUTED))
			boxes.add_child(button("开始新一局", "restart", start_random_game, 260, true))
		_:
			expedition.fill(boxes)


func add_offer(parent: VBoxContainer, choices: Array, choose: Callable, action: String) -> void:
	var row := UI.hbox(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	for i in choices.size():
		var card := UI.card(choices[i], i, false, false, true, false)
		card.set_meta("action", "%s_%d" % [action, i])
		card.pressed.connect(func() -> void: tone("click"))
		card.pressed.connect(choose.bind(i))
		card.gui_input.connect(preview_offer.bind(choices[i]))
		row.add_child(card)


func preview_offer(event: InputEvent, card: Dictionary) -> void:
	if busy or not (event is InputEventMouseButton):
		return
	if event.button_index != MOUSE_BUTTON_RIGHT or not event.pressed:
		return
	var before: Dictionary = card.duplicate(true)
	var view := ask("卡牌预览", Callable(), true)
	if Cards.can_upgrade(before):
		var after: Dictionary = before.duplicate(true)
		after["upgraded"] = true
		view.add_child(RewardCloseup.comparison(before, after))
	else:
		var row := UI.hbox(0)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(RewardCloseup.card_face(before, "已淬炼" if before.get("upgraded", false) else "当前形态",
			UI.BRASS, 250, 158))
		view.add_child(row)
	tone("click")


func choose_material_reward() -> void:
	if expedition.prompt_whetstone():
		return
	game.take_material_reward()
	settle("reward")


func make_route(interactive: bool) -> VBoxContainer:
	var state: Dictionary = game.state
	var view := UI.vbox(0)
	var layout := UI.hbox(14)
	view.add_child(layout)
	var rim := UI.panel(UI.DEEP, UI.LINE, 7, 4)
	rim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(rim)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(664 if interactive else 556, 520 if interactive else 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rim.add_child(scroll)
	var map := RouteMap.new()
	map.configure(state, open_node, game.can_visit, interactive)
	scroll.add_child(map)
	var side := UI.panel(UI.PANEL, UI.LINE, 7, 12)
	side.custom_minimum_size.x = 158
	layout.add_child(side)
	var guide := UI.vbox(9)
	side.add_child(guide)
	guide.add_child(UI.label(Fight.ChapterMap.CHAPTER_LABELS[state.get("chapter", 1)], 13, UI.BRASS))
	guide.add_child(UI.label(Fight.ChapterMap.CHAPTER_NAMES[state.get("chapter", 1)], 17, UI.PAPER))
	guide.add_child(UI.label("下一层" if interactive else "当前楼层", 13, UI.MUTED))
	guide.add_child(UI.label("%02d / %02d" % [state.floor + 1, state.map.size()], 27, UI.PAPER))
	var seed_value: Variant = state.get("map_seed")
	guide.add_child(UI.label("地图种子", 12, UI.MUTED))
	guide.add_child(UI.label(str(seed_value) if seed_value != null else "旧地图 · 无种子", 14, UI.BRASS))
	if seed_value != null:
		guide.add_child(button("复制种子", "copy_seed", func() -> void:
			DisplayServer.clipboard_set(str(seed_value)), 100))
	if interactive:
		var aid := "点击高亮节点前往。"
		if state.shops_visited >= Fight.ChapterMap.SHOP_LIMIT:
			aid += "\n商店造访已用完。"
		guide.add_child(UI.label(aid, 12, UI.BRASS))
	guide.add_child(UI.rule())
	for kind: String in Fight.ChapterMap.TYPES:
		if kind == "chest" and game.has_final_camp():
			continue
		var data: Array = Fight.ChapterMap.TYPES[kind]
		var hue := Color(data[2])
		var key := UI.hbox(9)
		var icon := chip(data[1], hue.darkened(.78), hue.darkened(.45), hue)
		icon.custom_minimum_size = Vector2(28, 27)
		key.add_child(icon)
		key.add_child(UI.label(data[0], 13, UI.MUTED))
		guide.add_child(key)
	center_route.call_deferred(scroll, int(map.y_at(state.floor)))
	return view


func center_route(scroll: ScrollContainer, y: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll) and scroll.is_inside_tree():
		scroll.scroll_vertical = maxi(0, y - int(scroll.size.y * .52))


func ask(title: String, on_dismiss: Callable = Callable(), show_close: bool = true) -> VBoxContainer:
	close_dialog()
	dialog_dismiss = on_dismiss
	root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	front.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	modal = Control.new()
	modal.z_index = 40
	UI.fill(modal, self)
	var shade := ColorRect.new()
	shade.color = Color("0c1116df")
	UI.fill(shade, modal)
	var centering := CenterContainer.new()
	UI.fill(centering, modal)
	var panel := UI.panel(UI.PANEL, Color("907252"), 9, 18)
	panel.custom_minimum_size.x = 760 if title == "工坊路线" else 545
	centering.add_child(panel)
	var body := UI.vbox(12)
	panel.add_child(body)
	var top := UI.hbox()
	var heading_label := UI.label(title, 24)
	heading_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(heading_label)
	top.add_child(UI.spacer())
	if show_close:
		var closer := button("关闭", "close", dismiss_dialog, 59)
		top.add_child(closer)
		focus_modal.call_deferred(closer)
	body.add_child(top)
	body.add_child(UI.rule())
	return body


func focus_modal(control: Control) -> void:
	if is_instance_valid(control) and control.is_inside_tree():
		control.grab_focus()


func close_dialog() -> void:
	if is_instance_valid(modal):
		remove_child(modal)
		modal.queue_free()
		root.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		front.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	modal = null
	dialog_dismiss = Callable()


func dismiss_dialog() -> void:
	var continuation := dialog_dismiss
	close_dialog()
	if continuation.is_valid():
		continuation.call()


func show_route() -> void:
	if not busy:
		ask("工坊路线").add_child(make_route(false))


func show_recipes() -> void:
	if busy:
		return
	var recipes := library.recipe_entries()
	var dialog := ask("已发现配方 · %d" % recipes.size())
	dialog.add_child(UI.label("熔合成功后自动记录。金框为基底，整组可以平移、旋转或镜像。", 14, UI.MUTED))
	var search := LineEdit.new()
	search.placeholder_text = "输入造物、素材名称或形状"
	search.clear_button_enabled = true
	dialog.add_child(search)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(680, 440)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var list := UI.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	fill_recipes(list, recipes, "")
	search.text_changed.connect(func(query: String) -> void: fill_recipes(list, recipes, query))


func fill_recipes(list: VBoxContainer, recipes: Array, query: String) -> void:
	UI.clear(list)
	if recipes.is_empty():
		list.add_child(UI.label("还没有发现配方。试着在熔合台完成一次熔合。", 14, UI.MUTED))
		return
	var keyword := query.strip_edges()
	for record: Dictionary in recipes:
		var names := PackedStringArray()
		for id: String in record.cells.values():
			names.append(Cards.BOOK[id].name)
		if not keyword.is_empty() and not (record.name + record.shape + " ".join(names)).contains(keyword):
			continue
		var panel := UI.panel(UI.PANEL, UI.LINE, 5, 8)
		list.add_child(panel)
		var row := UI.hbox(12)
		panel.add_child(row)
		var grid := GridContainer.new()
		grid.columns = 3
		row.add_child(grid)
		for i in 9:
			var name: String = Cards.BOOK[record.cells[i]].name if record.cells.has(i) else "·"
			var cell := chip(name, Color("5f4935") if i == record.base else Color("292826"),
				UI.BRASS if i == record.base else UI.LINE)
			cell.custom_minimum_size.x = 63
			grid.add_child(cell)
		var text := UI.vbox(6)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		var sample := Cards.craft(record.cells.keys().reduce(func(result: Dictionary, key: int) -> Dictionary:
			result[key] = {"id": record.cells[key]}
			return result, {}), record.base, record.shape)
		text.add_child(UI.label("%s · %s · 基础打出 %d 费" % [record.name, record.shape, sample.cost], 16))
		var illustration := UI.illustration(sample, Vector2(90, 65))
		illustration.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(illustration)
		var details := UI.label(Cards.describe(sample), 13, UI.MUTED)
		details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.add_child(details)
	if list.get_child_count() == 0:
		list.add_child(UI.label("没有匹配的配方。", 14, UI.MUTED))


func show_rules() -> void:
	if busy:
		return
	var view := ask("工坊手册")
	for instruction: String in [
			"出牌　拖动手牌，用箭头瞄准敌人。防御和非指向性技巧可拖向工匠。",
			"备料　选中手牌或材料后点空格，也可以拖入。右键取回台面上的牌。",
			"熔合　仅限命名配方。按相对位置摆放，整组可以平移、旋转或镜像。参与熔合的招式牌进弃牌堆，材料消耗。",
			"五张阵形　十字和斜十字的基底在阵形中心。",
			"材料　同种材料可叠加。熔铸消耗参与材料，战后掉落自动入库。",
			"熔铸　制作花费 0 精力。凑齐配方即可连续熔铸，产物默认立即入手。",
			"造物　纯材料打出 0 费。含招式时取招式卡费的平均值，向上取整，最低 1 费。",
			"路线　沿连线前进。每章第 14 层为篝火，第 15 层为首领；击败第二章 Boss 后通关。问号可能遇到战斗或商店。",
			"宝物　章节开始时三选一。点击顶部的宝物按钮查看效果。",
			"生命　战斗胜利后没有固定回血。可用篝火和宝物的恢复效果补充生命。",
			"意图　敌人上方预告下一次行动。悬停敌人查看每段伤害、次数、附带效果与熔台干扰。",
			"状态栏　悬停角色脚下的图标，查看状态层数、持续时间和效果。",
			"状态　破甲在伤害前按比例削减格挡，贯穿越过格挡。虚弱攻击只造成 75% 伤害，状态不设上限。",
			"中毒　敌方行动前按层数受到伤害，穿过格挡，然后减少 1 层。",
			"火油　目标带油时，普通火焰攻击伤害 ×1.5 并消耗 1 层油；油腻攻击命中带灼烧目标时伤害 ×1.5，否则挂油。",
			"倒刺　本场自动用牌造成的每段伤害追加倒刺值，多次获得可以叠加。",
			"熔台　被摧毁的格子在本场战斗中无法继续存放材料。牌组卡牌数量不设上限。",
			"键盘　1–0 选择手牌，Esc 返回或关闭弹窗，F11 切换全屏。"]:
		view.add_child(UI.label(instruction, 14, UI.MUTED))
	view.add_child(button("重新开始", "confirm", confirm_restart, 115))


func confirm_restart() -> void:
	var view := ask("重新开始攀登？")
	view.add_child(UI.label("开始后会替换当前攀登进度。已解锁的图鉴会保留。", 14, UI.MUTED))
	view.add_child(button("确认重新开始", "restart", start_random_game, 130, true))


func show_log() -> void:
	if busy:
		return
	var view := ask("战斗记录")
	var log: Array = game.state.fight.log
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 290
	view.add_child(scroll)
	var lines := UI.vbox(7)
	scroll.add_child(lines)
	if log.is_empty():
		lines.add_child(UI.label("战斗刚刚开始。", 14, UI.MUTED))
	for entry: String in log:
		lines.add_child(UI.label(entry, 14, UI.MUTED))


func show_draw() -> void:
	var deck: Array = game.state.fight.draw.duplicate()
	deck.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Cards.data(a).name < Cards.data(b).name)
	show_cards("抽牌堆", deck)


func show_cards(title: String, deck: Array, remove: bool = false) -> void:
	if busy:
		return
	var view := ask("%s  ·  %d 张" % [title, deck.size()])
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = clampi(ceili(deck.size() / 2.0) * 58, 54, 350)
	view.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 7)
	scroll.add_child(grid)
	if deck.is_empty():
		grid.add_child(UI.label("这里没有牌。", 14, UI.MUTED))
	for i in deck.size():
		var data := Cards.data(deck[i])
		var title_line: String = data.name if data.kind == "material" else "%s   ·   %d 费" % [data.name, data.cost]
		var text := "%s\n%s" % [title_line, Cards.describe(data)]
		if remove:
			var item := button(text, "remove_%d" % i, choose_remove.bind(i), 250)
			UI.set_card_icon(item, data, 37)
			item.alignment = HORIZONTAL_ALIGNMENT_LEFT
			grid.add_child(item)
		else:
			var cell := UI.panel(Color("242b29"), UI.LINE, 5, 6)
			cell.custom_minimum_size.x = 250
			var row := UI.hbox(7)
			cell.add_child(row)
			row.add_child(UI.illustration(data, Vector2(42, 35)))
			var details := UI.label(text, 13, UI.MUTED)
			details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.add_child(details)
			grid.add_child(cell)


func show_deck_picker(title: String, allowed: Callable, choose: Callable, action: String,
		excluded: int = -1, scroll_y: int = 0) -> void:
	if busy:
		return
	var view := ask(title)
	var scroll := ScrollContainer.new()
	scroll.name = "DeckPicker"
	scroll.custom_minimum_size = Vector2(520, 340)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	view.add_child(scroll)
	var list := UI.vbox(5)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for i in game.state.deck.size():
		var instance: Dictionary = game.state.deck[i]
		if i == excluded or not allowed.call(instance):
			continue
		var data := Cards.data(instance)
		var item := button("%s   ·   %d 费\n%s" % [data.name, data.cost, Cards.describe(data)], "%s_%d" % [action, i], choose.bind(i))
		item.clip_text = true
		item.tooltip_text = Cards.describe(data)
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UI.set_card_icon(item, data, 40)
		list.add_child(item)
	if list.get_child_count() == 0:
		list.add_child(UI.label("没有可选的牌。", 14, UI.MUTED))
	if scroll_y > 0:
		scroll.set_deferred("scroll_vertical", scroll_y)


func show_upgrade_picker(whetstone: bool = false, scroll_y: int = 0) -> void:
	var title := "选牌查看淬炼预览"
	var allowed := func(card: Dictionary) -> bool: return Cards.can_upgrade(card)
	var action := "upgrade"
	if whetstone:
		if not game.state.get("whetstone_pending", false):
			return
		title = "磨刀石碎片 · 选牌查看打磨预览"
		allowed = func(card: Dictionary) -> bool: return Cards.data(card).kind == "attack"
		action = "sharpen"
	elif game.state.screen != "rest":
		return
	show_deck_picker(title, allowed, preview_upgrade.bind(whetstone), action, -1, scroll_y)


func preview_upgrade(index: int, whetstone: bool) -> void:
	if busy or not game.valid_deck_index(index):
		return
	var before: Dictionary = game.state.deck[index].duplicate(true)
	var after: Dictionary
	if whetstone:
		after = game.whetstone_preview(index)
		if after.is_empty():
			return
	else:
		if game.state.screen != "rest" or not Cards.can_upgrade(before):
			return
		after = before.duplicate(true)
		after["upgraded"] = true
	var picker: ScrollContainer = modal.find_child("DeckPicker", true, false) if is_instance_valid(modal) else null
	var back := show_upgrade_picker.bind(whetstone, picker.scroll_vertical if picker else 0)
	var view := ask("打磨预览" if whetstone else "淬炼预览", back, false)
	view.add_child(RewardCloseup.comparison(before, after))
	var actions := UI.hbox(9)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	view.add_child(actions)
	var cancel := button("返回选牌", "upgrade_back", dismiss_dialog, 125)
	actions.add_child(cancel)
	actions.add_child(button("确认打磨" if whetstone else "确认淬炼", "confirm_upgrade",
		confirm_card_upgrade.bind(index, whetstone, before), 155, true))
	focus_modal.call_deferred(cancel)


func confirm_card_upgrade(index: int, whetstone: bool, before: Dictionary) -> void:
	if busy:
		return
	if not game.valid_deck_index(index) or game.state.deck[index] != before:
		dismiss_dialog()
		return
	if not (game.apply_whetstone(index) if whetstone else game.rest(index)):
		dismiss_dialog()
		return
	close_dialog()
	settle("upgrade")
	var view := ask("打磨完成" if whetstone else "淬炼完成", Callable(), false)
	var portrait := RewardCloseup.card_face(game.state.deck[index], "已强化", UI.BRASS, 288, 191, before)
	portrait.name = "UpgradedCard"
	view.add_child(portrait)
	add_closeup_continue(view, "upgrade_done")
	if not fast_mode:
		RewardCloseup.reveal(portrait)


func reveal_acquired_relics(continuation: Callable) -> void:
	if acquired_relics.is_empty():
		continuation.call()
		return
	var id: String = acquired_relics.pop_front()
	var data := Fight.Relics.item(id)
	var accent: Color = data.get("accent", ExpeditionPages.TONES.get(data.tier, UI.BRASS))
	persist()
	tone("reward")
	var view := ask("获得宝物", reveal_acquired_relics.bind(continuation), false)
	var portrait := RewardCloseup.relic(id, accent)
	portrait.name = "AcquiredRelic"
	view.add_child(portrait)
	add_closeup_continue(view, "relic_done")
	if not fast_mode:
		RewardCloseup.reveal(portrait)


func add_closeup_continue(view: VBoxContainer, action: String) -> void:
	var next := button("继续", action, dismiss_dialog, 156, true)
	next.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	view.add_child(next)
	focus_modal.call_deferred(next)


func toggle_sound() -> void:
	sound = not sound
	sound_bank.set_enabled(sound and not fast_mode)
	update_audio_buttons()
	save_audio_settings()
	tone("click")


func toggle_music() -> void:
	music_enabled = not music_enabled
	apply_music_preference()
	update_audio_buttons()
	save_audio_settings()


func apply_music_preference() -> void:
	if fast_mode:
		return
	music_player.stream_paused = not music_enabled
	if music_enabled and not music_player.playing:
		music_player.play()


func update_audio_buttons() -> void:
	sound_button.text = "音效 开" if sound else "音效 关"
	music_button.text = "音乐 开" if music_enabled else "音乐 关"
	front.set_audio(sound, music_enabled)


func save_audio_settings() -> void:
	if fast_mode:
		return
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("audio", "enabled", sound)
	cfg.set_value("audio", "music_enabled", music_enabled)
	cfg.save(SETTINGS)


func new_game() -> void:
	if busy:
		return
	close_dialog()
	var view := ask("新的攀登 · 地图种子")
	view.add_child(UI.label("相同种子会生成相同地图与房间遭遇。留空则随机生成。", 14, UI.MUTED))
	var input := LineEdit.new()
	input.placeholder_text = "输入 1 到 999999999，留空随机"
	input.max_length = 9
	input.custom_minimum_size.y = 38
	view.add_child(input)
	var error := UI.label("", 13, Color("ed846c"))
	view.add_child(error)
	var actions := UI.hbox(8)
	view.add_child(actions)
	actions.add_child(button("随机一个", "random_seed", func() -> void:
		input.text = str(randi_range(1, 999999999))
		input.grab_focus(), 112))
	var start := button("开始攀登", "start_seeded_run", func() -> void: start_seeded_run(input, error), 130, true)
	actions.add_child(start)
	input.text_submitted.connect(func(_text: String) -> void: start_seeded_run(input, error))
	input.grab_focus.call_deferred()


func start_random_game() -> void:
	launch_run(-1)


func launch_run(seed_value: int) -> void:
	if busy:
		return
	close_dialog()
	front.hide()
	root.show()
	current_screen = ""
	acquired_relics.clear()
	game.new_run(seed_value)
	selected = -1
	selected_material = -1
	recipe_index = 0
	settle("route")


func start_seeded_run(input: LineEdit, error: Label) -> void:
	if busy:
		return
	var text := input.text.strip_edges()
	var seed_value := -1
	if not text.is_empty():
		if not text.is_valid_int():
			error.text = "请输入数字种子，或留空随机生成。"
			return
		seed_value = text.to_int()
		if seed_value < 1 or seed_value > 999999999:
			error.text = "种子需在 1–999999999 之间。"
			return
	launch_run(seed_value)


func select_card(uid: int) -> void:
	if busy:
		return
	selected = -1 if uid == selected else uid
	selected_material = -1
	tone("select")
	draw_hand(game.state.fight)


func target_enemy(index: int) -> void:
	if busy:
		return
	var f: Dictionary = game.state.fight
	var pos := game.card_position(f.hand, selected)
	var card := Cards.data(f.hand[pos]) if pos >= 0 else {}
	if not card.is_empty() and game.can_play(card):
		var choices := game.play_choices(selected)
		if not choices.is_empty():
			choose_card_target(index, choices, card.name)
		elif card.get("choice", "") == "copy":
			game.line("%s需要一张可复制的手牌。" % card.name)
			settle()
		else:
			play_card(index)
	elif game.select_target(index):
		settle()


func choose_card_target(target: int, choices: Array, title: String) -> void:
	var dialog := ask(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 280
	dialog.add_child(scroll)
	var list := UI.vbox(5)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for instance: Dictionary in choices:
		var card := Cards.data(instance)
		var item := button("%s   ·   %s" % [card.name, Cards.describe(card)], "choice_%d" % instance.uid,
			play_card.bind(target, instance.uid))
		UI.set_card_icon(item, card)
		list.add_child(item)


func play_card(target: int, choice: int = -1) -> void:
	if not busy and game.play(selected, target, choice):
		close_dialog()
		selected = -1
		animate_then_refresh("play")


func play_on_target() -> void:
	target_enemy(game.state.fight.target)


func pick_tile(index: int) -> void:
	if busy:
		return
	if game.state.fight.board[index].card != null:
		game.state.fight.base = index
		recipe_index = 0
		tone("select")
		settle()
	elif selected >= 0:
		drop_tile({"hand": selected}, index)
	elif selected_material >= 0:
		drop_tile({"material": selected_material}, index)


func drop_tile(data: Dictionary, index: int) -> void:
	if busy:
		return
	var changed := false
	if data.has("material"):
		changed = game.stage_material(data.material, index)
	elif data.has("hand"):
		changed = game.stage(data.hand, index)
	else:
		changed = game.move_tile(data.board, index)
	if changed:
		selected = -1
		selected_material = -1
		recipe_index = 0
		settle("tile")


func return_base() -> void:
	return_tile(game.state.fight.base)


func return_tile(index: int) -> void:
	if not busy and game.unstage(index):
		recipe_index = 0
		settle("tile")


func cycle_recipe() -> void:
	if not busy:
		recipe_index += 1
		tone("tile")
		draw_forge(game.state.fight)


func perform_fuse() -> void:
	if not busy and game.fuse(recipe_choice(game.state.fight)):
		recipe_index = 0
		selected = game.state.fight.last_fuse_uid
		selected_material = -1
		animate_then_refresh("forge")


func finish_turn() -> void:
	if busy:
		return
	var f: Dictionary = game.state.fight
	var limit: int = f.get("retain_hand", 0)
	var eligible: Array = f.hand.filter(func(card: Dictionary) -> bool: return not card.get("temporary", false))
	if limit > 0 and not f.get("backpack", false) and not eligible.is_empty():
		var dialog := ask("选择要保留的手牌")
		dialog.add_child(UI.label("最多保留 %d 张" % limit, 14, UI.MUTED))
		var choices: Array = []
		for instance: Dictionary in eligible:
			var toggle := CheckButton.new()
			toggle.text = Cards.data(instance).name
			toggle.toggled.connect(func(active: bool) -> void:
				if not active:
					choices.erase(instance.uid)
				elif choices.size() < limit:
					choices.append(instance.uid)
				else:
					toggle.set_pressed_no_signal(false))
			dialog.add_child(toggle)
		dialog.add_child(button("确认结束回合", "retain_confirm", submit_turn.bind(choices)))
	else:
		submit_turn([])


func submit_turn(retained: Array) -> void:
	if not busy and game.end_turn(retained):
		close_dialog()
		selected = -1
		selected_material = -1
		recipe_index = 0
		animate_then_refresh("end")


func open_node(id: String) -> void:
	var node := game.node_for(id)
	if game.visit(id):
		animate_then_refresh("shop" if node.get("type", "") == "shop" else "route")


func choose_reward(index: int) -> void:
	if game.reward(index):
		settle("reward")


func choose_rest(index: int) -> void:
	if not busy and game.rest(index):
		close_dialog()
		settle("rest")


func leave_camp() -> void:
	if game.leave_camp():
		settle("route")


func choose_remove(index: int, sell: bool = false) -> void:
	if game.remove_deck_card(index, sell):
		close_dialog()
		settle("gold" if sell else "discard")


func pick_feast_cards() -> void:
	show_deck_picker("暴食 · 选择第一张要献出的牌", func(_card: Dictionary) -> bool: return true,
		pick_second_feast_card, "feast_first")


func pick_second_feast_card(first: int) -> void:
	var name_taken: String = Cards.data(game.state.deck[first]).name
	show_deck_picker("已选%s · 再选一张献出" % name_taken, func(_card: Dictionary) -> bool: return true,
		choose_feast.bind(first), "feast_second", first)


func choose_feast(second: int, first: int) -> void:
	if game.feast_at_camp(first, second):
		close_dialog()
		settle("heal")


func settle(cue: String = "") -> void:
	if not cue.is_empty():
		tone(cue)
	persist()
	refresh()


func animate_then_refresh(cue: String) -> void:
	busy = true
	if is_instance_valid(hand_fan):
		hand_fan.drag_allowed = false
	if is_instance_valid(end_turn_button):
		end_turn_button.disabled = true
	if not cue.is_empty():
		tone(cue)
	persist()
	var pending := game.events.duplicate()
	game.events.clear()
	if not fast_mode:
		for event: Dictionary in pending:
			match event.kind:
				"shuffle": await present_shuffle(event)
				"discard_forge": await present_forge_discard(event)
				"discard_hand": await present_discard(event)
				"draw_hand": await present_draw(event)
				_: await stage.present(event)
	busy = false
	refresh()


func present_forge_discard(event: Dictionary) -> void:
	var discarded: Array[Button] = []
	var cleared: Array[Button] = []
	for index: int in event.tiles:
		discarded.append(forge_tiles[index])
	for index: int in event.materials:
		cleared.append(forge_tiles[index])
	var previous: int = event.discard_count - discarded.size()
	var update_pile := func(arrived: int) -> void:
		discard_pile_button.text = "弃牌 %d" % (previous + arrived)
	await card_transfer.play(discarded, cleared, discard_pile_button, false, update_pile,
		"熔铸 · %d 张招式进入弃牌堆" % discarded.size())


func present_shuffle(event: Dictionary) -> void:
	if event.from_discard:
		draw_pile_button.text = "抽牌 0"
		discard_pile_button.text = "弃牌 %d" % event.count
	else:
		refresh()
		populate_hand([], game.state.fight.fused)
		set_hand_count(0)
		draw_pile_button.text = "抽牌 %d" % event.count
		discard_pile_button.text = "弃牌 0"
		await get_tree().process_frame
	await deck_shuffle.play(draw_pile_button, discard_pile_button, event.count, event.from_discard)
	draw_pile_button.text = "抽牌 %d" % event.count
	discard_pile_button.text = "弃牌 0"


func present_discard(event: Dictionary) -> void:
	var departing := hand_views(event.cards)
	departing.reverse()
	var kept: int = event.hand.size()
	var previous_discard: int = event.discard_count - event.cards.size()
	await card_transfer.play(departing, hand_views(event.expired), discard_pile_button, false, func(count: int) -> void:
		discard_pile_button.text = "弃牌 %d" % (previous_discard + count)
		set_hand_count(kept + event.cards.size() - count))
	populate_hand(event.hand, game.state.fight.fused)
	hand_fan.arrange()
	set_hand_count(kept)
	discard_pile_button.text = "弃牌 %d" % event.discard_count


func present_draw(event: Dictionary) -> void:
	populate_hand(event.hand, game.state.fight.fused, event.cards)
	hand_fan.arrange()
	var previous_hand: int = event.hand.size() - event.cards.size()
	var previous_draw: int = event.draw_count + event.cards.size()
	set_hand_count(previous_hand)
	draw_pile_button.text = "抽牌 %d" % previous_draw
	discard_pile_button.text = "弃牌 %d" % event.discard_count
	await card_transfer.play(hand_views(event.cards), [], draw_pile_button, true, func(count: int) -> void:
		draw_pile_button.text = "抽牌 %d" % (previous_draw - count)
		set_hand_count(previous_hand + count))


func set_hand_count(count: int) -> void:
	hand_count.text = "%d / %d" % [count, game.hand_limit()]


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or busy:
		return
	if event.keycode == KEY_ESCAPE and is_instance_valid(modal):
		dismiss_dialog()
		get_viewport().set_input_as_handled()
		return
	if front.visible:
		if event.keycode == KEY_ESCAPE and front.page == "gallery":
			leave_gallery()
			get_viewport().set_input_as_handled()
		return
	if current_screen != "battle" or is_instance_valid(modal):
		if event.keycode == KEY_ESCAPE:
			show_main_menu()
		return
	if event.keycode == KEY_ESCAPE and (selected >= 0 or selected_material >= 0):
		selected = -1
		selected_material = -1
		draw_hand(game.state.fight)
		get_viewport().set_input_as_handled()
	elif event.keycode >= KEY_0 and event.keycode <= KEY_9 and not event.ctrl_pressed and not event.alt_pressed:
		var index: int = (event.keycode - KEY_0 + 9) % 10
		if index < game.state.fight.hand.size():
			select_card(game.state.fight.hand[index].uid)
			get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE:
		show_main_menu()
		get_viewport().set_input_as_handled()


func show_melt_arts() -> void:
	if busy:
		return
	var view := ask("熔炉秘术")
	var f: Dictionary = game.state.fight
	var blocked := not game.melt_blocker().is_empty()
	var has_card := game.equipment_card_index(selected) >= 0
	var gear := button("熔装 · 选中手牌 · %d 精力" % game.equipment_cost(), "melt_equipment", confirm_melt.bind("equipment"))
	gear.disabled = blocked or not has_card or f.energy < game.equipment_cost() or game.state.equipment.size() >= 3 or game.state.deck.size() <= Fight.MIN_DECK
	gear.tooltip_text = "把所选手牌从牌组移除，制作永久装备。每局最多三件。"
	if game.state.melt_equipment_blocked:
		gear.disabled = true
		gear.text = "熔装 · 工匠的遗书已封闭"
	view.add_child(gear)
	var blood := button("熔血 · 失去 10 生命", "melt_blood", confirm_melt.bind("blood"))
	blood.disabled = blocked or game.state.hp <= 20 or f.get("blood_melt_used", false)
	blood.tooltip_text = "重摆台面并抽 2 张牌。每场一次，要求生命高于 20。"
	view.add_child(blood)
	var self_cast := button("熔我 · 生命低于 20", "melt_self", confirm_melt.bind("self"))
	self_cast.disabled = blocked or game.state.hp >= 20 or f.get("self_used", false)
	self_cast.tooltip_text = "临时提高生命、精力、伤害与手牌。" if game.has_relic("self_melt_seal") else "临时提高生命、精力、伤害与手牌，本章剩余时间封闭熔炉。"
	view.add_child(self_cast)
	if blocked:
		view.add_child(UI.label(game.melt_blocker(), 13, UI.TEAL))
	if not game.state.equipment.is_empty():
		for item: Dictionary in game.state.equipment:
			var effect: String = {"attack": "每回合首击伤害", "defense": "每回合开始格挡",
				"skill": "每回合额外抽牌", "poison": "攻击附加中毒"}[item.kind]
			var row := UI.hbox(8)
			row.add_child(UI.illustration(Cards.data(item.source), Vector2(37, 29)))
			row.add_child(UI.label("%s · %s +%d" % [item.name, effect, item.value], 14, UI.BRASS))
			view.add_child(row)


func confirm_melt(kind: String) -> void:
	var names := {"equipment": "熔装", "blood": "熔血", "self": "熔我"}
	var prompts := {"equipment": "花费 %d 精力，把选中的牌永久制成装备。" % game.equipment_cost(),
		"blood": "失去 10 生命，收回能取回的台面牌，并抽 2 张。",
		"self": "本回合强化生命、精力和伤害。每场可发动一次。" if game.has_relic("self_melt_seal") else
			"本回合强化生命、精力和伤害。发动后，本章剩余的熔铸权限会关闭。"}
	var view := ask(names[kind])
	view.add_child(UI.label(prompts[kind], 14, UI.MUTED))
	view.add_child(button("确认" + names[kind], "confirm_melt", perform_melt.bind(kind), 125, true))


func perform_melt(kind: String) -> void:
	if busy:
		return
	var changed := false
	match kind:
		"equipment": changed = game.melt_equipment(selected)
		"blood": changed = game.melt_blood()
		"self": changed = game.melt_self()
	if changed:
		close_dialog()
		selected = -1
		selected_material = -1
		recipe_index = 0
		animate_then_refresh("forge")
