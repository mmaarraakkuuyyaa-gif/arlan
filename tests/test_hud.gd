extends Node
## Проверки интерфейса и «проблем со светом»:
## выход из головоломки, подсказка по таймеру, фигура в темноте.

func test_modal_can_be_closed() -> void:
	HUD.open_number_pad("Тестовый замок", "1", func() -> void: pass)
	assert(HUD._modal_panel.visible, "Панель должна открыться")

	HUD._close_modal()
	assert(not HUD._modal_panel.visible, "Панель должна закрыться")


func test_hint_is_available_immediately() -> void:
	GameManager.reset()
	HUD._hint_cooldown = 0.0

	HUD.open_number_pad("Тестовый замок", "1", func() -> void: pass, "это подсказка", "hint_test")

	assert(HUD._hint_button.visible, "Кнопка подсказки должна быть видна сразу")
	assert(not HUD._hint_button.disabled, "Подсказка доступна сразу, без ожидания")

	HUD._close_modal()


func test_hint_goes_on_two_minute_cooldown() -> void:
	GameManager.reset()
	HUD._hint_cooldown = 0.0

	HUD.open_number_pad("Замок", "1", func() -> void: pass, "подсказка", "cooldown_test")
	HUD._on_hint_pressed()

	assert(HUD._modal_hint.visible, "Подсказка должна показаться по кнопке")
	assert(HUD._hint_cooldown == 120.0, "После использования — перезарядка ровно 2 минуты")
	assert(HUD._hint_button.disabled, "Пока идёт перезарядка, кнопка недоступна")

	HUD._close_modal()
	HUD._hint_cooldown = 0.0
	HUD._refresh_hint_button()


func test_hint_cooldown_ticks_down() -> void:
	HUD._hint_cooldown = 3.0
	HUD._refresh_hint_button()
	HUD._on_puzzle_tick()
	assert(HUD._hint_cooldown < 3.0, "Перезарядка должна уменьшаться раз в секунду")

	HUD._hint_cooldown = 0.0
	HUD._refresh_hint_button()
	assert(not HUD._hint_button.disabled, "Когда перезарядка кончилась, кнопка снова доступна")


func test_shadow_figure_hidden_by_default() -> void:
	var chamber: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(chamber)
	await get_tree().physics_frame

	assert(not chamber.get_node("ShadowFigure").visible, "Фигура не должна быть видна при свете")
	chamber.free()


func test_shadow_figure_appears_in_darkness() -> void:
	var chamber: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(chamber)
	await get_tree().physics_frame

	var figure: Node = chamber.get_node("ShadowFigure")
	figure.appeared_chance = 1.0   # убираем случайность

	figure._on_darkness_changed(true)
	assert(figure.visible, "В темноте фигура должна появиться")

	figure._on_darkness_changed(false)
	await get_tree().create_timer(0.6).timeout
	assert(not figure.visible, "При свете фигура должна исчезнуть")

	chamber.free()


func test_navigation_history() -> void:
	Navigation._history.clear()
	Navigation.enter_room("res://scenes/rooms/chamber.tscn")
	assert(not Navigation.can_go_back(), "Из первой комнаты назад хода нет")

	Navigation.enter_room("res://scenes/rooms/corridor.tscn")
	assert(Navigation.can_go_back(), "Из коридора можно вернуться")
	assert(
		Navigation.previous_room() == "res://scenes/rooms/chamber.tscn",
		"Назад из коридора — в комнату"
	)

	Navigation.enter_room("res://scenes/rooms/basement.tscn")
	assert(
		Navigation.previous_room() == "res://scenes/rooms/corridor.tscn",
		"Назад из подвала — в коридор"
	)


func test_new_game_clears_history() -> void:
	GameManager.reset()   # пустой инвентарь = новая игра
	Navigation.enter_room("res://scenes/rooms/basement.tscn")
	Navigation.enter_room("res://scenes/rooms/chamber.tscn")
	assert(not Navigation.can_go_back(), "Новая игра должна очищать историю")


func test_monster_scare_hides_it() -> void:
	var chamber: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(chamber)
	await get_tree().physics_frame

	var figure: Node = chamber.get_node("ShadowFigure")
	figure.appeared_chance = 1.0

	figure._on_darkness_changed(true)
	assert(figure.visible, "Сначала монстр должен появиться")

	var hit: Node = figure.get_node_or_null("HitArea")
	assert(hit != null, "У монстра должна быть зона клика")
	assert(hit.input_pickable, "Видимого монстра можно кликнуть")

	figure.scare()
	assert(not figure.visible, "После скримера монстр исчезает")
	assert(not hit.input_pickable, "Невидимого монстра кликнуть нельзя")

	chamber.free()


func test_lighting_node_is_registered() -> void:
	var chamber: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(chamber)
	await get_tree().physics_frame

	var lighting: Node = chamber.get_node("Dark")
	assert(lighting.is_in_group("lighting"), "Узел света должен быть в группе lighting")
	assert(lighting is CanvasModulate, "Узел света должен быть CanvasModulate")
	chamber.free()