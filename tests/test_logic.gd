extends Node
## Тесты логики игры (для инструмента run_tests).
## Проверяют GameManager и загрузку всех сцен.

func test_inventory() -> void:
	GameManager.reset()
	assert(not GameManager.has_item("key_1"))

	GameManager.add_item("key_1")
	assert(GameManager.has_item("key_1"))
	assert(GameManager.item_name("key_1") == "Ключ №1")

	GameManager.remove_item("key_1")
	assert(not GameManager.has_item("key_1"))


func test_flags() -> void:
	GameManager.reset()
	assert(not GameManager.has_flag("code_solved"))

	GameManager.set_flag("code_solved")
	assert(GameManager.has_flag("code_solved"))

	GameManager.set_flag("code_solved", false)
	assert(not GameManager.has_flag("code_solved"))


func test_journal_deduplicates() -> void:
	GameManager.reset()
	GameManager.add_journal("a", "Заголовок", "Текст")
	GameManager.add_journal("a", "Заголовок", "Текст")
	assert(GameManager.journal.size() == 1)
	assert(GameManager.has_journal("a"))


func test_all_scenes_load() -> void:
	var paths := [
		"res://scenes/main.tscn",
		"res://scenes/hud.tscn",
		"res://scenes/rooms/chamber.tscn",
		"res://scenes/rooms/corridor.tscn",
		"res://scenes/rooms/basement.tscn",
		"res://scenes/rooms/study.tscn",
		"res://scenes/rooms/attic.tscn",
		"res://scenes/rooms/pantry.tscn",
		"res://scenes/rooms/hideout.tscn",
		"res://scenes/rooms/subcellar.tscn",
	]
	for path: String in paths:
		assert(load(path) != null, "Не загрузилась сцена: " + path)


func test_chamber_structure() -> void:
	GameManager.reset()
	var packed: PackedScene = load("res://scenes/rooms/chamber.tscn")
	var room: Node = packed.instantiate()
	for name: String in ["WallLock", "Chest", "Door", "Note", "Painting", "SecretBox"]:
		assert(room.get_node_or_null(name) != null, "Нет узла " + name)
	room.free()


func test_room_gate_targets() -> void:
	GameManager.reset()
	var packed: PackedScene = load("res://scenes/rooms/chamber.tscn")
	var room: Node = packed.instantiate()
	var door: Node = room.get_node("Door")
	assert(door.required_item == "main_key")
	assert(door.target_scene == "res://scenes/rooms/corridor.tscn")
	room.free()


## Сквозная цепочка первой комнаты: код -> ящик -> сундук.
func test_chamber_chain() -> void:
	GameManager.reset()
	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)   # _ready срабатывает сразу при добавлении в дерево

	var box: Node = room.get_node("SecretBox")
	assert(not box.visible, "Ящик должен быть скрыт до решения кода")

	# Сундук нельзя открыть без Ключа №1.
	room.get_node("Chest").interact()
	assert(not GameManager.has_item("main_key"))

	# Верный код -> ящик появился.
	GameManager.set_flag("code_solved")
	assert(box.visible, "После кода ящик должен стать видимым")
	assert(box.input_pickable, "Появившийся ящик должен быть кликабельным")

	# Забираем Ключ №1 и открываем сундук.
	box.interact()
	assert(GameManager.has_item("key_1"))
	room.get_node("Chest").interact()
	assert(GameManager.has_item("main_key"), "Сундук должен выдать Главный ключ")

	room.queue_free()


## Вторая и третья локации: щиток -> свет, люк -> финал.
func test_corridor_and_basement() -> void:
	GameManager.reset()
	var corridor: Node = load("res://scenes/rooms/corridor.tscn").instantiate()
	add_child(corridor)

	var fusebox: Node = corridor.get_node("FuseBox")
	fusebox.interact()
	assert(not GameManager.has_flag("lights_on"), "Без предохранителя свет не зажигается")

	GameManager.add_item("fuse")
	fusebox.interact()
	assert(GameManager.has_flag("lights_on"), "С предохранителем свет должен зажечься")
	assert(not GameManager.has_item("fuse"), "Предохранитель должен быть потрачен")
	corridor.queue_free()

	GameManager.reset()
	var basement: Node = load("res://scenes/rooms/basement.tscn").instantiate()
	add_child(basement)

	var ended: Array = [false]
	GameManager.game_ended.connect(func(_title: String, _text: String) -> void: ended[0] = true)

	var hatch: Node = basement.get_node("Hatch")
	hatch.interact()
	assert(not ended[0], "Люк не должен открываться без пара")

	GameManager.set_flag("hatch_open")
	hatch.interact()
	assert(not ended[0], "Без ключа от люка финал не наступает")

	GameManager.add_item("hatch_key")
	hatch.interact()
	assert(not ended[0], "Люк больше не финал — он ведёт в подпол")
	assert(GameManager.has_item("hatch_key"), "Ключ от люка не тратится")

	basement.queue_free()

## Кабинет: остановившиеся часы -> код ящика -> лом и гаечный ключ.
func test_study_chain() -> void:
	GameManager.reset()
	var room: Node = load("res://scenes/rooms/study.tscn").instantiate()
	add_child(room)

	var wrench: Node = room.get_node("Wrench")
	var crowbar: Node = room.get_node("Crowbar")
	assert(not wrench.visible, "Гаечный ключ скрыт, пока ящик заперт")
	assert(crowbar.visible, "Лом виден сразу")

	room.get_node("Drawer")._on_solved()
	assert(GameManager.has_flag("drawer_open"))
	assert(wrench.visible, "После вскрытия ящика ключ появляется")
	assert(GameManager.has_journal("attic_code"), "В ящике должна быть накладная с кодом чердака")

	crowbar.interact()
	assert(GameManager.has_item("crowbar"))
	wrench.interact()
	assert(GameManager.has_item("wrench"))

	room.queue_free()


## Чердак: крышку надо поддеть ломом, затем ввести код из накладной.
func test_attic_trunk_chain() -> void:
	GameManager.reset()
	var room: Node = load("res://scenes/rooms/attic.tscn").instantiate()
	add_child(room)

	var trunk: Node = room.get_node("Trunk")

	trunk.interact()
	assert(not GameManager.has_flag("trunk_pried"), "Без лома крышка не поддаётся")

	GameManager.add_item("crowbar")
	trunk.interact()
	assert(GameManager.has_flag("trunk_pried"), "С ломом крышка должна поддаться")
	assert(not GameManager.has_item("hatch_key"), "Пока код не введён, ключа нет")

	trunk._on_solved()
	assert(GameManager.has_item("hatch_key"), "Верный код выдаёт ключ от люка")

	room.queue_free()


## Вентили в подвале не сдвинуть без гаечного ключа.
func test_valves_need_wrench() -> void:
	GameManager.reset()
	var room: Node = load("res://scenes/rooms/basement.tscn").instantiate()
	add_child(room)

	room.get_node("PipeValves").interact()
	assert(not GameManager.has_flag("hatch_open"), "Без гаечного ключа вентили не откручиваются")

	room.queue_free()


## Новые двери коридора: в кабинет и на чердак (чердак — только при свете).
func test_new_passages() -> void:
	GameManager.reset()
	var corridor: Node = load("res://scenes/rooms/corridor.tscn").instantiate()
	add_child(corridor)

	assert(corridor.get_node("Doorway2").go_to_scene == "res://scenes/rooms/study.tscn")
	var stairs: Node = corridor.get_node("Doorway4")
	assert(stairs.go_to_scene == "res://scenes/rooms/attic.tscn")
	assert(stairs.go_requires_flag == "lights_on", "На чердак пускает только при включённом свете")

	corridor.queue_free()


## Усложнённые коды: проверяем сами числа, а не только флаги.
func test_harder_puzzle_codes() -> void:
	GameManager.reset()

	var chamber: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(chamber)
	var lock: Node = chamber.get_node("WallLock")
	var lock_code: String = str(lock.get_script().get_script_constant_map()["CORRECT_CODE"])
	assert(lock_code == "1479", "Код замка — цифры года 1974 по старшинству, а не %s" % lock_code)

	chamber.get_node("WindowSill").interact()
	assert(GameManager.has_journal("house_year"), "Под окном должен быть год постройки дома")
	chamber.queue_free()

	var study: Node = load("res://scenes/rooms/study.tscn").instantiate()
	add_child(study)
	var drawer: Node = study.get_node("Drawer")
	var drawer_code: String = str(drawer.get_script().get_script_constant_map()["CORRECT_CODE"])
	assert(drawer_code == "5230", "Код ящика — время 03:25 наоборот, а не %s" % drawer_code)
	study.queue_free()

	var attic: Node = load("res://scenes/rooms/attic.tscn").instantiate()
	add_child(attic)
	var trunk: Node = attic.get_node("Trunk")
	var trunk_code: String = str(trunk.get_script().get_script_constant_map()["CORRECT_CODE"])
	assert(trunk_code == "85", "Код сундука — разность 1974 − 1889, а не %s" % trunk_code)
	attic.queue_free()

	var basement: Node = load("res://scenes/rooms/basement.tscn").instantiate()
	add_child(basement)
	var valves: Node = basement.get_node("PipeValves")
	var order: Array = valves.get_script().get_script_constant_map()["CORRECT"]
	assert(order == [1, 3, 2, 0], "Порядок вентилей 2-4-3-1, а не %s" % str(order))
	basement.queue_free()


## Подобранный предмет исчезает с того места, где лежал.
func test_picked_items_disappear() -> void:
	GameManager.reset()
	var study: Node = load("res://scenes/rooms/study.tscn").instantiate()
	add_child(study)
	var crowbar: Node = study.get_node("Crowbar")
	assert(crowbar.visible, "Лом должен лежать в комнате")
	crowbar.interact()
	assert(GameManager.has_item("crowbar"))
	assert(not crowbar.visible, "Забранный лом должен исчезнуть")
	assert(not crowbar.input_pickable)
	study.queue_free()

	# Возвращаемся в комнату — лома там уже нет.
	var again: Node = load("res://scenes/rooms/study.tscn").instantiate()
	add_child(again)
	assert(not again.get_node("Crowbar").visible, "Лом не должен появиться снова")
	again.queue_free()


## Потайной ящик исчезает, когда из него забрали ключ.
func test_secret_box_disappears() -> void:
	GameManager.reset()
	GameManager.set_flag("code_solved")
	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)
	var box: Node = room.get_node("SecretBox")
	assert(box.visible)
	box.interact()
	assert(not box.visible, "Пустой потайной ящик должен исчезнуть")
	room.queue_free()


## Новые комнаты: нужные узлы на месте.
func test_new_rooms_structure() -> void:
	GameManager.reset()
	var checks := {
		"res://scenes/rooms/pantry.tscn": ["Door", "Cabinet", "JarEda", "CipherNote", "HideSpot"],
		"res://scenes/rooms/hideout.tscn": ["Safe", "Gap", "Stool", "HideSpot"],
		"res://scenes/rooms/subcellar.tscn": ["Lantern", "Grate", "Ladder", "HideSpot"],
	}
	for path: String in checks:
		var room: Node = load(path).instantiate()
		add_child(room)
		for node_name: String in checks[path]:
			assert(room.get_node_or_null(node_name) != null, "Нет узла %s в %s" % [node_name, path])
		room.queue_free()


## Коды новых замков выводятся из подсказок в самих комнатах.
func test_new_rooms_codes() -> void:
	GameManager.reset()

	var pantry: Node = load("res://scenes/rooms/pantry.tscn").instantiate()
	add_child(pantry)
	var legend: String = pantry.get_node("CipherNote").look_text
	assert(legend.contains("Е=6") and legend.contains("Д=9") and legend.contains("А=4"),
		"В кладовой должен быть ключ шифра")
	assert(pantry.get_node("JarEda").look_text.contains("ЕДА"), "На банке должно быть слово ЕДА")
	assert(pantry.get_node("Cabinet").code == "694", "Код шкафчика — ЕДА в цифрах")
	pantry.queue_free()

	var hideout: Node = load("res://scenes/rooms/hideout.tscn").instantiate()
	add_child(hideout)
	assert(hideout.get_node("Safe").code == "0325", "Код сейфа — код ящика наоборот")
	hideout.queue_free()

	var sub: Node = load("res://scenes/rooms/subcellar.tscn").instantiate()
	add_child(sub)
	assert(sub.get_node("Grate").code == "4798", "Код решётки — 89 и 74 наоборот")
	assert(sub.get_node("Lantern").requires_items == ["kerosene", "matches"],
		"Лампе нужны керосин и спички")
	sub.queue_free()


## Вся игра проходима от первой комнаты до победного финала.
func test_full_escape_chain() -> void:
	GameManager.reset()

	var ended: Array = [false]
	GameManager.game_ended.connect(func(_t: String, _x: String) -> void: ended[0] = true)

	# --- комната: замок -> ящик -> сундук -> ключ от двери
	var chamber: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(chamber)
	chamber.get_node("WallLock")._on_solved()
	chamber.get_node("SecretBox").interact()
	assert(GameManager.has_item("key_1"))
	chamber.get_node("Chest").interact()
	assert(GameManager.has_item("main_key"), "Комната должна дать главный ключ")
	chamber.queue_free()

	# --- коридор: предохранитель из сейфа -> свет
	var corridor: Node = load("res://scenes/rooms/corridor.tscn").instantiate()
	add_child(corridor)
	assert(not GameManager.has_flag("lights_on"))
	corridor.get_node("FuseBox").interact()
	corridor.queue_free()

	var chamber2: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(chamber2)
	chamber2.get_node("Painting")._on_solved()
	chamber2.get_node("Painting").interact()
	assert(GameManager.has_item("fuse"), "В сейфе за портретом должен быть предохранитель")
	chamber2.queue_free()

	var corridor2: Node = load("res://scenes/rooms/corridor.tscn").instantiate()
	add_child(corridor2)
	corridor2.get_node("FuseBox").interact()
	assert(GameManager.has_flag("lights_on"), "Со предохранителем свет должен зажечься")
	corridor2.queue_free()

	# --- кабинет: ящик -> ключ и лом; шкаф -> щель
	var study: Node = load("res://scenes/rooms/study.tscn").instantiate()
	add_child(study)
	study.get_node("Drawer")._on_solved()
	study.get_node("Wrench").interact()
	study.get_node("Crowbar").interact()
	study.get_node("Bookshelf").interact()
	assert(GameManager.has_item("wrench") and GameManager.has_item("crowbar"))
	assert(GameManager.has_flag("shelf_moved"), "Шкаф должен отъехать")
	study.queue_free()

	# --- кладовая: шифр -> керосин
	var pantry: Node = load("res://scenes/rooms/pantry.tscn").instantiate()
	add_child(pantry)
	pantry.get_node("Cabinet")._on_solved()
	assert(GameManager.has_item("kerosene"), "В кладовой должен быть керосин")
	pantry.queue_free()

	# --- тайник: код наоборот -> спички
	var hideout: Node = load("res://scenes/rooms/hideout.tscn").instantiate()
	add_child(hideout)
	hideout.get_node("Safe")._on_solved()
	assert(GameManager.has_item("matches"), "В тайнике должны быть спички")
	hideout.queue_free()

	# --- чердак: лом + код -> ключ от люка
	var attic: Node = load("res://scenes/rooms/attic.tscn").instantiate()
	add_child(attic)
	attic.get_node("Trunk").interact()
	assert(GameManager.has_flag("trunk_pried"))
	attic.get_node("Trunk")._on_solved()
	assert(GameManager.has_item("hatch_key"), "Сундук должен дать ключ от люка")
	attic.queue_free()

	# --- подвал: вентили гаечным ключом
	var basement: Node = load("res://scenes/rooms/basement.tscn").instantiate()
	add_child(basement)
	basement.get_node("PipeValves")._on_solved()
	assert(GameManager.has_flag("hatch_open"))
	basement.queue_free()

	# --- подпол: лампа -> решётка -> побег
	var sub: Node = load("res://scenes/rooms/subcellar.tscn").instantiate()
	add_child(sub)
	sub.get_node("Lantern").interact()
	assert(GameManager.has_flag("lamp_lit"), "Лампа должна загореться")
	var grate: Node = sub.get_node("Grate")
	grate._on_solved()
	assert(GameManager.has_flag("grate_open"))
	assert(not ended[0], "После открытия решётки игра ещё не закончена")
	# Второй клик уводит в финальную катсцену, а не заканчивает игру сразу.
	assert(grate.ending_title != "", "У решётки должен быть задан финал")
	sub.queue_free()


## Меню: слева настройки, справа сцена с ОНО.
func test_menu_has_settings_and_stage() -> void:
	var menu: Node = load("res://scenes/main.tscn").instantiate()
	add_child(menu)
	for path: String in [
		"UI/Left/VBox/DiffRow", "UI/Left/VBox/DiffInfo", "UI/Left/VBox/MonsterCheck",
		"UI/Left/VBox/HintsCheck", "UI/Left/VBox/StartButton", "UI/Left/VBox/QuitButton",
		"UI/Stage/Backlight", "UI/Stage/Figure", "UI/Stage/Caption",
	]:
		assert(menu.get_node_or_null(path) != null, "Нет узла " + path)
	assert(menu.get_node("UI/Left/VBox/DiffRow").get_child_count() == 4,
		"Должно быть четыре уровня сложности")
	menu.queue_free()
	HUD.set_gameplay_ui_visible(true)


## Обе катсцены описаны и не пустые.
func test_cutscenes_exist() -> void:
	var frames: Dictionary = load("res://scripts/cutscene.gd").get_script_constant_map()["CUTSCENES"]
	assert(frames.has("intro"), "Нужна катсцена вступления")
	assert(frames.has("ending"), "Нужна катсцена финала")
	for key: String in ["intro", "ending"]:
		var list: Array = frames[key]
		assert(list.size() >= 3, "В катсцене «%s» должно быть несколько кадров" % key)
		for frame: Dictionary in list:
			assert(load(str(frame["image"])) != null, "Не грузится кадр " + str(frame["image"]))


## Сложность управляет частотой монстра и света.
func test_difficulty_changes_frequency() -> void:
	var previous := Settings.difficulty
	Settings.monster_enabled = true

	Settings.difficulty = 0
	var calm := Settings.monster_rate() + Settings.light_rate()
	assert(Settings.monster_rate() == 0.0, "На «спокойно» ОНО не приходит вовсе")

	Settings.difficulty = 1
	var normal := Settings.monster_rate()
	assert(normal > 0.0, "На «обычно» ОНО приходит")

	Settings.difficulty = 3
	assert(Settings.monster_rate() > normal, "На «кошмаре» ОНО приходит чаще")
	assert(Settings.monster_rate() + Settings.light_rate() > calm,
		"На «кошмаре» и ОНО, и свет должны быть чаще")

	Settings.difficulty = previous


## Монстра и подсказки можно выключить.
func test_monster_and_hints_switches() -> void:
	var previous := Settings.monster_enabled
	Settings.monster_enabled = false
	assert(Settings.monster_rate() == 0.0, "С выключенным ОНО визитов быть не должно")
	Settings.monster_enabled = previous


## Настройки переживают перезапуск игры.
func test_settings_are_saved_and_loaded() -> void:
	var previous := Settings.difficulty
	Settings.difficulty = 2
	Settings.save()
	Settings.difficulty = 0
	Settings.load_settings()
	assert(Settings.difficulty == 2, "Сложность должна сохраняться в файл")
	Settings.difficulty = previous
	Settings.save()


## Комбинирование: верёвка + крюк = крюк с верёвкой.
func test_item_combination() -> void:
	GameManager.reset()
	GameManager.add_item("rope")
	GameManager.add_item("hook")

	assert(GameManager.combine_items("wrench", "rope") == "", "Что попало не соединяется")

	var text := GameManager.combine_items("hook", "rope")
	assert(text != "", "Крюк с верёвкой должны соединяться")
	assert(GameManager.has_item("hook_rope"), "Должен получиться крюк с верёвкой")
	assert(not GameManager.has_item("rope") and not GameManager.has_item("hook"),
		"Исходные предметы тратятся")
	assert(GameManager.item_name("hook_rope") == "Крюк с верёвкой")


## Верёвка и крюк разложены по комнатам, и оба исчезают после подбора.
func test_rope_and_hook_are_placed() -> void:
	GameManager.reset()
	var pantry: Node = load("res://scenes/rooms/pantry.tscn").instantiate()
	add_child(pantry)
	pantry.get_node("Rope").interact()
	assert(GameManager.has_item("rope"), "В кладовой должна быть верёвка")
	assert(not pantry.get_node("Rope").visible, "Подобранная верёвка исчезает")
	pantry.queue_free()

	var basement: Node = load("res://scenes/rooms/basement.tscn").instantiate()
	add_child(basement)
	basement.get_node("Hook").interact()
	assert(GameManager.has_item("hook"), "В подвале должен быть крюк")
	basement.queue_free()


## Дымоход в подполе: своя концовка за крюк с верёвкой.
func test_chimney_ending() -> void:
	GameManager.reset()
	var room: Node = load("res://scenes/rooms/subcellar.tscn").instantiate()
	add_child(room)
	var chimney: Node = room.get_node("Chimney")

	chimney.interact()
	assert(not GameManager.has_flag("chimney_open"), "Без крюка с верёвкой дымоход не открыть")

	GameManager.add_item("hook_rope")
	chimney.interact()
	assert(GameManager.has_flag("chimney_open"), "С крюком дымоход должен открыться")
	assert(not GameManager.has_item("hook_rope"), "Крюк с верёвкой тратится")
	assert(chimney.ending_title != "", "У дымохода должна быть своя концовка")

	var ended: Array = [false]
	GameManager.game_ended.connect(func(_t: String, _x: String) -> void: ended[0] = true)
	chimney.interact()
	assert(ended[0], "Второй клик должен дать концовку через дымоход")
	room.queue_free()


## Коллекция записок дома.
func test_notes_collection() -> void:
	GameManager.reset()
	GameManager.add_journal("note", "Записка", "текст")
	GameManager.add_journal("house_year", "Год", "текст")
	assert(GameManager.notes_found() == 2, "Найденные записки должны считаться")
	assert(not GameManager.all_notes_found())

	for note_id: String in GameManager.NOTE_IDS:
		GameManager.add_journal(note_id, "Записка", "текст")
	assert(GameManager.all_notes_found(), "Все записки найдены")
	assert(GameManager.notes_total() >= 8, "Записок должно быть не меньше восьми")


## Сохранение и загрузка прогресса.
func test_save_and_load_progress() -> void:
	GameManager.reset()
	GameManager.add_item("wrench")
	GameManager.set_flag("lights_on")
	GameManager.add_journal("note", "Записка", "Текст")
	GameManager.save_game("res://scenes/rooms/study.tscn")
	assert(GameManager.has_save(), "Сохранение должно появиться")

	var scene_path := GameManager.load_game()
	assert(scene_path == "res://scenes/rooms/study.tscn", "Должна вернуться сохранённая комната")
	assert(GameManager.has_item("wrench"), "Инвентарь должен восстановиться")
	assert(GameManager.has_flag("lights_on"), "Флаги должны восстановиться")
	assert(GameManager.has_journal("note"), "Дневник должен восстановиться")

	GameManager.clear_save()
	assert(not GameManager.has_save(), "Новая игра стирает сохранение")


## Громкость влияет на звук.
func test_volume_settings() -> void:
	var previous := [Settings.master_volume, Settings.music_volume, Settings.sfx_volume]
	Settings.master_volume = 0.5
	Settings.music_volume = 1.0
	Settings.sfx_volume = 1.0
	assert(Settings.sfx_db() < linear_to_db(0.6), "Половина громкости должна быть тише 0.6")
	assert(Settings.music_db() == Settings.sfx_db(), "При равных каналах громкость совпадает")
	Settings.master_volume = previous[0]
	Settings.music_volume = previous[1]
	Settings.sfx_volume = previous[2]


## Экран паузы строится кодом.
func test_pause_screen() -> void:
	HUD.set_gameplay_ui_visible(false)
	assert(not HUD._in_game(), "В меню игра не идёт")
	HUD.set_gameplay_ui_visible(true)
	assert(HUD._in_game(), "В комнате интерфейс снова виден")

	HUD._ensure_pause()
	assert(HUD._pause_layer != null, "Экран паузы должен создаваться кодом")
	assert(not HUD._pause_layer.visible, "Сначала он скрыт")
	HUD._refresh_pause()
	assert((HUD._pause_diff.text as String).contains("СЛОЖНОСТЬ"), "Кнопка сложности должна называться")


## Меню: «ПРОДОЛЖИТЬ» и ползунки громкости на месте.
func test_menu_continue_and_volume() -> void:
	var menu: Node = load("res://scenes/main.tscn").instantiate()
	add_child(menu)
	for path: String in [
		"UI/Left/VBox/ContinueButton",
		"UI/Left/VBox/MasterRow/MasterSlider",
		"UI/Left/VBox/MusicRow/MusicSlider",
		"UI/Left/VBox/SfxRow/SfxSlider",
	]:
		assert(menu.get_node_or_null(path) != null, "Нет узла " + path)
	menu.queue_free()
	HUD.set_gameplay_ui_visible(true)


## Схема комнат для Ходока должна совпадать с настоящими сценами и быть взаимной.
func test_walker_graph_is_connected() -> void:
	var graph: Dictionary = Walker.get_script().get_script_constant_map()["GRAPH"]
	for room: String in graph:
		assert(ResourceLoader.exists("res://scenes/rooms/%s.tscn" % room),
			"В схеме комнат есть несуществующая комната: " + room)
		var neighbors: Array = graph[room]
		assert(neighbors.size() >= 1, "У комнаты %s нет соседей" % room)
		for other: String in neighbors:
			assert(graph.has(other), "Сосед %s не описан" % other)
			assert((graph[other] as Array).has(room), "Связь %s — %s не взаимная" % [room, other])


## Ходок застаёт игрока в комнате, но укрытие его спасает.
func test_walker_hunts_and_hiding_saves() -> void:
	Walker.reset()
	assert(not Walker.is_hunting(), "Сначала Ходок просто бродит")

	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)
	var spot: Node = room.get_node("HideSpot")

	Walker.current_room = "chamber"
	Walker._begin_warning()
	assert(Walker.is_hunting(), "Шаги за дверью — это уже охота")

	Walker._begin_hunt()
	assert(Walker.player_hid(spot), "В укрытии Ходок не находит игрока")

	Walker._survived()
	assert(not Walker.is_hunting(), "После укрытия он уходит дальше")

	room.queue_free()
	Walker.reset()


## Ходок умеет сменить комнату и не трогает игрока в соседней.
func test_walker_moves_between_rooms() -> void:
	Walker.reset()
	var graph: Dictionary = Walker.get_script().get_script_constant_map()["GRAPH"]
	Walker.current_room = "corridor"
	Walker._step_to_next_room("subcellar")
	assert(Walker.current_room != "corridor", "Ходок должен перейти в соседнюю комнату")
	assert((graph["corridor"] as Array).has(Walker.current_room),
		"Он должен ходить только в соседние комнаты")
	Walker.reset()


## Смех девочки: есть, длится около двух секунд и не беззвучный.
func test_girl_laugh_exists() -> void:
	var stream: AudioStreamWAV = Sfx._get_stream("giggle")
	assert(stream != null, "Смех девочки не синтезируется")

	var seconds := float(stream.data.size() / 2) / float(stream.mix_rate)
	assert(absf(seconds - 2.0) < 0.1, "Смех должен длиться около 2 секунд, а не %.2f" % seconds)

	var loudest := 0
	for i: int in range(0, stream.data.size(), 2):
		loudest = maxi(loudest, absi(stream.data.decode_s16(i)))
	assert(loudest > 3000, "Смех получился практически беззвучным")


## Смех звучит неровно: паузы 2, 10, 20 и 5 секунд идут по кругу.
func test_laugh_schedule() -> void:
	var delays: Array = Ambience.get_script().get_script_constant_map()["DELAYS"]
	assert(delays == [2.0, 10.0, 20.0, 5.0],
		"Паузы между смехом должны быть 2, 10, 20, 5 секунд, а не %s" % str(delays))


## Смех слышен только в комнатах дома: в меню и титрах его нет.
func test_laugh_only_in_rooms() -> void:
	assert(not Ambience._in_room(), "Смех не должен звучать вне комнат дома")


## Главный экран пустой, как в FNAF: своё название и пункты без плашек.
func test_main_menu_is_blank() -> void:
	var menu: Node = load("res://scenes/main.tscn").instantiate()
	var title: Label = menu.get_node("UI/Left/VBox/Title")
	assert(title.text == "ХОЗЯИН ЖДЁТ",
		"У игры должно быть своё название, а не \u00ab%s\u00bb" % title.text)
	assert(menu.get_node("UI/Left/VBox/DiffRow").get_child_count() == 4,
		"На экране должны остаться четыре ступени сложности")
	menu.queue_free()


## Название игры одинаково в меню и в титрах.
func test_game_name_matches_credits() -> void:
	var lines: Array = load("res://scripts/credits.gd").get_script_constant_map()["LINES"]
	var text: String = str(lines[0]) + " " + str(lines[1])
	assert(text.contains("Х О З Я И Н") and text.contains("Ж Д Ё Т"),
		"В титрах должно быть то же название, что и в меню: %s" % text)


## Играет ли сейчас синтезированный смех девочки.
func _giggle_is_playing() -> bool:
	var stream: AudioStream = Sfx._get_stream("giggle")
	for child: Node in Sfx.get_children():
		var player := child as AudioStreamPlayer
		if player != null and player.playing and player.stream == stream:
			return true
	return false


## Смех срабатывает сам, и паузы идут по кругу 2 -> 10 -> 20 -> 5 -> 2.
func test_laugh_fires_on_schedule() -> void:
	Ambience.reset()

	Ambience._tick(1.0)
	assert(not _giggle_is_playing(), "Смех не должен звучать раньше времени")
	assert(Ambience.next_delay() == 2.0, "Первая пауза — 2 секунды")

	Ambience._tick(1.1)
	assert(_giggle_is_playing(), "Через 2 секунды смех должен прозвучать")
	assert(Ambience.next_delay() == 10.0, "Следующая пауза — 10 секунд")

	Ambience._tick(10.1)
	assert(Ambience.next_delay() == 20.0, "Дальше пауза 20 секунд")

	Ambience._tick(20.1)
	assert(Ambience.next_delay() == 5.0, "Дальше пауза 5 секунд")

	Ambience._tick(5.1)
	assert(Ambience.next_delay() == 2.0, "Круг замыкается и снова 2 секунды")


## После конца игры смех замолкает.
func test_laugh_stops_after_game_over() -> void:
	Ambience.reset()
	GameManager.game_ended.emit("ТЕСТ", "ТЕСТ")
	Ambience._timer = 0.0
	Ambience._process(0.1)
	assert(Ambience._stopped, "После конца игры смех должен замолкать")
	Ambience.reset()


# --- Детская, шкатулка и достижения ---------------------------------------

## Детская: новая комната за подполом со своей загадкой и укрытием.
func test_nursery_room() -> void:
	var nursery: Node = load("res://scenes/rooms/nursery.tscn").instantiate()
	assert(nursery.get_node_or_null("MusicBox") != null, "В детской должна быть шкатулка")
	assert(nursery.get_node_or_null("WallMarks") != null, "На стене должны быть царапины с ритмом")
	assert(nursery.get_node_or_null("HideSpot") != null, "В детской должно быть укрытие")

	var door: Node = nursery.get_node_or_null("Door")
	assert(door != null, "Из детской должен быть выход обратно")
	assert(str(door.get("target_scene")) == "res://scenes/rooms/subcellar.tscn",
		"Выход из детской ведёт обратно в подпол")
	nursery.queue_free()


## Проём в детскую открывается только при зажжённой лампе.
func test_nursery_passage_needs_light() -> void:
	var subcellar: Node = load("res://scenes/rooms/subcellar.tscn").instantiate()
	var opening: Node = subcellar.get_node_or_null("WallOpening")
	assert(opening != null, "В подполе должен быть проём в детскую")
	assert(str(opening.get("target_scene")) == "res://scenes/rooms/nursery.tscn",
		"Проём должен вести в детскую")
	assert(str(opening.get("required_flag")) == "lamp_lit",
		"В темноте проём не найти — сначала лампа")
	subcellar.queue_free()


## Порядок кнопок шкатулки — это в точности ритм её смеха.
func test_music_box_rhythm() -> void:
	var script: GDScript = load("res://scripts/music_box.gd")
	var numbers: Array = script.get_script_constant_map()["NUMBERS"]
	var correct: Array = script.get_script_constant_map()["CORRECT"]
	assert(numbers.size() == 4 and correct.size() == 4, "В шкатулке четыре кнопки")

	var pressed: Array = []
	for index: int in correct:
		pressed.append(int(numbers[index]))
	assert(pressed == [2, 10, 20, 5],
		"Порядок кнопок шкатулки должен повторять ритм смеха, а не %s" % str(pressed))

	# Подсказка к шкатулке и настоящий смех — одно и то же число-в-число.
	# Числа кнопок и паузы смеха — одно и то же, сверяем по порядку и по значению
	# (сравнивать int-массив с float-массивом напрямую нельзя: типы разные).
	var laugh: Array = Ambience.get_script().get_script_constant_map()["DELAYS"]
	assert(pressed.size() == laugh.size(), "Чисел и пауз должно быть поровну")
	for i: int in pressed.size():
		assert(is_equal_approx(float(pressed[i]), float(laugh[i])),
			"Ритм шкатулки должен совпадать с паузами смеха: %s против %s" % [str(pressed), str(laugh)])


## Шкатулка заводится: флаг, достижение и медальон внутри.
func test_music_box_reward() -> void:
	GameManager.reset()
	GameManager.achievements.clear()

	var box: Node = (load("res://scripts/music_box.gd") as GDScript).new()
	box._on_solved()
	assert(GameManager.has_flag("music_box_open"), "Шкатулка должна завестись")
	assert(GameManager.has_achievement("nursery"), "За заведённую шкатулку даётся достижение")

	box.interact()
	assert(GameManager.has_item("locket"), "Внутри шкатулки лежит медальон")

	box.free()
	GameManager.achievements.clear()


## Достижение открывается один раз и помнится.
func test_achievements_unlock_once() -> void:
	GameManager.achievements.clear()
	assert(GameManager.achievements_unlocked() == 0, "Сначала ничего не открыто")

	assert(GameManager.unlock_achievement("hiding"), "Первое открытие возвращает true")
	assert(not GameManager.unlock_achievement("hiding"), "Повторно достижение не открывается")
	assert(GameManager.has_achievement("hiding"), "Открытое достижение помнится")
	assert(GameManager.achievements_unlocked() == 1, "Открыто ровно одно")
	assert(GameManager.achievements_total() >= 3, "Достижений должно быть несколько")
	GameManager.achievements.clear()


## Финальные достижения зависят от счётчиков забега.
func test_ending_achievements() -> void:
	GameManager.achievements.clear()
	GameManager.reset_counters()
	GameManager.check_ending_achievements("ПОБЕГ")
	assert(GameManager.has_achievement("no_hints"), "Без единой подсказки — достижение")
	assert(GameManager.has_achievement("never_caught"), "Ни разу не попавшись — достижение")
	assert(not GameManager.has_achievement("chimney"), "«Через дым» только для дымохода")

	GameManager.achievements.clear()
	GameManager.note_hint_used()
	GameManager.note_caught()
	GameManager.check_ending_achievements("ПОБЕГ ЧЕРЕЗ ДЫМОХОД")
	assert(not GameManager.has_achievement("no_hints"), "Просил подсказку — достижения нет")
	assert(not GameManager.has_achievement("never_caught"), "Попадался — достижения нет")
	assert(GameManager.has_achievement("chimney"), "Ушёл через дымоход — достижение есть")

	GameManager.achievements.clear()
	GameManager.reset_counters()


## У каждого финала свои кадры и своя картинка.
func test_ending_screens_are_different() -> void:
	var map: Dictionary = load("res://scripts/cutscene.gd").get_script_constant_map()["ENDING_FRAMES"]
	assert(map.size() >= 3, "Финалов должно быть не меньше трёх")

	var cards: Array = []
	for title: String in map:
		var data: Dictionary = map[title]
		var frames: Array = data.get("frames", [])
		assert(not frames.is_empty(), "У финала «%s» нет кадров" % title)
		var card := str(data.get("card", ""))
		assert(ResourceLoader.exists(card), "Нет картинки финала: " + card)
		cards.append(card)
	assert(cards[0] != cards[1] and cards[1] != cards[2],
		"Финалы должны выглядеть по-разному, а не одинаково")


## У Ходка есть видимый силуэт, и он встаёт в проёме комнаты.
func test_walker_is_visible_and_stands_in_a_doorway() -> void:
	var script: GDScript = load("res://scripts/walker.gd")
	var path: String = script.get_script_constant_map()["STALKER_TEXTURE"]
	assert(ResourceLoader.exists(path), "Нет картинки силуэта Ходока: " + path)

	var room: Node = load("res://scenes/rooms/nursery.tscn").instantiate()
	add_child(room)
	var door: Node2D = room.get_node("Door")
	var spot: Vector2 = Walker._doorway_position(room)
	assert(spot.is_equal_approx(door.position + Vector2(0.0, 40.0)),
		"Ходок должен появляться у двери, а не посреди сцены")

	room.queue_free()


## Рядом с ОНО смех чаще и громче, а в укрытии — замирает.
func test_laugh_reacts_to_monsters() -> void:
	Ambience.reset()
	Monster.reset()

	var quiet: float = Ambience.next_delay()
	var quiet_db: float = Ambience._volume_db()
	assert(not Ambience._monsters_near(), "В спокойной комнате ОНО нет")

	Monster._enter_dark()
	assert(Ambience._monsters_near(), "ОНО в комнате — она это чувствует")
	assert(Ambience.next_delay() < quiet, "Рядом с ОНО паузы между смехом короче")
	assert(Ambience._volume_db() > quiet_db, "Рядом с ОНО смех громче")

	assert(Monster.player_hid(null), "Спрятаться в темноте можно")
	var frozen: float = Ambience._timer
	Ambience._tick(5.0)
	assert(is_equal_approx(Ambience._timer, frozen), "В укрытии её отсчёт замирает")

	Monster.reset()
	Ambience.reset()


# --- Новые комнаты, радио, колодец, 3 замка, 4-я концовка и режимы ---------

## Радиорубка: настройка волны 19 -> 74 -> 89 -> 101 даёт шёпот и открывает шкафчик 816.
func test_radio_room_and_whisper_puzzle() -> void:
	GameManager.reset()
	var room: Node = load("res://scenes/rooms/radio_room.tscn").instantiate()
	add_child(room)

	var radio: Node = room.get_node("Radio")
	var freqs: Array = radio.get_script().get_script_constant_map()["FREQUENCIES"]
	var order: Array = radio.get_script().get_script_constant_map()["CORRECT"]
	var tuned_order: Array = []
	for idx: int in order:
		tuned_order.append(int(freqs[idx]))
	assert(tuned_order == [19, 74, 89, 101], "Радио должно настраиваться по возрастанию: 19, 74, 89, 101")

	radio._on_tuned()
	assert(GameManager.has_flag("radio_tuned"), "Радио должно стать настроенным")
	assert(GameManager.has_journal("radio_whisper_note"), "Шёпот из радио записывается в дневник")

	var locker: Node = room.get_node("Locker")
	assert(locker.code == "816", "Код шкафчика в радиорубке — 816")
	locker._on_solved()
	assert(GameManager.has_item("tri_key_2"), "Шкафчик в радиорубке выдаёт Железный ключ II")

	room.queue_free()


## Колодезный двор: код ворота 111 = (2+10+20+5) * 3 выдаёт Железный ключ III.
func test_well_yard_puzzle() -> void:
	GameManager.reset()
	var yard: Node = load("res://scenes/rooms/well_yard.tscn").instantiate()
	add_child(yard)

	yard.get_node("Plaque").interact()
	assert(GameManager.has_journal("well_plaque"), "Табличка у колодца записывается в дневник")

	var well: Node = yard.get_node("Well")
	assert(well.code == "111", "Код колодца — 111 (сумма пауз смеха × 3 замка)")
	well._on_solved()
	assert(GameManager.has_item("tri_key_3"), "Колодец выдаёт Железный ключ III")

	yard.queue_free()


## Сундук с тремя замками + медальон = 4-я концовка через парадную дверь.
func test_three_lock_chest_and_front_door_ending() -> void:
	GameManager.reset()
	GameManager.achievements.clear()
	GameManager.reset_counters()

	# Ключ I лежит за тряпкой в тайнике.
	var hideout: Node = load("res://scenes/rooms/hideout.tscn").instantiate()
	add_child(hideout)
	hideout.get_node("Cloth").interact()
	assert(GameManager.has_item("tri_key_1"), "За тряпкой в тайнике должен быть Железный ключ I")
	hideout.queue_free()

	GameManager.add_item("tri_key_2")
	GameManager.add_item("tri_key_3")
	GameManager.add_item("locket")

	var vest: Node = load("res://scenes/rooms/vestibule.tscn").instantiate()
	add_child(vest)
	var chest: Node = vest.get_node("ThreeLockChest")
	assert(chest.locks_remaining() == 3, "Сначала закрыты все три замка")

	chest.interact()
	assert(chest.is_fully_unlocked(), "Три ключа должны открыть все три замка")
	assert(GameManager.has_item("master_seal"), "Сундук с тремя замками выдаёт Ключ Хозяина")

	var combined := GameManager.combine_items("locket", "master_seal")
	assert(combined != "" and GameManager.has_item("sealed_locket_key"),
		"Медальон и Ключ Хозяина соединяются в Ключ с медальоном")

	var front_door: Node = vest.get_node("FrontDoor")
	front_door.interact()
	assert(GameManager.has_flag("front_door_unlocked"), "Парадная дверь должна отпереться")
	front_door.interact()
	assert(GameManager.has_achievement("front_door"), "Выход через парадную дверь даёт достижение")
	assert(GameManager.ending_image == "res://assets/generated/mono_end_front_door.png",
		"У 4-й концовки должна быть своя картинка парадной двери")

	vest.queue_free()
	HUD._ending.visible = false
	GameManager.achievements.clear()


## Зеркало с отражением за спиной и следы Ходка в комнате.
func test_mirror_reflection_and_walker_traces() -> void:
	GameManager.reset()
	Walker.reset()

	var vest: Node = load("res://scenes/rooms/vestibule.tscn").instantiate()
	add_child(vest)
	var mirror: Node = vest.get_node("Mirror")
	mirror.interact()
	assert(GameManager.has_flag("saw_mirror_reflection"), "Осмотр зеркала показывает силуэт за спиной")
	assert(mirror.has_reflection_behind(), "В зеркале виден силуэт за спиной")
	vest.queue_free()

	Walker.current_room = "corridor"
	Walker._step_to_next_room("chamber")
	assert(Walker.left_traces_in("corridor"), "В покинутой Ходоком комнате остаются следы")
	Walker.reset()


## Разные лица скримеров у ОНО и Ходка, синтез стука сердца и боязнь темноты.
func test_different_jumpscares_and_heartbeat_and_darkness_fear() -> void:
	assert(Sfx._get_stream("heartbeat") != null, "Звук стука сердца должен синтезироваться")
	assert(Sfx._get_stream("radio_whisper") != null, "Звук радиошёпота должен синтезироваться")
	assert(Sfx._get_stream("breath") != null, "Звук дыхания в темноте должен синтезироваться")

	HUD._ensure_jumpscare()
	HUD.jumpscare("walker")
	assert(HUD.last_jumpscare_kind == "walker", "У Ходка свой тип скримера")
	assert(HUD._jumpscare_face.texture == HUD.WALKER_FACE, "У Ходка своё вытянутое бледное лицо")

	HUD.jumpscare("monster")
	assert(HUD.last_jumpscare_kind == "monster", "У ОНО свой тип скримера")
	assert(HUD._jumpscare_face.texture == HUD.FACE, "У ОНО своё плоское лицо")
	HUD._jumpscare.visible = false

	HUD.set_vignette(0.8, 0.35, 0.85)
	HUD.apply_darkness_fear(1.0)
	var mat := HUD._vignette.material as ShaderMaterial
	assert(float(mat.get_shader_parameter("inner")) < 0.35, "Боязнь темноты должна сужать виньетку")
	HUD.apply_darkness_fear(0.0)


## Схема дома (12 комнат), таймер спидрана, статистика забега и язык RU / EN.
func test_house_map_speedrun_stats_and_language_switch() -> void:
	assert(GameManager.HOUSE_ROOMS.size() == 16, "В схеме дома должно быть 16 комнат")
	for room_info: Dictionary in GameManager.HOUSE_ROOMS:
		var rid := str(room_info.get("id", ""))
		assert(ResourceLoader.exists("res://scenes/rooms/%s.tscn" % rid),
			"Комната из схемы дома должна существовать: " + rid)

	GameManager.reset()
	GameManager.reset_counters()
	GameManager.set_flag("visited_chamber")
	GameManager.set_flag("visited_corridor")
	GameManager.run_time = 95.4
	GameManager.note_hidden()
	assert(GameManager.rooms_visited_count() == 2, "Посещено 2 комнаты из 12")
	assert(GameManager.format_run_time() == "01:35.4", "Формат времени забега 01:35.4")

	Settings.set_language("en")
	assert(Settings.difficulty_name() in Settings.NAMES_EN, "На английском сложность переведена")
	assert(GameManager.build_stats_summary().contains("Run stats"), "Статистика переводится на EN")

	Settings.set_language("ru")
	assert(Settings.difficulty_name() in Settings.NAMES, "На русском сложность возвращается")
	assert(GameManager.build_stats_summary().contains("Статистика забега"), "Статистика на RU")
	Settings.save()


# --- Второй этаж, 16 комнат, новые загадки, монстры и 6 концовок ----------

## Шахта лифта -> Второй этаж -> Кукольный домик -> Семейное фото -> 5-я концовка.
func test_second_floor_lift_and_dollhouse_and_torn_photo() -> void:
	GameManager.reset()
	GameManager.achievements.clear()
	GameManager.reset_counters()

	var shaft: Node = load("res://scenes/rooms/lift_shaft.tscn").instantiate()
	add_child(shaft)
	var upper_door: Node = shaft.get_node("UpperDoor")
	assert(not upper_door.is_unlocked(), "До починки противовесов Второй этаж закрыт")

	shaft.get_node("LiftControls")._on_solved()
	assert(GameManager.has_flag("lift_repaired"), "Лифт должен починиться")
	assert(upper_door.is_unlocked(), "После починки лифта открывается проход на Второй этаж")
	shaft.queue_free()

	var upper: Node = load("res://scenes/rooms/upper_landing.tscn").instantiate()
	add_child(upper)
	upper.get_node("Dollhouse")._on_solved()
	assert(GameManager.has_item("dollhouse_key") and GameManager.has_item("photo_piece_4"),
		"Кукольный домик выдаёт крошечный ключик и 4-й обрывок фото")

	GameManager.add_item("photo_piece_1")
	GameManager.add_item("photo_piece_2")
	GameManager.add_item("photo_piece_3")
	var frame: Node = upper.get_node("TornPhoto")
	frame.interact()
	assert(frame.is_complete() and GameManager.has_item("family_photo"),
		"Четыре обрывка складываются в Семейный снимок Вороновых")
	assert(GameManager.has_journal("voronov_names"), "В дневнике появляются имена Архипа и Лизы Вороновых")

	GameManager.add_item("master_ring")
	var chair: Node = upper.get_node("MasterChair")
	chair.interact()
	assert(GameManager.has_flag("master_throne_claimed"))
	chair.interact()
	assert(GameManager.has_achievement("new_master"), "5-я концовка «Новый Хозяин дома» открывает достижение")
	assert(GameManager.ending_image == "res://assets/generated/mono_end_new_master.png")

	upper.queue_free()
	HUD._ending.visible = false
	GameManager.achievements.clear()


## Музыкальная гостиная: пианино (МИ-ЛЯ-ДО-РЕ) и шахматная доска с Белым конём.
func test_music_parlor_piano_and_chess() -> void:
	GameManager.reset()
	var parlor: Node = load("res://scenes/rooms/music_parlor.tscn").instantiate()
	add_child(parlor)

	var piano: Node = parlor.get_node("Piano")
	piano._on_solved()
	assert(GameManager.has_flag("piano_solved") and GameManager.has_item("photo_piece_2"),
		"Пианино выдаёт 2-й обрывок фото и подсказку к шахматам")

	GameManager.add_item("chess_knight")
	var chess: Node = parlor.get_node("Chessboard")
	chess._on_solved()
	assert(GameManager.has_flag("chess_solved") and GameManager.has_item("master_ring"),
		"Шахматная доска выдаёт Перстень Хозяина")

	parlor.queue_free()


## Прачечная в подвале (мензурки 8/5/3 л) и 6-я концовка «ПЕПЕЛ» в кабинете.
func test_laundry_beakers_and_ashes_ending() -> void:
	GameManager.reset()
	GameManager.achievements.clear()
	GameManager.reset_counters()

	var laundry: Node = load("res://scenes/rooms/laundry.tscn").instantiate()
	add_child(laundry)
	laundry.get_node("Beakers")._on_solved()
	assert(GameManager.has_item("chess_knight") and GameManager.has_item("photo_piece_1"),
		"Мензурки в прачечной открывают слив с Белым конём и 1-м обрывком фото")
	laundry.queue_free()

	GameManager.add_item("kerosene")
	GameManager.add_item("matches")
	var study: Node = load("res://scenes/rooms/study.tscn").instantiate()
	add_child(study)
	var burn: Node = study.get_node("BurnHouse")
	burn.interact()
	assert(GameManager.has_flag("study_soaked_in_kerosene"))
	burn.interact()
	assert(GameManager.has_achievement("ashes"), "6-я концовка «ПЕПЕЛ» даёт достижение")
	assert(GameManager.ending_image == "res://assets/generated/mono_end_ashes.png")
	study.queue_free()
	HUD._ending.visible = false
	GameManager.achievements.clear()


## Реалистичные створки дверей, взгляд в замочную скважину (#33), Тень на потолке (#31) и молния (#41).
func test_door_visuals_keyhole_peek_and_ceiling_shadow() -> void:
	GameManager.reset()
	Walker.reset()

	var chamber: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(chamber)
	var door: Node = chamber.get_node("Door")
	assert(door.get_node_or_null("DoorLeafVisual") != null, "У двери должна быть визуальная створка")
	assert(not door.is_door_ajar, "Запертая дверь плотно закрыта")
	GameManager.add_item("main_key")
	assert(door.is_door_ajar, "Когда есть ключ, дверь визуально приоткрыта")

	Walker.current_room = "corridor"
	var peek_danger: String = door.peek_keyhole()
	assert(peek_danger.contains("Ходок"), "Глазок/скважина предупреждает, что за дверью стоит Ходок")

	Walker.current_room = "attic"
	var peek_safe: String = door.peek_keyhole()
	assert(peek_safe.contains("тихо"), "Когда Ходка нет, за дверью тихо")

	# Тень на потолке выползает в темноте и прогоняется лучом/изгнанием.
	var dark: CanvasModulate = chamber.get_node("Dark")
	dark.color = Color(0.2, 0.2, 0.2)
	chamber._update_ceiling_shadow()
	assert(chamber.is_ceiling_shadow_active(), "В темноте на потолке появляется Тень")
	chamber.banish_ceiling_shadow()
	assert(not chamber.is_ceiling_shadow_active(), "Тень на потолке отступает от света")

	# Молния за окном высвечивает силуэт.
	assert(chamber.trigger_lightning_flash(), "В комнате с окном срабатывает вспышка молнии")
	chamber.queue_free()
	Walker.reset()


## Память укрытий (#34), задержка дыхания (#35) и послание прошлого пленника (#70).
func test_hide_spot_memory_hold_breath_and_prisoner_note() -> void:
	GameManager.reset()
	Monster.reset()

	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)
	var spot: Node = room.get_node("HideSpot")
	spot.interact()
	assert(GameManager.has_journal("prisoner_note"), "В укрытии находится послание прошлого пленника")

	for i: int in 3:
		Monster._enter_dark()
		spot.interact()
	assert(spot.is_compromised() and Monster.same_spot_streak >= 3,
		"После 3 пряток подряд укрытие запоминается монстром")

	Monster.set_holding_breath(true)
	assert(Monster.is_holding_breath, "Игрок может задержать дыхание в укрытии")
	Monster.reset()
	room.queue_free()


## Микро-флэшбэки (#64), истинный эпилог (#63), пасхалка меню (#79), хоткеи (#93) и сброс достижений (#99).
func test_flashbacks_epilogue_menu_easter_egg_hotkeys_and_reset() -> void:
	GameManager.reset()
	GameManager.add_item("locket")
	assert(GameManager.last_flashback != "" and GameManager.has_journal("flashback_locket"),
		"Взятие реликвии вызывает микро-флэшбэк")

	GameManager.set_flag("true_epilogue_unlocked")
	assert(GameManager.has_true_epilogue(), "Истинный эпилог открывается после концовок")

	# Пасхалка в меню: при roll < 0.10 появляется силуэт девочки Лизы.
	var menu: Node = load("res://scenes/main.tscn").instantiate()
	add_child(menu)
	assert(menu.choose_stage_figure(0.05), "При 1 из 10 в меню появляется силуэт девочки")
	assert(not menu.choose_stage_figure(0.50), "В остальных случаях появляется ОНО")
	menu.queue_free()
	HUD.set_gameplay_ui_visible(true)

	# Горячие клавиши J и 1..9.
	GameManager.add_item("wrench")
	assert(HUD.handle_hotkey(KEY_J), "Клавиша J переключает дневник")
	assert(HUD.handle_hotkey(KEY_1), "Клавиша 1 выбирает первый предмет инвентаря")
	HUD._journal_panel.visible = false

	# Сброс достижений (#99).
	GameManager.unlock_achievement("hiding")
	assert(GameManager.achievements_unlocked() >= 1)
	GameManager.reset_achievements()
	assert(GameManager.achievements_unlocked() == 0, "Кнопка сброса очищает достижения")


## Дверь-проводник в первой комнате ведёт во все восемь новых комнат.
func test_hub_door_leads_to_all_new_rooms() -> void:
	GameManager.reset()

	var chamber: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(chamber)
	var hub: Node = chamber.get_node_or_null("HubDoor")
	assert(hub != null, "В комнате должна быть дверь-проводник")

	var destinations: Array = hub.get_script().get_script_constant_map()["DESTINATIONS"]
	assert(destinations.size() == 8, "Дверь должна вести в восемь новых комнат, а не в %d" % destinations.size())

	var ids: Array = []
	for entry: Dictionary in destinations:
		var id := str(entry.get("id", ""))
		var scene := str(entry.get("scene", ""))
		ids.append(id)
		assert(ResourceLoader.exists(scene), "Нет сцены новой комнаты: " + scene)
		assert(scene == "res://scenes/rooms/%s.tscn" % id, "Комната %s ведёт не туда: %s" % [id, scene])
		var known := false
		for room_info: Dictionary in GameManager.HOUSE_ROOMS:
			if str(room_info.get("id", "")) == id:
				known = true
		assert(known, "Комната %s отсутствует в схеме дома" % id)

	# Именно те комнаты, которые появились позже первых восьми.
	for expected: String in ["vestibule", "lift_shaft", "upper_landing", "music_parlor",
			"radio_room", "laundry", "nursery", "well_yard"]:
		assert(ids.has(expected), "Дверь не ведёт в комнату " + expected)

	# Список пунктов и панель выбора на месте.
	assert(hub.destination_labels().size() == 8, "В панели должно быть восемь пунктов")
	assert(HUD.has_method("open_choice_list"), "HUD должен уметь показывать список переходов")

	chamber.queue_free()
	HUD._close_modal()


# --- Загадки в новых комнатах и их связь со старой цепочкой ----------------

## В каждой новой комнате есть хотя бы одна своя загадка.
func test_every_new_room_has_its_own_puzzle() -> void:
	GameManager.reset()
	var puzzles := {
		"vestibule": ["KeyCabinet", "ThreeLockChest", "FrontDoor"],
		"lift_shaft": ["LiftControls"],
		"upper_landing": ["Dollhouse", "TornPhoto", "MasterChair"],
		"music_parlor": ["Piano", "Chessboard"],
		"radio_room": ["Radio", "Locker"],
		"laundry": ["Beakers"],
		"nursery": ["MusicBox"],
		"well_yard": ["Well"],
	}
	assert(puzzles.size() == 8, "Новых комнат ровно восемь")

	for room_id: String in puzzles:
		var path := "res://scenes/rooms/%s.tscn" % room_id
		assert(ResourceLoader.exists(path), "Нет сцены новой комнаты: " + path)
		var room: Node = load(path).instantiate()
		add_child(room)
		for node_name: String in puzzles[room_id]:
			assert(room.get_node_or_null(node_name) != null,
				"В новой комнате %s нет загадки %s" % [room_id, node_name])
		room.queue_free()


## Каждая новая загадка требует то, что добывается в СТАРЫХ комнатах
## (или в новой ветке, которая на старые опирается) — и без этого не решается.
func test_new_puzzles_are_chained_to_the_old_chain() -> void:
	GameManager.reset()

	var links := [
		{"room": "lift_shaft", "node": "LiftControls", "prop": "requires_item", "value": "lift_crank"},
		{"room": "upper_landing", "node": "Dollhouse", "prop": "requires_flag", "value": "lift_repaired"},
		{"room": "music_parlor", "node": "Piano", "prop": "requires_item", "value": "crowbar"},
		{"room": "laundry", "node": "Beakers", "prop": "requires_flag", "value": "hatch_open"},
		{"room": "nursery", "node": "MusicBox", "prop": "requires_item", "value": "dollhouse_key"},
		{"room": "radio_room", "node": "Radio", "prop": "requires_flag", "value": "lights_on"},
	]
	for link: Dictionary in links:
		var room: Node = load("res://scenes/rooms/%s.tscn" % link["room"]).instantiate()
		add_child(room)
		var puzzle: Node = room.get_node(str(link["node"]))
		assert(str(puzzle.get(str(link["prop"]))) == str(link["value"]),
			"Загадка %s в %s должна требовать %s = %s, а требует %s" % [
				link["node"], link["room"], link["prop"], link["value"],
				str(puzzle.get(str(link["prop"])))
			])
		room.queue_free()

	# Пока условие не выполнено, загадка даже не открывается.
	GameManager.reset()
	var laundry: Node = load("res://scenes/rooms/laundry.tscn").instantiate()
	add_child(laundry)
	laundry.get_node("Beakers").interact()
	assert(not HUD.is_modal_open(), "Без воды в трубах панель мензурок не открывается")
	assert(not GameManager.has_flag("beakers_solved"), "И загадка не решается")

	GameManager.set_flag("hatch_open")
	laundry.get_node("Beakers").interact()
	assert(HUD.is_modal_open(), "С открытыми вентилями загадка открывается")
	HUD._close_modal()
	laundry.queue_free()

	# Лом из кабинета отгибает прибитую крышку пианино.
	GameManager.reset()
	var parlor: Node = load("res://scenes/rooms/music_parlor.tscn").instantiate()
	add_child(parlor)
	parlor.get_node("Piano").interact()
	assert(not HUD.is_modal_open(), "Прибитую крышку без лома не отогнуть")
	GameManager.add_item("crowbar")
	parlor.get_node("Piano").interact()
	assert(HUD.is_modal_open(), "С ломом пианино открывается")
	HUD._close_modal()
	parlor.queue_free()

	# Приёмник в радиорубке мёртв без тока из коридора.
	GameManager.reset()
	var radio: Node = load("res://scenes/rooms/radio_room.tscn").instantiate()
	add_child(radio)
	radio.get_node("Radio").interact()
	assert(not HUD.is_modal_open(), "Без тока приёмник не настроить")
	GameManager.set_flag("lights_on")
	radio.get_node("Radio").interact()
	assert(HUD.is_modal_open(), "С током приёмник включается")
	HUD._close_modal()
	radio.queue_free()


## Ключница в прихожей — своя загадка прихожей, и код её растёт из старых дат.
func test_vestibule_key_cabinet_chains_to_old_years() -> void:
	GameManager.reset()
	var vest: Node = load("res://scenes/rooms/vestibule.tscn").instantiate()
	add_child(vest)

	var cabinet: Node = vest.get_node_or_null("KeyCabinet")
	assert(cabinet != null, "В прихожей должна быть своя загадка — ключница")
	assert(cabinet.code == "3863", "Код ключницы — сумма лет дома, а не %s" % cabinet.code)
	assert(int(cabinet.code) == 1889 + 1974, "Код должен сходиться с двумя старыми датами")
	assert(cabinet.success_item == "lift_crank", "Ключница выдаёт заводную рукоятку для лифта")
	assert(GameManager.ITEM_DATA.has("lift_crank"), "Рукоятка должна быть описана как предмет")

	# Обе даты берутся в старой комнате, и без них код не собрать.
	vest.get_node("CabinetNote").interact()
	assert(GameManager.has_journal("cabinet_code"), "Надпись под ключницей объясняет код")
	assert(GameManager.notes_total() >= 14, "Записка ключницы входит в коллекцию дома")

	cabinet._on_solved()
	assert(GameManager.has_flag("cabinet_open"), "Ключница отмечена как открытая")
	assert(GameManager.has_item("lift_crank"), "После кода в руках рукоятка")

	vest.queue_free()


## Новая цепочка целиком: каждый шаг опирается на добытое раньше и ведёт
## к двум новым концовкам. Это доказательство, что связи не обрываются.
func test_new_chain_links_into_old_puzzles_and_reaches_new_endings() -> void:
	GameManager.reset()
	GameManager.achievements.clear()
	GameManager.reset_counters()

	# 1. СТАРАЯ КОМНАТА: замок -> ящик -> сундук -> ключ; и год постройки 1889.
	var chamber: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(chamber)
	chamber.get_node("WallLock")._on_solved()
	chamber.get_node("SecretBox").interact()
	chamber.get_node("Chest").interact()
	chamber.get_node("WindowSill").interact()
	assert(GameManager.has_item("main_key"), "Главный ключ из старой комнаты")
	assert(GameManager.has_journal("house_year"), "Год постройки 1889 берётся под окном")

	# 2. СТАРАЯ КОМНАТА: сейф за портретом -> предохранитель; СТАРЫЙ КОРИДОР: ток.
	chamber.get_node("Painting")._on_solved()
	chamber.get_node("Painting").interact()
	assert(GameManager.has_item("fuse"))
	chamber.queue_free()

	var corridor: Node = load("res://scenes/rooms/corridor.tscn").instantiate()
	add_child(corridor)
	corridor.get_node("FuseBox").interact()
	assert(GameManager.has_flag("lights_on"), "Щиток в коридоре даёт ток")
	corridor.queue_free()

	# 3. ПРИХОЖАЯ (новая): ключница, код = 1889 + 1974 -> заводная рукоятка.
	var vest: Node = load("res://scenes/rooms/vestibule.tscn").instantiate()
	add_child(vest)
	var cabinet: Node = vest.get_node("KeyCabinet")
	vest.get_node("CabinetNote").interact()
	assert(GameManager.has_journal("cabinet_code"), "Записка ключницы прочитана")
	cabinet._on_solved()
	assert(GameManager.has_item("lift_crank"), "Ключница даёт заводную рукоятку")

	# 4. ЛИФТ (новая): без рукоятки не открыть, с ней — подъём наверх.
	var shaft: Node = load("res://scenes/rooms/lift_shaft.tscn").instantiate()
	add_child(shaft)
	var controls: Node = shaft.get_node("LiftControls")
	assert(GameManager.has_item(controls.requires_item), "Лифт требует именно рукоятку из прихожей")
	controls._on_solved()
	assert(GameManager.has_flag("lift_repaired"), "Противовесы уравновешены")
	shaft.queue_free()

	# 5. ВТОРОЙ ЭТАЖ (новая): макет открыт только с поднятым лифтом -> ключик.
	var upper: Node = load("res://scenes/rooms/upper_landing.tscn").instantiate()
	add_child(upper)
	var dollhouse: Node = upper.get_node("Dollhouse")
	assert(GameManager.has_flag(dollhouse.requires_flag), "Макет требует поднятый лифт")
	dollhouse._on_solved()
	assert(GameManager.has_item("dollhouse_key"), "Макет даёт крошечный ключик")

	# 6. ДЕТСКАЯ (новая): шкатулку открывает ключик со второго этажа -> медальон.
	var nursery: Node = load("res://scenes/rooms/nursery.tscn").instantiate()
	add_child(nursery)
	var music_box: Node = nursery.get_node("MusicBox")
	assert(GameManager.has_item(music_box.requires_item), "Шкатулка требует ключик с макета")
	music_box._on_solved()
	music_box.interact()
	assert(GameManager.has_item("locket"), "Медальон Лизы Вороновой")
	nursery.queue_free()

	# 7. СТАРЫЙ КАБИНЕТ: ящик -> гаечный ключ и лом.
	var study: Node = load("res://scenes/rooms/study.tscn").instantiate()
	add_child(study)
	study.get_node("Drawer")._on_solved()
	study.get_node("Wrench").interact()
	study.get_node("Crowbar").interact()
	assert(GameManager.has_item("wrench") and GameManager.has_item("crowbar"))
	study.queue_free()

	# 8. СТАРЫЙ ПОДВАЛ: вентили (нужен гаечный ключ) -> вода в трубах.
	var basement: Node = load("res://scenes/rooms/basement.tscn").instantiate()
	add_child(basement)
	basement.get_node("PipeValves")._on_solved()
	assert(GameManager.has_flag("hatch_open"), "Вентили открыты")
	basement.queue_free()

	# 9. ПРАЧЕЧНАЯ (новая): без воды не налить, с водой -> конь и обрывок фото.
	var laundry: Node = load("res://scenes/rooms/laundry.tscn").instantiate()
	add_child(laundry)
	var beakers: Node = laundry.get_node("Beakers")
	assert(GameManager.has_flag(beakers.requires_flag), "Вода идёт после вентилей в подвале")
	beakers._on_solved()
	assert(GameManager.has_item("chess_knight") and GameManager.has_item("photo_piece_1"))
	laundry.queue_free()

	# 10. ГОСТИНАЯ (новая): пианино — лом из кабинета; шахматы — конь из прачечной.
	var parlor: Node = load("res://scenes/rooms/music_parlor.tscn").instantiate()
	add_child(parlor)
	var piano: Node = parlor.get_node("Piano")
	assert(GameManager.has_item(piano.requires_item), "Пианино требует лом из кабинета")
	piano._on_solved()
	assert(GameManager.has_item("chess_knight"), "Конь нужен для шахмат")
	parlor.get_node("Chessboard")._on_solved()
	assert(GameManager.has_item("master_ring"), "Шахматы дают перстень Хозяина")
	parlor.queue_free()

	# 11. ВТОРОЙ ЭТАЖ: четыре обрывка -> семейное фото; перстень -> 5-я концовка.
	upper.get_node("TornPhoto").interact()
	assert(GameManager.has_item("family_photo"), "Семейный снимок Вороновых собран")
	var chair: Node = upper.get_node("MasterChair")
	chair.interact()
	chair.interact()
	assert(GameManager.has_achievement("new_master"), "5-я концовка «Новый Хозяин дома»")
	assert(GameManager.ending_image == "res://assets/generated/mono_end_new_master.png")
	upper.queue_free()
	HUD._ending.visible = false

	# 12. СТАРЫЕ КЛАДОВАЯ и ТАЙНИК: керосин, спички и первый ключ от сундука.
	var pantry: Node = load("res://scenes/rooms/pantry.tscn").instantiate()
	add_child(pantry)
	pantry.get_node("Cabinet")._on_solved()
	assert(GameManager.has_item("kerosene"))
	pantry.queue_free()

	var hideout: Node = load("res://scenes/rooms/hideout.tscn").instantiate()
	add_child(hideout)
	hideout.get_node("Safe")._on_solved()
	hideout.get_node("Cloth").interact()
	assert(GameManager.has_item("matches") and GameManager.has_item("tri_key_1"))
	hideout.queue_free()

	# 13. СТАРЫЙ ПОДПОЛ: лампа на керосине и спичках -> свет в подполе.
	var sub: Node = load("res://scenes/rooms/subcellar.tscn").instantiate()
	add_child(sub)
	sub.get_node("Lantern").interact()
	assert(GameManager.has_flag("lamp_lit"), "Лампа в подполе горит")
	sub.queue_free()

	# 14. РАДИОРУБКА (новая): приёмник требует ток -> шкафчик -> ключ II.
	var radio: Node = load("res://scenes/rooms/radio_room.tscn").instantiate()
	add_child(radio)
	var tuner: Node = radio.get_node("Radio")
	assert(GameManager.has_flag(tuner.requires_flag), "Радио требует ток из коридора")
	tuner._on_tuned()
	radio.get_node("Locker")._on_solved()
	assert(GameManager.has_item("tri_key_2"), "Шкафчик в радиорубке даёт ключ II")
	radio.queue_free()

	# 15. КОЛОДЕЗНЫЙ ДВОР (новая): код по табличке -> ключ III.
	var yard: Node = load("res://scenes/rooms/well_yard.tscn").instantiate()
	add_child(yard)
	yard.get_node("Well")._on_solved()
	assert(GameManager.has_item("tri_key_3"), "Колодец даёт ключ III")
	yard.queue_free()

	# 16. ПРИХОЖАЯ: три ключа -> Ключ Хозяина; медальон + ключ -> 4-я концовка.
	vest.get_node("ThreeLockChest").interact()
	assert(GameManager.has_item("master_seal"), "Три замка дают Ключ Хозяина")
	assert(GameManager.combine_items("locket", "master_seal") != "")
	assert(GameManager.has_item("sealed_locket_key"), "Медальон и ключ соединяются")

	var front: Node = vest.get_node("FrontDoor")
	front.interact()
	front.interact()
	assert(GameManager.has_achievement("front_door"), "4-я концовка «Парадная дверь»")
	assert(GameManager.ending_image == "res://assets/generated/mono_end_front_door.png")

	vest.queue_free()
	HUD._ending.visible = false
	GameManager.achievements.clear()
	GameManager.reset_counters()
