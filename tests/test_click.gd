extends Node
## Проверка хотспотов: в ожидаемых точках экрана должны лежать нужные Area2D.
## Именно так ломается point-and-click — когда зона клика не совпадает
## с нарисованным предметом. Здесь мы спрашиваем физику: «кто в этой точке?».

## Вернуть имена Area2D, которые физика находит в точке (в координатах экрана).
func _colliders_at(point: Vector2) -> Array:
	var space: PhysicsDirectSpaceState2D = get_viewport().world_2d.direct_space_state
	var params := PhysicsPointQueryParameters2D.new()
	params.position = point
	params.collide_with_bodies = false
	params.collide_with_areas = true
	var hits: Array = space.intersect_point(params, 16)
	var names: Array = []
	for hit: Dictionary in hits:
		var collider: Object = hit.get("collider")
		if collider != null:
			names.append(collider.name)
	return names


func test_chamber_hotspots_are_where_they_look() -> void:
	GameManager.reset()
	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)
	await get_tree().physics_frame

	var expected := {
		Vector2(830, 340): "Painting",
		Vector2(150, 380): "Note",
		Vector2(430, 600): "Chest",
		Vector2(1060, 240): "WallLock",
		Vector2(1224, 335): "Door",
		Vector2(131, 456): "Bed",
		Vector2(862, 131): "Window",
		Vector2(634, 44): "Bulb",
		Vector2(530, 288): "HubDoor",
	}
	for point: Vector2 in expected:
		var want: String = expected[point]
		var got: Array = _colliders_at(point)
		assert(got.has(want), "В точке %s ожидался %s, а найдено: %s" % [point, want, got])

	room.queue_free()


func test_corridor_and_basement_hotspots() -> void:
	var corridor: Node = load("res://scenes/rooms/corridor.tscn").instantiate()
	add_child(corridor)
	await get_tree().physics_frame

	assert(_colliders_at(Vector2(50, 306)).has("FuseBox"), "Щиток не под курсором")
	assert(_colliders_at(Vector2(647, 365)).has("BasementDoor"), "Дверь в подвал не под курсором")
	assert(_colliders_at(Vector2(200, 365)).has("Doorway1"), "Дверь 1 не под курсором")
	assert(_colliders_at(Vector2(1159, 365)).has("Doorway5"), "Дверь 5 не под курсором")
	corridor.queue_free()

	var basement: Node = load("res://scenes/rooms/basement.tscn").instantiate()
	add_child(basement)
	await get_tree().physics_frame

	assert(_colliders_at(Vector2(705, 66)).has("PipeValves"), "Вентили не под курсором")
	assert(_colliders_at(Vector2(643, 665)).has("Hatch"), "Люк не под курсором")
	assert(_colliders_at(Vector2(56, 456)).has("Stairs"), "Лестница не под курсором")
	basement.queue_free()


func test_hidden_secret_box_is_not_clickable() -> void:
	GameManager.reset()
	var room: Node = load("res://scenes/rooms/chamber.tscn").instantiate()
	add_child(room)
	await get_tree().physics_frame

	var box: Node = room.get_node("SecretBox")

	# До решения кода ящик скрыт и не должен ловить клики.
	assert(not box.visible, "До решения кода ящик должен быть скрыт")
	assert(not box.input_pickable, "Скрытый ящик не должен быть кликабельным")

	# После решения кода он появляется и становится кликабельным.
	GameManager.set_flag("code_solved")
	assert(box.visible, "После кода ящик должен стать видимым")
	assert(box.input_pickable, "После кода ящик должен стать кликабельным")

	room.queue_free()