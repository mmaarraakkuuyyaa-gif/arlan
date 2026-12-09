extends Node
## ---------------------------------------------------------------------------
## Ambience — тихий ужас между делом (Autoload "Ambience").
##
## В доме время от времени смеётся девочка. Смех звучит неровно: паузы идут
## по кругу — 2, 10, 20, 5 секунд, — поэтому к нему невозможно привыкнуть
## и никогда не знаешь, когда он ударит снова.
##
## Смех ничего не делает. Он просто есть. От него только холод по спине.
## ---------------------------------------------------------------------------

## Паузы между смехом в секундах. Цикл повторяется без конца.
const DELAYS := [2.0, 10.0, 20.0, 5.0]
## Смех тихий: он где-то за стеной, а не в комнате.
const GIGGLE_DB := -13.0

## Когда ОНО или Ходок рядом, она не выдерживает и смеётся почти без пауз.
const NEAR_DELAYS := [1.5, 3.0, 2.0, 4.0]
const NEAR_DB := -4.0
## Запершись в укрытии, её не слышно вовсе.
const HUSHED_DB := -30.0
## В детской она совсем рядом.
const NURSERY_ROOM := "nursery"
const NURSERY_DB := -2.0

var _index: int = 0
var _timer: float = 0.0
var _stopped: bool = false
## Стук сердца при опасности и боязнь темноты (сужение экрана).
var _heartbeat_timer: float = 0.0
var _breath_timer: float = 4.0
var darkness_exposure: float = 0.0


func _ready() -> void:
	GameManager.game_ended.connect(_on_game_ended)
	reset()


## Новая игра: смех снова начинается с первой паузы.
func reset() -> void:
	_stopped = false
	_index = 0
	_timer = DELAYS[0]
	_heartbeat_timer = 0.0
	_breath_timer = 4.0
	darkness_exposure = 0.0


func _process(delta: float) -> void:
	# В меню, катсцене и на финальном экране смеха нет.
	if _stopped or HUD.is_ending_shown() or not _in_room():
		return
	_tick(delta)
	_tick_heartbeat(delta)
	_tick_darkness_fear(delta)


## Стук сердца: ускоряется, когда ОНО или Ходок рядом или в соседней комнате.
func _tick_heartbeat(delta: float) -> void:
	var room: String = _current_room_id()
	var danger_high: bool = _monsters_near()
	var danger_near: bool = not danger_high and Walker.is_near_room(room)
	if not danger_high and not danger_near:
		_heartbeat_timer = 0.0
		return

	_heartbeat_timer -= delta
	if _heartbeat_timer > 0.0:
		return
	var interval := 0.62 if danger_high else 1.18
	var db := -5.0 if danger_high else -12.0
	Sfx.play("heartbeat", db)
	_heartbeat_timer = interval


## Боязнь темноты: если в комнате темно, края экрана сжимаются и слышно дыхание.
func _tick_darkness_fear(delta: float) -> void:
	var dark_now := _is_room_dark()
	if dark_now:
		darkness_exposure = clampf(darkness_exposure + delta * 0.18, 0.0, 1.0)
		_breath_timer -= delta
		if _breath_timer <= 0.0 and darkness_exposure > 0.35:
			Sfx.play("breath", -8.0)
			_breath_timer = 4.2
	else:
		darkness_exposure = maxf(0.0, darkness_exposure - delta * 0.45)
		_breath_timer = 3.0

	HUD.apply_darkness_fear(darkness_exposure)


func _is_room_dark() -> bool:
	if Monster.state == Monster.State.DARK or Monster.state == Monster.State.HIDDEN:
		return true
	var light := get_tree().get_first_node_in_group("lighting") as CanvasModulate
	if light == null:
		return false
	return light.color.r < 0.48


func _current_room_id() -> String:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path == "":
		return ""
	return scene.scene_file_path.get_file().get_basename()


## Отсчёт до следующего смеха. Вынесен из _process, чтобы это можно было
## проверить тестом, не дожидаясь реальных секунд.
func _tick(delta: float) -> void:
	# Спрятались — она притихает: слышно только дыхание за стеной.
	if Monster.is_player_hiding():
		_timer = maxf(_timer, 1.0)
		Sfx.play("giggle", HUSHED_DB)
		return

	_timer -= delta
	if _timer > 0.0:
		return

	Sfx.play("giggle", _volume_db())
	_index = (_index + 1) % DELAYS.size()
	_timer = next_delay()


## Сколько секунд осталось до следующего смеха (нужно тестам и подсказкам).
## Рядом с ОНО или Ходоком она смеётся почти без перерыва.
func next_delay() -> float:
	if _monsters_near():
		return NEAR_DELAYS[_index % NEAR_DELAYS.size()]
	return DELAYS[_index]


## Как громко звучит смех прямо сейчас.
func _volume_db() -> float:
	if _in_nursery():
		return NURSERY_DB
	if _monsters_near():
		return NEAR_DB
	return GIGGLE_DB


## ОНО пришло или Ходок вошёл в комнату — она это чувствует.
func _monsters_near() -> bool:
	return Monster.is_active() or Walker.is_hunting()


func _in_nursery() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path.get_file().get_basename() == NURSERY_ROOM


## Смех слышен только в комнатах дома: не в меню, не в катсцене, не в титрах.
func _in_room() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.scene_file_path.begins_with("res://scenes/rooms/")


func _on_game_ended(_title: String, _text: String) -> void:
	_stopped = true