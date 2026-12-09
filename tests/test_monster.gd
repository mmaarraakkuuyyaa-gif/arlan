extends Node
## Тесты «Оно»: три мигания света, укрытия и поимка.

const ROOMS := [
	"res://scenes/rooms/chamber.tscn",
	"res://scenes/rooms/corridor.tscn",
	"res://scenes/rooms/basement.tscn",
	"res://scenes/rooms/study.tscn",
	"res://scenes/rooms/attic.tscn",
	"res://scenes/rooms/pantry.tscn",
	"res://scenes/rooms/hideout.tscn",
	"res://scenes/rooms/subcellar.tscn",
]


## В каждой комнате должно быть хотя бы одно укрытие.
func test_every_room_has_a_hiding_place() -> void:
	for path: String in ROOMS:
		Monster.reset()
		var room: Node = load(path).instantiate()
		add_child(room)
		assert(get_tree().get_nodes_in_group("hide").size() >= 1, "Нет укрытия в " + path)
		room.queue_free()


## Клик по укрытию вне визита объясняет правило игры.
func test_hide_spot_teaches_the_rule() -> void:
	Monster.reset()
	GameManager.reset()
	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)

	room.get_node("HideSpot").interact()
	assert(GameManager.has_journal("hiding"), "Укрытие должно объяснить, как прятаться")
	room.queue_free()


## Сколько миганий и сколько времени на прятки заложено в правилах.
func test_visit_rules() -> void:
	var consts: Dictionary = Monster.get_script().get_script_constant_map()
	assert(int(consts["WARN_FLICKERS"]) == 3, "Свет должен мигать ровно три раза")
	assert(float(consts["HIDE_TIME"]) >= 5.0, "На прятки должно хватать времени")


## Вне визита укрытие не спасает.
func test_hiding_only_works_during_a_visit() -> void:
	Monster.reset()
	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)

	var spot: Node = room.get_node("HideSpot")
	assert(not Monster.player_hid(spot), "Вне визита укрытие не срабатывает")
	assert(not Monster.is_active())
	room.queue_free()


## Свет погас -> укрытие подсвечено -> клик спасает.
func test_hiding_saves_the_player() -> void:
	Monster.reset()
	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)

	var spot: Node = room.get_node("HideSpot")
	var marker: Sprite2D = spot.get_node("Marker")

	Monster._enter_dark()
	assert(Monster.is_active(), "После миганий визит должен быть активен")
	assert(Monster.blocks_interaction(), "В темноте клики по комнате запрещены")
	assert(marker.visible, "Укрытие должно подсвечиваться в темноте")

	assert(Monster.player_hid(spot), "Клик по укрытию должен спасти")
	assert(not marker.visible, "После укрытия подсветка гаснет")

	Monster._survive()
	assert(not Monster.is_active(), "После визита монстр успокаивается")
	assert(not marker.visible)
	room.queue_free()


## Не успел спрятаться — игра заканчивается поимкой.
func test_catch_ends_the_game() -> void:
	Monster.reset()
	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)

	var ended: Array = [false]
	GameManager.game_ended.connect(func(_title: String, _text: String) -> void: ended[0] = true)

	Monster._enter_dark()
	Monster._caught()
	await get_tree().create_timer(2.1).timeout

	assert(ended[0], "Если не спрятаться, игра должна закончиться")
	room.queue_free()
	Monster.reset()


## После рестарта монстр снова обычный, а не «поймавший».
func test_reset_clears_the_visit() -> void:
	Monster.reset()
	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)
	Monster._enter_dark()
	Monster.reset()
	assert(not Monster.is_active(), "Сброс должен прекращать визит")
	room.queue_free()