extends Node
## ---------------------------------------------------------------------------
## GameManager — глобальные данные игры (Autoload "GameManager").
##
## Хранит:
##   * inventory — предметы, которые несёт игрок;
##   * flags     — словарь флагов прогресса ("code_solved", "lights_on"...);
##   * journal   — записи дневника, которые игрок нашёл.
##
## Ничего не знает про UI: только меняет данные и шлёт сигналы, на которые
## подписан HUD (см. hud.gd). Это позволяет объектам комнат не знать друг
## о друге — они общаются через флаги и сигналы менеджера.
## ---------------------------------------------------------------------------

# --- Сигналы --------------------------------------------------------------
signal inventory_changed
signal journal_changed
signal flag_changed(flag: String, value: Variant)
signal message_requested(text: String)
signal game_ended(title: String, text: String)

# --- Описание предметов ---------------------------------------------------
const ITEM_DATA := {
	"key_1": {
		"name": "Ключ №1",
		"desc": "Небольшой латунный ключ с гравировкой «I». Похоже, от сундука.",
	},
	"main_key": {
		"name": "Главный ключ",
		"desc": "Тяжёлый кованый ключ. Единственный, что подходит к двери комнаты.",
	},
	"fuse": {
		"name": "Предохранитель",
		"desc": "Керамический предохранитель. В коридоре как раз не хватает одного в щитке.",
	},
	"wrench": {
		"name": "Гаечный ключ",
		"desc": "Разводной ключ. Таким отворачивают вентили на трубах в подвале.",
	},
	"crowbar": {
		"name": "Лом",
		"desc": "Тяжёлый ржавый лом. Им можно поддеть прибитую крышку сундука.",
	},
	"hatch_key": {
		"name": "Ключ от люка",
		"desc": "Небольшой ключ с биркой «ЛЮК». Найден в сундуке на чердаке.",
	},
	"kerosene": {
		"name": "Канистра керосина",
		"desc": "Тяжёлая жестяная канистра. Пахнет так, что слезятся глаза.",
	},
	"matches": {
		"name": "Коробок спичек",
		"desc": "Почти полный коробок. Спички отсырели по краям, но середина сухая.",
	},
	"rope": {
		"name": "Верёвка",
		"desc": "Крепкая верёвка, свёрнутая в бухту. Сама по себе ничего не держит.",
	},
	"hook": {
		"name": "Железный крюк",
		"desc": "Тяжёлый крюк с кольцом. В одиночку бесполезен.",
	},
	"hook_rope": {
		"name": "Крюк с верёвкой",
		"desc": "Крюк, крепко привязанный к верёвке. Таким можно зацепиться за край и залезть наверх.",
	},
	"locket": {
		"name": "Медальон Лизы",
		"desc": "Маленький медальон Лизы Вороновой. Внутри — прядь детских волос, перевязанная лентой.",
	},
	"tri_key_1": {
		"name": "Железный ключ I",
		"desc": "Короткий бородчатый ключ с насечкой «I». Один из трёх ключей от сундука в прихожей.",
	},
	"tri_key_2": {
		"name": "Железный ключ II",
		"desc": "Тяжёлый ключ с двумя насечками «II». Найден в радиорубке под крышей.",
	},
	"tri_key_3": {
		"name": "Железный ключ III",
		"desc": "Холодный мокрый ключ с тремя насечками «III», поднятый со дна колодца.",
	},
	"master_seal": {
		"name": "Ключ Хозяина",
		"desc": "Длинный парадный ключ Архипа Воронова с гнездом под медальон дочери.",
	},
	"sealed_locket_key": {
		"name": "Ключ с медальоном",
		"desc": "Парадный ключ Архипа Воронова со вставленным медальоном Лизы. Открывает парадную дверь.",
	},
	"chess_knight": {
		"name": "Белый конь",
		"desc": "Костяная шахматная фигура белого коня, найденная на дне слива в прачечной.",
	},
	"photo_piece_1": {
		"name": "Обрывок фото (левый верх)",
		"desc": "Угол старого снимка: плечо мужчины в строгом сюртуке и подпись «Архип Воронов, 1889».",
	},
	"photo_piece_2": {
		"name": "Обрывок фото (правый верх)",
		"desc": "Угол снимка: высокий дверной проём и часы, застывшие на 03:25.",
	},
	"photo_piece_3": {
		"name": "Обрывок фото (левый низ)",
		"desc": "Нижний край снимка: маленькая девочка Лиза держит музыкальную шкатулку.",
	},
	"photo_piece_4": {
		"name": "Обрывок фото (правый низ)",
		"desc": "Четвёртый кусок снимка: на обороте рукой Архипа выведено «Дом никого не отпустит, 1974».",
	},
	"family_photo": {
		"name": "Семейный снимок Вороновых",
		"desc": "Склеенная из четырёх кусков фотография: хозяин Архип Воронов и его дочь Лиза.",
	},
	"dollhouse_key": {
		"name": "Крошечный ключик",
		"desc": "Миниатюрный ключик из кукольного домика — копии этого особняка.",
	},
	"master_ring": {
		"name": "Перстень Хозяина",
		"desc": "Тяжёлый серебряный перстень Архипа Воронова. Тот, кто наденет его в кресле под портретом, сам станет Хозяином дома.",
	},
	"lift_crank": {
		"name": "Заводная рукоятка",
		"desc": "Тяжёлая рукоятка с квадратным гнездом. Такие ставят на ворот лифта и на колодезный ворот.",
	},
}

## Микро-флэшбэки при первом взятии сюжетных реликвий (#64).
const RELIC_FLASHBACKS := {
	"locket": "«Вспышка памяти: тонкие детские пальцы защёлкивают крышку медальона и прячут его в шкатулку — \"Папа сказал не выходить из комнаты…\"»",
	"master_seal": "«Вспышка памяти: тяжёлые шаги Архипа Воронова по прихожей — он запирает парадную дверь на три замка изнутри».",
	"sealed_locket_key": "«Вспышка памяти: Лиза тихо смеётся за дверью — \"Ты нашёл нас обоих\"».",
	"master_ring": "«Вспышка памяти: холодный голос из портретной рамы — \"Дом не терпит пустоты. Сядь в кресло, и тени станут слушать тебя\"».",
	"family_photo": "«Вспышка памяти: вспышка старого магниевого фотоаппарата. Архип и Лиза смотрят прямо в объектив — 1889–1974».",
}

# --- Данные ---------------------------------------------------------------
var inventory: Array[String] = []
var flags: Dictionary = {}
var journal: Array[Dictionary] = []
var _journal_ids: Dictionary = {}
## Последний сработавший микро-флэшбэк реликвии.
var last_flashback: String = ""


## Полный сброс (новая игра).
func reset() -> void:
	inventory.clear()
	flags.clear()
	journal.clear()
	_journal_ids.clear()
	last_flashback = ""
	inventory_changed.emit()
	journal_changed.emit()


# --- Инвентарь ------------------------------------------------------------
func has_item(item_id: String) -> bool:
	return inventory.has(item_id)


func add_item(item_id: String) -> void:
	if inventory.has(item_id):
		return
	inventory.append(item_id)
	if RELIC_FLASHBACKS.has(item_id):
		last_flashback = str(RELIC_FLASHBACKS[item_id])
		add_journal("flashback_" + item_id, "Воспоминание: " + item_name(item_id), last_flashback)
	inventory_changed.emit()


func remove_item(item_id: String) -> void:
	if not inventory.has(item_id):
		return
	inventory.erase(item_id)
	inventory_changed.emit()


func item_name(item_id: String) -> String:
	return ITEM_DATA.get(item_id, {}).get("name", item_id)


func item_desc(item_id: String) -> String:
	return ITEM_DATA.get(item_id, {}).get("desc", "Обычный предмет.")


# --- Флаги прогресса ------------------------------------------------------
func set_flag(flag: String, value: Variant = true) -> void:
	if flags.get(flag, null) == value:
		return
	flags[flag] = value
	flag_changed.emit(flag, value)


func has_flag(flag: String) -> bool:
	return bool(flags.get(flag, false))


# --- Дневник --------------------------------------------------------------
## Добавить запись в дневник (повторные id игнорируются).
func add_journal(id: String, title: String, text: String) -> void:
	if _journal_ids.has(id):
		return
	_journal_ids[id] = true
	journal.append({"id": id, "title": title, "text": text})
	journal_changed.emit()


func has_journal(id: String) -> bool:
	return _journal_ids.has(id)


# --- Сообщения и финал ----------------------------------------------------
func show_message(text: String) -> void:
	message_requested.emit(text)


## Картинка финального экрана ("" — подберётся по названию концовки).
var ending_image: String = ""

const ENDING_CARDS := {
	"ПОБЕГ": "res://assets/generated/mono_escape_outside.png",
	"ПОБЕГ ЧЕРЕЗ ДЫМОХОД": "res://assets/generated/mono_end_chimney.png",
	"ВЫ ПОНЯЛИ, ЧЕЙ ЭТО ДОМ": "res://assets/generated/mono_end_truth.png",
	"ПАРАДНАЯ ДВЕРЬ": "res://assets/generated/mono_end_front_door.png",
	"НОВЫЙ ХОЗЯИН ДОМА": "res://assets/generated/mono_end_new_master.png",
	"ПЕПЕЛ": "res://assets/generated/mono_end_ashes.png",
}


func end_game(title: String, text: String, image: String = "") -> void:
	ending_image = image if image != "" else str(ENDING_CARDS.get(title, ""))
	if ENDING_CARDS.has(title):
		check_ending_achievements(title)
	game_ended.emit(title, text)


# --- Катсцены -------------------------------------------------------------
## Какую катсцену проиграть при следующей смене сцены ("" — никакую).
var pending_cutscene: String = ""
## Текст финала, который катсцена покажет после последнего кадра.
var pending_ending_title: String = ""
var pending_ending_text: String = ""


## Запустить катсцену. Что делать после неё, она решает сама.
func play_cutscene(cutscene_name: String, ending_title: String = "", ending_text: String = "") -> void:
	pending_cutscene = cutscene_name
	pending_ending_title = ending_title
	pending_ending_text = ending_text
	get_tree().change_scene_to_file("res://scenes/cutscene.tscn")


# --- Сохранение прогресса -------------------------------------------------
const SAVE_PATH := "user://save.cfg"

## Есть ли сохранённая игра.
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Сохранить прогресс. scene_path — комната, в которой игрок сейчас.
func save_game(scene_path: String) -> void:
	if scene_path == "":
		return
	var config := ConfigFile.new()
	config.set_value("game", "scene", scene_path)
	config.set_value("game", "inventory", inventory)
	config.set_value("game", "flags", flags)
	config.set_value("game", "journal", journal)
	config.save(SAVE_PATH)


## Загрузить прогресс. Возвращает сцену, с которой продолжать ("" — не вышло).
func load_game() -> String:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return ""

	reset()

	var items: Array = config.get_value("game", "inventory", [])
	for item: Variant in items:
		add_item(str(item))

	flags = config.get_value("game", "flags", {})

	var entries: Array = config.get_value("game", "journal", [])
	for entry: Variant in entries:
		var data: Dictionary = entry
		add_journal(str(data.get("id", "")), str(data.get("title", "")), str(data.get("text", "")))

	flag_changed.emit("", null)
	return str(config.get_value("game", "scene", "res://scenes/rooms/chamber.tscn"))


## Стереть сохранение (новая игра).
func clear_save() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))


# --- Записки дома (коллекция) ---------------------------------------------
## Какие записи считаются «записками дома» — их счётчик виден в дневнике.
const NOTE_IDS := [
	"note", "house_year", "portrait", "study_clock", "backwards_note",
	"attic_code", "valve_note", "cipher_key", "jar_word", "backwards_code",
	"girl_rhythm", "radio_whisper_note", "well_plaque", "cabinet_code",
]


func notes_total() -> int:
	return NOTE_IDS.size()


func notes_found() -> int:
	var found := 0
	for note_id: String in NOTE_IDS:
		if has_journal(note_id):
			found += 1
	return found


## Собрал ли игрок все записки (это открывает главный финал).
func all_notes_found() -> bool:
	return notes_found() >= notes_total()


# --- Комбинирование предметов ---------------------------------------------
## Что с чем соединяется. Ключ — два id через "+" (по алфавиту).
const COMBINATIONS := {
	"hook+rope": {
		"result": "hook_rope",
		"text": "Вы привязали крюк к верёвке. Получилась «кошка» — такой можно зацепиться за край.",
	},
	"locket+master_seal": {
		"result": "sealed_locket_key",
		"text": "Медальон лёг в пустое гнездо на кольце парадного ключа. Щёлкнула скрытая пружина.",
	},
}


## Соединить два предмета. Возвращает текст результата или "" — не соединяются.
func combine_items(first: String, second: String) -> String:
	if first == "" or second == "" or first == second:
		return ""

	var pair := _pair_key(first, second)
	if not COMBINATIONS.has(pair):
		return ""

	var data: Dictionary = COMBINATIONS[pair]
	remove_item(first)
	remove_item(second)
	add_item(str(data.get("result", "")))
	return str(data.get("text", "Получилось что-то новое."))


func _pair_key(first: String, second: String) -> String:
	var parts: Array[String] = [first, second]
	parts.sort()
	return parts[0] + "+" + parts[1]


# --- Достижения ------------------------------------------------------------
## За что игрок получает достижение. Открытые живут в отдельном файле и
## НЕ стираются новой игрой: это память обо всех забегах, а не о текущем.
const ACHIEVEMENTS := {
	"hiding": {
		"name": "Тише воды",
		"desc": "Переждать визит ОНО в укрытии.",
	},
	"walker_escaped": {
		"name": "Разминулись",
		"desc": "Уйти в другую комнату, когда Ходок уже вошёл в вашу.",
	},
	"nursery": {
		"name": "Её комната",
		"desc": "Найти детскую за подполом и завести шкатулку.",
	},
	"no_hints": {
		"name": "Своим умом",
		"desc": "Дойти до финала, ни разу не открыв подсказку.",
	},
	"never_caught": {
		"name": "Ни разу не попавшись",
		"desc": "Дожить до финала, не попавшись ни ОНО, ни Ходоку.",
	},
	"all_notes": {
		"name": "Прочитано всё",
		"desc": "Собрать все записки дома.",
	},
	"chimney": {
		"name": "Через дым",
		"desc": "Уйти из дома через дымоход.",
	},
	"front_door": {
		"name": "Через парадную дверь",
		"desc": "Открыть сундук с тремя замками и выйти через парадную дверь с медальоном.",
	},
	"new_master": {
		"name": "Новый Хозяин дома",
		"desc": "Сесть в кресло Архипа Воронова на втором этаже с его перстнем и остаться навсегда.",
	},
	"ashes": {
		"name": "Пепел",
		"desc": "Сжечь дом дотла и уйти в ночь.",
	},
	"speedrun": {
		"name": "Быстрее тени",
		"desc": "Выбраться из дома быстрее чем за 4 минуты.",
	},
}

## Все 16 комнат дома — для схемы в дневнике и статистики обхода.
const HOUSE_ROOMS := [
	{"id": "chamber", "ru": "Комната", "en": "Chamber", "floor": "1 этаж"},
	{"id": "corridor", "ru": "Коридор", "en": "Corridor", "floor": "1 этаж"},
	{"id": "vestibule", "ru": "Прихожая", "en": "Vestibule", "floor": "1 этаж"},
	{"id": "lift_shaft", "ru": "Шахта лифта", "en": "Lift Shaft", "floor": "1–2 этаж"},
	{"id": "upper_landing", "ru": "Холл 2-го этажа", "en": "2nd Floor Hall", "floor": "2 этаж"},
	{"id": "music_parlor", "ru": "Музыкальная гостиная", "en": "Music Parlor", "floor": "2 этаж"},
	{"id": "study", "ru": "Кабинет", "en": "Study", "floor": "1 этаж"},
	{"id": "hideout", "ru": "Тайник за шкафом", "en": "Hideout", "floor": "1 этаж"},
	{"id": "pantry", "ru": "Кладовая", "en": "Pantry", "floor": "1 этаж"},
	{"id": "attic", "ru": "Чердак", "en": "Attic", "floor": "Верх"},
	{"id": "radio_room", "ru": "Радиорубка", "en": "Radio Room", "floor": "Верх"},
	{"id": "basement", "ru": "Подвал", "en": "Basement", "floor": "Низ"},
	{"id": "laundry", "ru": "Прачечная", "en": "Laundry", "floor": "Низ"},
	{"id": "subcellar", "ru": "Подпол", "en": "Subcellar", "floor": "Низ"},
	{"id": "nursery", "ru": "Детская", "en": "Nursery", "floor": "Низ"},
	{"id": "well_yard", "ru": "Колодезный двор", "en": "Well Yard", "floor": "Двор"},
]

## Текст Истинного эпилога (#63): открывается, когда игрок увидел основные концовки.
const TRUE_EPILOGUE_TITLE := "ИСТИННЫЙ ЭПИЛОГ — СЕМЬЯ ВОРОНОВЫХ (1889–1974)"
const TRUE_EPILOGUE_TEXT := (
	"Архип Воронов построил этот дом в 1889 году как крепость без единого лишнего выхода. "
	+ "Когда в 1974 году его дочь Лиза тяжело заболела, он запер парадную дверь на три замка, "
	+ "остановил часы в кабинете на 03:25 и поклялся, что никто и никогда не покинет эти стены. "
	+ "С тех пор дом искал нового жильца — пока вы не собрали всю правду до последней строчки."
)

const ACHIEVEMENTS_PATH := "user://achievements.cfg"

## Открытые достижения: id -> true.
var achievements: Dictionary = {}
## Открытые за всё время концовки: title -> true.
var endings_unlocked: Dictionary = {}
## Сколько раз за ЭТОТ забег просили подсказку, сколько раз попались, сколько раз прятались и сколько секунд длится забег.
var hints_used: int = 0
var times_caught: int = 0
var times_hidden: int = 0
var run_time: float = 0.0
var _run_active: bool = false


func _ready() -> void:
	load_achievements()


func _process(delta: float) -> void:
	if not _run_active:
		return
	var scene := get_tree().current_scene
	if scene != null and scene.scene_file_path.begins_with("res://scenes/rooms/"):
		run_time += delta


## Открыть достижение. true — если оно открылось впервые.
func unlock_achievement(id: String) -> bool:
	if achievements.has(id):
		return false
	achievements[id] = true
	save_achievements()
	Sfx.play("achievement", -4.0)

	var data: Dictionary = ACHIEVEMENTS.get(id, {})
	show_message("Достижение: «%s». %s" % [
		str(data.get("name", id)), str(data.get("desc", ""))
	])
	return true


## Сбросить все открытые достижения и концовки (#99).
func reset_achievements() -> void:
	achievements.clear()
	endings_unlocked.clear()
	if FileAccess.file_exists(ACHIEVEMENTS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ACHIEVEMENTS_PATH))


## Открыт ли Истинный эпилог после концовок (#63).
func has_true_epilogue() -> bool:
	return endings_unlocked.size() >= 3 or has_flag("true_epilogue_unlocked")


func has_achievement(id: String) -> bool:
	return achievements.has(id)


## Сколько достижений открыто (считаем только те, что есть в списке).
func achievements_unlocked() -> int:
	var count := 0
	for id: String in ACHIEVEMENTS:
		if achievements.has(id):
			count += 1
	return count


func achievements_total() -> int:
	return ACHIEVEMENTS.size()


## Новый забег: счётчики обнуляются, уже открытые достижения остаются.
func reset_counters() -> void:
	hints_used = 0
	times_caught = 0
	times_hidden = 0
	run_time = 0.0
	_run_active = true


## За этот забег просили подсказку (ломает достижение «Своим умом»).
func note_hint_used() -> void:
	hints_used += 1


## За этот забег игрока поймали (ломает достижение «Ни разу не попавшись»).
func note_caught() -> void:
	times_caught += 1


## Игрок спрятался в укрытии — для финальной статистики.
func note_hidden() -> void:
	times_hidden += 1


## Сколько комнат из 12 игрок посетил за текущий забег.
func rooms_visited_count() -> int:
	var c := 0
	for room_info: Dictionary in HOUSE_ROOMS:
		if has_flag("visited_" + str(room_info.get("id", ""))):
			c += 1
	return c


## Форматировать секунды забега как ММ:СС.Д.
func format_run_time() -> String:
	var total := maxf(0.0, run_time)
	var mins := int(total / 60.0)
	var secs := int(total) % 60
	var tenths := int(fmod(total, 1.0) * 10.0)
	return "%02d:%02d.%d" % [mins, secs, tenths]


## Сводка статистики забега для финального экрана.
func build_stats_summary() -> String:
	if Settings.language == "en":
		return "Run stats — Time: %s | Rooms: %d/%d | Hidden: %d | Hints: %d | Notes: %d/%d | Endings: %d/4" % [
			format_run_time(), rooms_visited_count(), HOUSE_ROOMS.size(),
			times_hidden, hints_used, notes_found(), notes_total(), endings_unlocked.size()
		]
	return "Статистика забега — Время: %s | Комнаты: %d/%d | Прятки: %d | Подсказки: %d | Записки: %d/%d | Концовки: %d/4" % [
		format_run_time(), rooms_visited_count(), HOUSE_ROOMS.size(),
		times_hidden, hints_used, notes_found(), notes_total(), endings_unlocked.size()
	]


## Что игрок заслужил своим прохождением — проверяем на финальном экране.
func check_ending_achievements(ending_title: String) -> void:
	_run_active = false
	if ending_title != "" and ending_title != "ОНО НАШЛО ВАС":
		endings_unlocked[ending_title] = true
		save_achievements()
	if hints_used == 0:
		unlock_achievement("no_hints")
	if times_caught == 0:
		unlock_achievement("never_caught")
	if all_notes_found():
		unlock_achievement("all_notes")
	if ending_title == "ПОБЕГ ЧЕРЕЗ ДЫМОХОД":
		unlock_achievement("chimney")
	if ending_title == "ПАРАДНАЯ ДВЕРЬ":
		unlock_achievement("front_door")
	if ending_title == "НОВЫЙ ХОЗЯИН ДОМА":
		unlock_achievement("new_master")
	if ending_title == "ПЕПЕЛ":
		unlock_achievement("ashes")
	if run_time > 0.0 and run_time <= 240.0 and ending_title != "ОНО НАШЛО ВАС":
		unlock_achievement("speedrun")


func save_achievements() -> void:
	var config := ConfigFile.new()
	for id: String in achievements:
		config.set_value("achievements", id, true)
	for ending_id: String in endings_unlocked:
		config.set_value("endings", ending_id, true)
	config.save(ACHIEVEMENTS_PATH)


func load_achievements() -> void:
	var config := ConfigFile.new()
	if config.load(ACHIEVEMENTS_PATH) != OK:
		return
	for key: Variant in config.get_section_keys("achievements"):
		achievements[str(key)] = true
	if config.has_section("endings"):
		for key: Variant in config.get_section_keys("endings"):
			endings_unlocked[str(key)] = true