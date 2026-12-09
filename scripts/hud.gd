extends Node
## ---------------------------------------------------------------------------
## HUD — постоянный интерфейс игры (Autoload "HUD", сцена hud.tscn).
##
## Живёт между всеми комнатами и умеет:
##   * показывать сообщения (строка статуса);
##   * показывать инвентарь и дневник;
##   * открывать модальные панели: кодовый замок и панель последовательности;
##   * виньетку (атмосфера) и затемнение/fade при переходах;
##   * финальный экран.
##
## К нему обращаются из любого места: HUD.show_message(...), HUD.open_number_pad(...).
## ---------------------------------------------------------------------------

@onready var _vignette: ColorRect = $Vignette/Rect
@onready var _fade: ColorRect = $Fade/Rect

@onready var _message_label: Label = $UILayer/MessagePanel/MessageLabel
@onready var _items_box: HBoxContainer = $UILayer/InventoryPanel/HBox/ItemsBox

@onready var _journal_button: Button = $UILayer/JournalButton
@onready var _journal_panel: PanelContainer = $UILayer/JournalPanel
@onready var _journal_entries: VBoxContainer = $UILayer/JournalPanel/VBox/Scroll/Entries
@onready var _journal_close: Button = $UILayer/JournalPanel/VBox/CloseButton

@onready var _modal_panel: PanelContainer = $UILayer/ModalPanel
@onready var _modal_vbox: VBoxContainer = $UILayer/ModalPanel/ModalVBox

@onready var _hover_label: Label = $UILayer/HoverLabel

@onready var _ending: Control = $UILayer/EndingOverlay
@onready var _ending_title: Label = $UILayer/EndingOverlay/VBox/EndingTitle
@onready var _ending_text: Label = $UILayer/EndingOverlay/VBox/EndingText
@onready var _restart_button: Button = $UILayer/EndingOverlay/VBox/RestartButton

# Состояние модального окна (чтобы не ловить переменные цикла в лямбдах).
var _pad_code: String = ""
var _pad_entered: String = ""
var _pad_display: Label
var _pad_success: Callable

var _seq_correct: Array[int] = []
var _seq_pressed: Array[int] = []
var _seq_buttons: Array[Button] = []
var _seq_success: Callable

## Панель перехода: список пунктов и обработчик выбора (дверь-проводник).
var _choice_options: Array = []
var _choice_pick: Callable

# --- Подсказки и выход из головоломки -------------------------------------
## Перезарядка подсказки после использования — 2 минуты.
const HINT_COOLDOWN := 120.0

@onready var _hint_button: Button = $UILayer/HintButton

var _timer: Timer
var _active_puzzle: String = ""
var _active_hint: String = ""
var _modal_hint: Label = null
var _hint_cooldown: float = 0.0


func _ready() -> void:
	GameManager.message_requested.connect(show_message)
	GameManager.inventory_changed.connect(_refresh_inventory)
	GameManager.journal_changed.connect(_refresh_journal)
	GameManager.game_ended.connect(_on_game_ended)

	_journal_button.pressed.connect(_toggle_journal)
	_journal_close.pressed.connect(_toggle_journal)
	_restart_button.pressed.connect(_on_restart)

	_journal_panel.visible = false
	_modal_panel.visible = false
	_ending.visible = false
	_hover_label.visible = false

	# Секундный таймер: считает время, проведённое в головоломке.
	_timer = Timer.new()
	_timer.wait_time = 1.0
	_timer.timeout.connect(_on_puzzle_tick)
	add_child(_timer)

	GameManager.flag_changed.connect(func(_f: String, _v: Variant) -> void: _refresh_journal())
	Settings.changed.connect(_on_settings_changed)
	_ensure_speedrun_label()

	_refresh_inventory()
	_refresh_journal()


func _process(_delta: float) -> void:
	if _hover_label.visible:
		var mouse := get_viewport().get_mouse_position()
		var limit := get_viewport().get_visible_rect().size - _hover_label.size - Vector2(12, 12)
		_hover_label.position = (mouse + Vector2(18, 18)).clamp(Vector2.ZERO, limit)
	if _speedrun_label != null:
		_speedrun_label.visible = _in_game() and Settings.speedrun_timer
		if _speedrun_label.visible:
			_speedrun_label.text = "⏱ " + GameManager.format_run_time()
	_update_flashlight_beam()


# --- Сообщения ------------------------------------------------------------
func show_message(text: String) -> void:
	_message_label.text = text


# --- Наведение ------------------------------------------------------------
func show_hover(text: String) -> void:
	if text == "":
		return
	_hover_label.text = text
	_hover_label.visible = true


func hide_hover() -> void:
	_hover_label.visible = false


## Открыта ли сейчас головоломка (Monster ждёт, пока игрок её закроет).
func is_modal_open() -> bool:
	return _modal_panel.visible


## Показан ли финальный экран (после него визиты монстра не нужны).
func is_ending_shown() -> bool:
	return _ending.visible


## Показать/спрятать игровой интерфейс: в меню и в катсценах он не нужен.
func set_gameplay_ui_visible(on: bool) -> void:
	for node_name: String in ["MessagePanel", "InventoryPanel", "JournalButton"]:
		var node := $UILayer.get_node_or_null(node_name)
		if node is CanvasItem:
			(node as CanvasItem).visible = on
	if not on:
		for node_name: String in ["JournalPanel", "ModalPanel", "HoverLabel", "HintButton"]:
			var node := $UILayer.get_node_or_null(node_name)
			if node is CanvasItem:
				(node as CanvasItem).visible = false


# --- Инвентарь ------------------------------------------------------------
## Предмет, выбранный для соединения с другим предметом.
var _selected_item: String = ""


func _refresh_inventory() -> void:
	_clear(_items_box)
	if GameManager.inventory.is_empty():
		_items_box.add_child(_label("пусто", 16, Color(0.8, 0.78, 0.7)))
		return
	for item_id: String in GameManager.inventory:
		var b := Button.new()
		var prefix := "▸ " if item_id == _selected_item else ""
		b.text = prefix + GameManager.item_name(item_id)
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_on_item_pressed.bind(item_id))
		_items_box.add_child(b)


## Первый клик по предмету — выбрать, второй по другому — попробовать соединить.
func _on_item_pressed(item_id: String) -> void:
	Sfx.play("click")

	if _selected_item == item_id:
		_selected_item = ""
		GameManager.show_message(GameManager.item_desc(item_id))
		_refresh_inventory()
		return

	if _selected_item == "":
		_selected_item = item_id
		GameManager.show_message(
			GameManager.item_desc(item_id) + "  (выбрано — нажмите другой предмет, чтобы соединить)"
		)
		_refresh_inventory()
		return

	var first := _selected_item
	_selected_item = ""
	var result := GameManager.combine_items(first, item_id)
	if result == "":
		GameManager.show_message(
			"%s и %s не соединяются." % [GameManager.item_name(first), GameManager.item_name(item_id)]
		)
	else:
		Sfx.play("correct", -6.0)
		GameManager.show_message(result)
	_refresh_inventory()


# --- Дневник --------------------------------------------------------------
func _toggle_journal() -> void:
	Sfx.play("click")
	_journal_panel.visible = not _journal_panel.visible


func _refresh_journal() -> void:
	var j_title := Settings.tr_text(
		"Дневник (%d)   записки %d/%d",
		"Journal (%d)   notes %d/%d"
	)
	_journal_button.text = j_title % [
		GameManager.journal.size(), GameManager.notes_found(), GameManager.notes_total()
	]
	_clear(_journal_entries)

	# --- Истинный эпилог после всех концовок (#63).
	if GameManager.has_true_epilogue():
		_journal_entries.add_child(_label(
			GameManager.TRUE_EPILOGUE_TITLE, 19, Color(0.98, 0.9, 0.65), 640.0
		))
		_journal_entries.add_child(_label(
			GameManager.TRUE_EPILOGUE_TEXT, 16, Color(0.9, 0.86, 0.74), 640.0
		))
		_journal_entries.add_child(HSeparator.new())

	# --- Схема дома: какие комнаты уже открыты и где игрок сейчас.
	_append_house_map()
	_journal_entries.add_child(HSeparator.new())

	# Собранные записи по id — чтобы разложить их по порядку записок дома.
	var found: Dictionary = {}
	for entry: Dictionary in GameManager.journal:
		found[str(entry.get("id", ""))] = entry

	# --- Записки дома: что уже прочитано, а что ещё ждёт в комнатах.
	_journal_entries.add_child(_label(
		Settings.tr_text("ЗАПИСКИ ДОМА — %d из %d", "HOUSE NOTES — %d of %d") % [
			GameManager.notes_found(), GameManager.notes_total()
		],
		18, Color(0.95, 0.9, 0.72), 640.0
	))
	for note_id: String in GameManager.NOTE_IDS:
		if found.has(note_id):
			var note: Dictionary = found[note_id]
			_journal_entries.add_child(_label(
				"• " + str(note.get("title", "")), 17, Color(0.9, 0.86, 0.74), 640.0
			))
			_journal_entries.add_child(_label(
				str(note.get("text", "")), 15, Color(0.78, 0.76, 0.7), 640.0
			))
		else:
			_journal_entries.add_child(_label(
				Settings.tr_text("• — ещё не найдено —", "• — not found yet —"),
				16, Color(0.52, 0.5, 0.48), 640.0
			))
	_journal_entries.add_child(HSeparator.new())

	# --- Всё остальное, что записалось по ходу игры (правила, подсказки).
	_journal_entries.add_child(_label(
		Settings.tr_text("ПРОЧИЕ ЗАПИСИ", "OTHER ENTRIES"), 18, Color(0.9, 0.86, 0.72), 640.0
	))
	if GameManager.journal.is_empty():
		_journal_entries.add_child(_label(
			Settings.tr_text("Пока пусто...", "Empty so far..."), 18, Color(0.8, 0.78, 0.7)
		))
		return
	for entry: Dictionary in GameManager.journal:
		var title := _label(str(entry.get("title", "")), 20, Color(0.95, 0.9, 0.75), 640.0)
		_journal_entries.add_child(title)
		var body := _label(str(entry.get("text", "")), 17, Color(0.85, 0.82, 0.75), 640.0)
		_journal_entries.add_child(body)
		_journal_entries.add_child(HSeparator.new())


## Схема дома в дневнике: показывает все 12 комнат и отмечает посещённые.
func _append_house_map() -> void:
	_journal_entries.add_child(_label(
		Settings.tr_text(
			"СХЕМА ДОМА — обход %d из %d" % [GameManager.rooms_visited_count(), GameManager.HOUSE_ROOMS.size()],
			"HOUSE MAP — explored %d of %d" % [GameManager.rooms_visited_count(), GameManager.HOUSE_ROOMS.size()]
		),
		18, Color(0.95, 0.9, 0.72), 640.0
	))
	var current_id := ""
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene != null and scene.scene_file_path != "":
		current_id = scene.scene_file_path.get_file().get_basename()

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 6)
	_journal_entries.add_child(grid)

	for room_info: Dictionary in GameManager.HOUSE_ROOMS:
		var rid := str(room_info.get("id", ""))
		var visited := GameManager.has_flag("visited_" + rid)
		var rname := str(room_info.get("en" if Settings.language == "en" else "ru", rid))
		var mark := "◈ " if rid == current_id else ("■ " if visited else "□ ")
		var label_text := mark + (rname if visited or rid == current_id else "???")
		var col := Color(0.98, 0.92, 0.72) if rid == current_id else (
			Color(0.84, 0.82, 0.76) if visited else Color(0.46, 0.45, 0.43)
		)
		grid.add_child(_label(label_text, 15, col, 195.0))


# --- Модальная панель: кодовый замок --------------------------------------
## Открыть ввод числового кода. on_success вызовется при верном коде.
func open_number_pad(
	title: String,
	code: String,
	on_success: Callable,
	hint: String = "",
	puzzle_id: String = ""
) -> void:
	_close_modal()
	_pad_code = code
	_pad_entered = ""
	_pad_success = on_success

	_modal_vbox.add_child(_label(title, 22, Color(0.95, 0.9, 0.75)))

	_pad_display = _label("", 32, Color(0.95, 0.85, 0.6))
	_pad_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pad_display.custom_minimum_size = Vector2(280, 46)
	_modal_vbox.add_child(_pad_display)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal_vbox.add_child(grid)

	for digit: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0", "OK"]:
		var b := Button.new()
		b.text = digit
		b.custom_minimum_size = Vector2(80, 54)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(_on_pad_button.bind(digit))
		grid.add_child(b)

	_finish_modal(hint, puzzle_id)


func _on_pad_button(digit: String) -> void:
	if digit == "C":
		_pad_entered = ""
		_pad_display.text = ""
		return

	if digit == "OK":
		if _pad_entered == _pad_code:
			Sfx.play("correct")
			var cb := _pad_success
			_close_modal()
			cb.call()
		else:
			Sfx.play("error")
			_pad_entered = ""
			_pad_display.text = "неверно"
		return

	if _pad_entered.length() < _pad_code.length():
		_pad_entered += digit
		Sfx.play("click", -16.0)
	_pad_display.text = _pad_entered


# --- Модальная панель: последовательность ---------------------------------
## Панель с кнопками options; нужно нажать в порядке correct (индексы).
func open_sequence(
	title: String,
	options: Array,
	correct: Array,
	on_success: Callable,
	hint: String = "",
	puzzle_id: String = ""
) -> void:
	_close_modal()
	_seq_correct = []
	for c: int in correct:
		_seq_correct.append(c)
	_seq_pressed.clear()
	_seq_buttons.clear()
	_seq_success = on_success

	_modal_vbox.add_child(_label(title, 22, Color(0.95, 0.9, 0.75)))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_modal_vbox.add_child(row)

	for i: int in options.size():
		var b := Button.new()
		b.text = str(options[i])
		b.custom_minimum_size = Vector2(76, 76)
		b.add_theme_font_size_override("font_size", 30)
		b.pressed.connect(_on_seq_button.bind(i))
		row.add_child(b)
		_seq_buttons.append(b)

	_finish_modal(hint, puzzle_id)


func _on_seq_button(index: int) -> void:
	_seq_pressed.append(index)
	Sfx.play("click", -12.0)
	_seq_buttons[index].disabled = true

	if _seq_pressed.size() < _seq_correct.size():
		return

	if _seq_pressed == _seq_correct:
		Sfx.play("correct")
		var cb := _seq_success
		_close_modal()
		cb.call()
	else:
		Sfx.play("error")
		_seq_pressed.clear()
		for b: Button in _seq_buttons:
			b.disabled = false


# --- Модальная панель: список переходов (дверь-проводник) -----------------
## Панель со списком пунктов: клик по пункту вызывает on_pick(подпись пункта).
func open_choice_list(title: String, options: Array, on_pick: Callable, hint: String = "") -> void:
	_close_modal()
	_choice_options = options.duplicate()
	_choice_pick = on_pick

	_modal_vbox.add_child(_label(title, 22, Color(0.95, 0.9, 0.75)))

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_modal_vbox.add_child(list)

	for i: int in _choice_options.size():
		var b := Button.new()
		b.text = str(_choice_options[i])
		b.custom_minimum_size = Vector2(360, 44)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_on_choice_button.bind(i))
		list.add_child(b)

	# Это не головоломка: кнопка подсказки здесь только мешала бы.
	_finish_modal(hint, "hub_door", false)


func _on_choice_button(index: int) -> void:
	if index < 0 or index >= _choice_options.size():
		return
	var picked: Variant = _choice_options[index]
	var cb := _choice_pick
	Sfx.play("door")
	_close_modal()
	cb.call(picked)


func _close_modal() -> void:
	_clear(_modal_vbox)
	_modal_panel.visible = false
	_active_puzzle = ""
	_active_hint = ""
	_modal_hint = null
	if _hint_button != null:
		_hint_button.visible = false
	# Таймер не глушим, пока идёт перезарядка подсказки.
	if _timer != null and _hint_cooldown <= 0.0:
		_timer.stop()


## Дополнить модалку подсказкой и кнопкой выхода, показать и запустить таймер.
## allow_hint = false — панель без головоломки (например, список переходов).
func _finish_modal(hint: String, puzzle_id: String, allow_hint: bool = true) -> void:
	_modal_hint = _label("", 17, Color(0.95, 0.85, 0.55), 380.0)
	_modal_hint.visible = false
	_modal_vbox.add_child(_modal_hint)

	var exit_button := Button.new()
	exit_button.text = "Выйти"
	exit_button.custom_minimum_size = Vector2(150, 42)
	exit_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	exit_button.pressed.connect(_on_exit_pressed)
	_modal_vbox.add_child(exit_button)

	_modal_panel.visible = true
	_start_puzzle(puzzle_id, hint)

	# Подсказка в правом нижнем углу доступна сразу (если не отключена в меню).
	if not _hint_button.pressed.is_connected(_on_hint_pressed):
		_hint_button.pressed.connect(_on_hint_pressed)
	_hint_button.visible = allow_hint and Settings.hints_enabled
	_refresh_hint_button()
	_timer.start()


func _on_exit_pressed() -> void:
	Sfx.play("click")
	_close_modal()


func _start_puzzle(puzzle_id: String, hint: String) -> void:
	_active_puzzle = puzzle_id
	_active_hint = hint


## Вид кнопки подсказки: обычный или с обратным отсчётом перезарядки.
func _refresh_hint_button() -> void:
	if _hint_button == null:
		return
	if _hint_cooldown > 0.0:
		var total := int(_hint_cooldown)
		var minutes := int(total / 60.0)
		_hint_button.disabled = true
		_hint_button.text = "Подсказка (%d:%02d)" % [minutes, total % 60]
	else:
		_hint_button.disabled = false
		_hint_button.text = "Подсказка"


## Нажатие «Подсказка»: показать и уйти на перезарядку 2 минуты.
func _on_hint_pressed() -> void:
	if _hint_cooldown > 0.0 or _active_hint == "":
		return

	_show_hint()
	# Подсказка ломает достижение «Своим умом» — счётчик ведёт GameManager.
	GameManager.note_hint_used()
	_hint_cooldown = HINT_COOLDOWN
	_refresh_hint_button()
	_timer.start()
	Sfx.play("correct", -6.0)
	GameManager.show_message("Подсказка: " + _active_hint)


func _on_puzzle_tick() -> void:
	# Тикает только перезарядка подсказки.
	if _hint_cooldown <= 0.0:
		if not _modal_panel.visible:
			_timer.stop()
		return

	_hint_cooldown = maxf(0.0, _hint_cooldown - 1.0)
	_refresh_hint_button()
	if _hint_cooldown <= 0.0 and not _modal_panel.visible:
		_timer.stop()


func _show_hint() -> void:
	if _modal_hint == null:
		return
	_modal_hint.text = "Подсказка: " + _active_hint
	_modal_hint.visible = true


## ESC: закрыть головоломку или дневник, иначе — открыть паузу.
## Плюс горячие клавиши (#93): J — дневник, 1–9 — выбор предмета инвентаря.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and _in_game() and not _ending.visible:
			if handle_hotkey(ke.keycode):
				get_viewport().set_input_as_handled()
				return

	if not event.is_action_pressed("ui_cancel"):
		return

	if _pause_layer != null and _pause_layer.visible:
		_close_pause()
		get_viewport().set_input_as_handled()
	elif _modal_panel.visible:
		_close_modal()
		get_viewport().set_input_as_handled()
	elif _journal_panel.visible:
		_journal_panel.visible = false
		get_viewport().set_input_as_handled()
	elif _in_game() and not _ending.visible:
		_open_pause()
		get_viewport().set_input_as_handled()


# --- Экран паузы ----------------------------------------------------------
var _pause_layer: CanvasLayer = null
var _pause_info: Label = null
var _pause_diff: Button = null
var _pause_lang: Button = null
var _credits_button: Button = null
var _speedrun_label: Label = null
var _ending_stats: Label = null
var _flashlight_ring: Node2D = null


## Обработать нажатие горячей клавиши (#93): J — дневник, 1..9 — слот инвентаря.
func handle_hotkey(keycode: int) -> bool:
	if keycode == KEY_J:
		_toggle_journal()
		return true
	if keycode >= KEY_1 and keycode <= KEY_9:
		var slot: int = keycode - KEY_1
		if slot >= 0 and slot < GameManager.inventory.size():
			_on_item_pressed(GameManager.inventory[slot])
			return true
	return false


## Режим «Фонарик / луч вокруг курсора» (#83).
func _ensure_flashlight_beam() -> void:
	if _flashlight_ring != null:
		return
	_flashlight_ring = Node2D.new()
	_flashlight_ring.name = "FlashlightBeam"
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i: int in 24:
		var ang := TAU * float(i) / 24.0
		pts.append(Vector2(cos(ang), sin(ang)) * 130.0)
	ring.polygon = pts
	ring.color = Color(1.0, 0.96, 0.84, 0.14)
	_flashlight_ring.add_child(ring)
	_flashlight_ring.visible = false
	$UILayer.add_child(_flashlight_ring)


func _update_flashlight_beam() -> void:
	_ensure_flashlight_beam()
	var active := _in_game() and Settings.flashlight_mode
	_flashlight_ring.visible = active
	if active and get_viewport() != null:
		_flashlight_ring.position = get_viewport().get_mouse_position()
		apply_darkness_fear(0.82)


func _ensure_speedrun_label() -> void:
	if _speedrun_label != null:
		return
	_speedrun_label = _label("⏱ 00:00.0", 19, Color(0.92, 0.88, 0.74))
	_speedrun_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_speedrun_label.offset_left = 22.0
	_speedrun_label.offset_top = 84.0
	_speedrun_label.offset_right = 210.0
	_speedrun_label.offset_bottom = 114.0
	_speedrun_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speedrun_label.visible = false
	$UILayer.add_child(_speedrun_label)


func _on_settings_changed() -> void:
	_refresh_journal()
	_refresh_pause()
	if _restart_button != null:
		_restart_button.text = Settings.tr_text("Сыграть ещё раз", "Play Again")
	if _credits_button != null:
		_credits_button.text = Settings.tr_text("ТИТРЫ", "CREDITS")


## Идёт ли игра: в меню и катсценах игровой интерфейс спрятан.
func _in_game() -> bool:
	var panel := $UILayer.get_node_or_null("MessagePanel")
	return panel is CanvasItem and (panel as CanvasItem).visible


func _open_pause() -> void:
	_ensure_pause()
	_refresh_pause()
	_pause_layer.visible = true
	get_tree().paused = true
	Sfx.play("click", -12.0)


func _close_pause() -> void:
	if _pause_layer != null:
		_pause_layer.visible = false
	get_tree().paused = false


func _refresh_pause() -> void:
	if _pause_diff != null:
		_pause_diff.text = Settings.tr_text("СЛОЖНОСТЬ: ", "DIFFICULTY: ") + Settings.difficulty_name()
	if _pause_lang != null:
		_pause_lang.text = Settings.tr_text("ЯЗЫК: РУССКИЙ (RU)", "LANGUAGE: ENGLISH (EN)")
	if _pause_info != null:
		_pause_info.text = (
			Settings.difficulty_description()
			+ "\n"
			+ Settings.tr_text(
				"Прогресс сохраняется сам — «Продолжить» в меню вернёт вас сюда.",
				"Progress saves automatically — 'Continue' in the menu brings you back here."
			)
		)


func _cycle_difficulty() -> void:
	Settings.set_difficulty((Settings.difficulty + 1) % 4)
	Settings.save()
	_refresh_pause()


func _cycle_language() -> void:
	Settings.toggle_language()
	Settings.save()
	_refresh_pause()


## Выйти в меню, запомнив текущую комнату.
func _to_menu() -> void:
	get_tree().paused = false
	_pause_layer.visible = false

	var current := get_tree().current_scene
	if current != null and current.scene_file_path != "":
		GameManager.save_game(current.scene_file_path)

	await fade_out(0.4)
	get_tree().change_scene_to_file("res://scenes/main.tscn")


## Экран паузы строится кодом — сцену HUD править не нужно.
func _ensure_pause() -> void:
	if _pause_layer != null:
		return

	# Пока игра на паузе, именно HUD должен ловить ESC.
	process_mode = Node.PROCESS_MODE_ALWAYS

	_pause_layer = CanvasLayer.new()
	_pause_layer.layer = 28
	_pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_pause_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.offset_left = -240.0
	box.offset_right = 240.0
	box.offset_top = -220.0
	box.offset_bottom = 220.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	_pause_layer.add_child(box)

	var title := _label("ПАУЗА", 34, Color(0.95, 0.92, 0.85))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_pause_info = _label("", 15, Color(0.78, 0.76, 0.7), 440.0)
	_pause_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_pause_info)

	box.add_child(_pause_button("ПРОДОЛЖИТЬ", _close_pause))
	_pause_diff = _pause_button("СЛОЖНОСТЬ", _cycle_difficulty)
	box.add_child(_pause_diff)
	_pause_lang = _pause_button("ЯЗЫК: РУССКИЙ (RU)", _cycle_language)
	box.add_child(_pause_lang)
	box.add_child(_pause_button("ДОСТИЖЕНИЯ", _show_achievements))
	box.add_child(_pause_button("В МЕНЮ", _to_menu))

	_pause_layer.visible = false


func _pause_button(text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(470, 44)
	button.add_theme_font_size_override("font_size", 18)
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.pressed.connect(func() -> void:
		Sfx.play("click")
		handler.call()
	)
	return button


# --- Титры ----------------------------------------------------------------
## Кнопка «ТИТРЫ» на финальном экране (создаётся кодом).
func _ensure_credits_button() -> void:
	if _credits_button != null:
		return
	var box := _ending.get_node_or_null("VBox")
	if box == null:
		return

	_credits_button = Button.new()
	_credits_button.text = Settings.tr_text("ТИТРЫ", "CREDITS")
	_credits_button.custom_minimum_size = Vector2(220, 40)
	_credits_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_credits_button.add_theme_font_size_override("font_size", 17)
	_credits_button.pressed.connect(_show_credits)
	box.add_child(_credits_button)


func _show_credits() -> void:
	Sfx.play("click")
	_ending.visible = false
	get_tree().change_scene_to_file("res://scenes/credits.tscn")


# --- Достижения -----------------------------------------------------------
var _achievements_button: Button = null
var _achievements_layer: CanvasLayer = null
var _achievements_list: VBoxContainer = null
var _achievements_count: Label = null
var _ending_image: TextureRect = null


## Кнопка «ДОСТИЖЕНИЯ» на финальном экране (создаётся кодом).
func _ensure_achievements_button() -> void:
	if _achievements_button != null:
		_achievements_button.text = Settings.tr_text("ДОСТИЖЕНИЯ (%d/%d)", "ACHIEVEMENTS (%d/%d)") % [
			GameManager.achievements_unlocked(), GameManager.achievements_total()
		]
		return
	var box := _ending.get_node_or_null("VBox")
	if box == null:
		return

	_achievements_button = Button.new()
	_achievements_button.text = Settings.tr_text("ДОСТИЖЕНИЯ (%d/%d)", "ACHIEVEMENTS (%d/%d)") % [
		GameManager.achievements_unlocked(), GameManager.achievements_total()
	]
	_achievements_button.custom_minimum_size = Vector2(240, 40)
	_achievements_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_achievements_button.add_theme_font_size_override("font_size", 17)
	_achievements_button.pressed.connect(_show_achievements)
	box.add_child(_achievements_button)


## Список достижений: открытые отмечены галочкой, закрытые — тусклые и без спойлеров.
func _show_achievements() -> void:
	Sfx.play("click")
	_ensure_achievements_layer()
	_clear(_achievements_list)

	for id: String in GameManager.ACHIEVEMENTS:
		var data: Dictionary = GameManager.ACHIEVEMENTS[id]
		var done: bool = GameManager.has_achievement(id)
		_achievements_list.add_child(_label(
			("✓  " if done else "·  ") + str(data.get("name", id)),
			20,
			Color(0.95, 0.9, 0.72) if done else Color(0.55, 0.53, 0.5),
			620.0
		))
		_achievements_list.add_child(_label(
			"      " + str(data.get("desc", "")),
			16,
			Color(0.8, 0.78, 0.7) if done else Color(0.45, 0.44, 0.42),
			620.0
		))

	_achievements_count.text = Settings.tr_text("Открыто %d из %d", "Unlocked %d of %d") % [
		GameManager.achievements_unlocked(), GameManager.achievements_total()
	]
	_achievements_layer.visible = true


## Экран достижений строится кодом — сцену HUD править не нужно.
func _ensure_achievements_layer() -> void:
	if _achievements_layer != null:
		return

	_achievements_layer = CanvasLayer.new()
	_achievements_layer.layer = 29
	_achievements_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_achievements_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.9)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_achievements_layer.add_child(dim)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.offset_left = -330.0
	box.offset_right = 330.0
	box.offset_top = -280.0
	box.offset_bottom = 280.0
	box.add_theme_constant_override("separation", 8)
	_achievements_layer.add_child(box)

	var title := _label("ДОСТИЖЕНИЯ", 32, Color(0.95, 0.92, 0.85))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_achievements_count = _label("", 16, Color(0.8, 0.78, 0.7), 640.0)
	_achievements_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_achievements_count)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640.0, 360.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)

	_achievements_list = VBoxContainer.new()
	_achievements_list.custom_minimum_size = Vector2(620.0, 0.0)
	_achievements_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_achievements_list)

	box.add_child(_pause_button("ЗАКРЫТЬ", func() -> void: _achievements_layer.visible = false))

	_achievements_layer.visible = false


# --- Атмосфера и переходы (включая сужение экрана от боязни темноты) ------
var _base_vig_strength: float = 0.85
var _base_vig_inner: float = 0.35
var _base_vig_outer: float = 0.85


func set_vignette(strength: float, inner: float = 0.35, outer: float = 0.85) -> void:
	_base_vig_strength = strength
	_base_vig_inner = inner
	_base_vig_outer = outer
	_apply_vignette_values(strength, inner, outer)


## Боязнь темноты: чем дольше стоишь во мраке, тем сильнее сжимаются края экрана.
func apply_darkness_fear(exposure: float) -> void:
	var k := clampf(exposure, 0.0, 1.0)
	var s := clampf(_base_vig_strength + k * 0.25, 0.0, 1.0)
	var inn := maxf(0.08, _base_vig_inner - k * 0.19)
	var out := maxf(0.32, _base_vig_outer - k * 0.34)
	_apply_vignette_values(s, inn, out)


func _apply_vignette_values(strength: float, inner: float, outer: float) -> void:
	var mat := _vignette.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("inner", inner)
	mat.set_shader_parameter("outer", outer)


func fade_out(duration: float = 0.4) -> void:
	_fade.visible = true
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, duration)
	await tween.finished


func fade_in(duration: float = 0.5) -> void:
	_fade.visible = true
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 0.0, duration)
	await tween.finished
	_fade.visible = false


# --- Финал (с карточкой статистики забега) --------------------------------
func _on_game_ended(title: String, text: String) -> void:
	_ending_title.text = title
	_ending_text.text = text
	_ensure_ending_stats()
	_ensure_credits_button()
	_ensure_achievements_button()
	_ensure_ending_image()

	if _ending_stats != null:
		_ending_stats.text = GameManager.build_stats_summary()

	# У каждого финала своя картинка; у поимки её нет — остаётся только текст.
	var image_path := GameManager.ending_image
	if _ending_image != null:
		_ending_image.visible = image_path != ""
		if image_path != "":
			_ending_image.texture = load(image_path)

	_ending.visible = true


func _ensure_ending_stats() -> void:
	if _ending_stats != null:
		return
	var box := _ending.get_node_or_null("VBox")
	if box == null:
		return
	_ending_stats = _label("", 15, Color(0.84, 0.8, 0.68), 640.0)
	_ending_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_ending_stats)


## Картинка концовки. Создаётся кодом и вставляется над названием.
func _ensure_ending_image() -> void:
	if _ending_image != null:
		return
	var box := _ending.get_node_or_null("VBox")
	if box == null:
		return

	_ending_image = TextureRect.new()
	_ending_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ending_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_ending_image.custom_minimum_size = Vector2(560.0, 220.0)
	_ending_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_ending_image)
	box.move_child(_ending_image, 0)


func _on_restart() -> void:
	Sfx.play("click")
	GameManager.reset()
	GameManager.reset_counters()
	Monster.reset()   # иначе после поимки монстр так и остался бы «поймавшим»
	Walker.reset()
	Ambience.reset()
	_ending.visible = false
	get_tree().change_scene_to_file("res://scenes/rooms/chamber.tscn")


# --- Мелкие помощники -----------------------------------------------------
## Создать Label. min_width > 0 включает перенос строк и задаёт ширину.
func _label(text: String, size: int, color: Color = Color(1, 1, 1), min_width: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if min_width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(min_width, 0)
	return l


func _clear(container: Node) -> void:
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


# --- Скример (разный у ОНО и у Ходка) -------------------------------------
const FACE := preload("res://assets/generated/mono_face.png")
const WALKER_FACE := preload("res://assets/generated/mono_walker_face_flat.png")

var _jumpscare: CanvasLayer = null
var _jumpscare_face: TextureRect = null
var last_jumpscare_kind: String = "monster"


## Показать скример: лицо влетает в экран, трясётся и наклоняется.
## kind = "monster" (ОНО) или "walker" (узкое бледное лицо Ходка).
func jumpscare(kind: String = "monster") -> void:
	_ensure_jumpscare()
	last_jumpscare_kind = kind
	_jumpscare_face.texture = WALKER_FACE if kind == "walker" else FACE
	_jumpscare.visible = true

	# Крутим и масштабируем вокруг центра экрана, иначе лицо уедет за край.
	_jumpscare_face.position = Vector2.ZERO
	_jumpscare_face.pivot_offset = get_viewport().get_visible_rect().size * 0.5
	_jumpscare_face.rotation = 0.0
	_jumpscare_face.scale = Vector2.ONE

	# Наезд: лицо резко влетает в экран и не отпускает до конца.
	var punch := create_tween()
	punch.tween_property(_jumpscare_face, "scale", Vector2(1.34, 1.34), 0.12)
	punch.tween_property(_jumpscare_face, "scale", Vector2(1.24, 1.24), 0.3)

	# Тряска: мелкая дрожь плюс редкие сильные рывки — дёргается неровно.
	var shake := create_tween()
	for i: int in 30:
		var power := 62.0 if i % 6 == 0 else 26.0
		shake.tween_property(
			_jumpscare_face, "position",
			Vector2(randf_range(-power, power), randf_range(-power, power)), 0.035
		)

	# Кадр кренится из стороны в сторону, будто картинку вырывает из рук.
	var tilt := create_tween()
	for i: int in 12:
		tilt.tween_property(_jumpscare_face, "rotation", randf_range(-0.06, 0.06), 0.06)
	tilt.tween_property(_jumpscare_face, "rotation", 0.0, 0.08)

	await get_tree().create_timer(1.75).timeout
	_jumpscare.visible = false
	_jumpscare_face.position = Vector2.ZERO
	_jumpscare_face.rotation = 0.0
	_jumpscare_face.scale = Vector2.ONE


func _ensure_jumpscare() -> void:
	if _jumpscare != null:
		return

	_jumpscare = CanvasLayer.new()
	_jumpscare.layer = 30
	add_child(_jumpscare)

	_jumpscare_face = TextureRect.new()
	_jumpscare_face.texture = FACE
	_jumpscare_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_jumpscare_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_jumpscare_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_jumpscare_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_jumpscare.add_child(_jumpscare_face)

	_jumpscare.visible = false