extends Node
## ---------------------------------------------------------------------------
## Walker — второй монстр: «Ходок» (Autoload "Walker").
##
## ЧЕМ ОТЛИЧАЕТСЯ ОТ ОНО (Monster):
##   Monster приходит по таймеру и застаёт вас где угодно — от него только
##   укрытие. Walker же БРОДИТ по комнатам дома. Услышав шаги за дверью,
##   можно УЙТИ в соседнюю комнату и разминуться с ним — или спрятаться.
##
## ЛОГИКА:
##   * каждые STEP_MIN..STEP_MAX секунд он переходит в соседнюю комнату;
##   * если заходит туда, где вы, — «ШАГИ ЗА ДВЕРЬЮ», короткая пауза;
##   * потом HUNT_TIME секунд: уходите в другую комнату или прячьтесь;
##   * не успели — вопль, скример и конец игры.
##
## На «спокойной» сложности (частота 0) он не ходит вовсе.
## ---------------------------------------------------------------------------

signal state_changed(new_state: int)

enum State { ROAMING, WARNING, HUNTING, HIDDEN, CAUGHT }

## Кто с кем соединён. Ключи — имена файлов комнат без расширения.
const GRAPH := {
	"chamber": ["corridor"],
	"corridor": ["chamber", "study", "pantry", "attic", "basement", "vestibule"],
	"vestibule": ["corridor", "lift_shaft"],
	"lift_shaft": ["vestibule", "upper_landing"],
	"upper_landing": ["lift_shaft", "music_parlor"],
	"music_parlor": ["upper_landing"],
	"study": ["corridor", "hideout"],
	"pantry": ["corridor"],
	"hideout": ["study"],
	"attic": ["corridor", "radio_room"],
	"radio_room": ["attic"],
	"basement": ["corridor", "subcellar", "laundry"],
	"laundry": ["basement"],
	"subcellar": ["basement", "nursery", "well_yard"],
	"nursery": ["subcellar"],
	"well_yard": ["subcellar"],
}

const STEP_MIN := 11.0
const STEP_MAX := 19.0
const WARN_TIME := 1.8
const HUNT_TIME := 7.0

var state: State = State.ROAMING
var current_room: String = "attic"
## Комната, где Ходок был перед последним шагом — там остаются его следы.
var last_visited_room: String = ""

var _timer: float = 0.0
var _hunt_room: String = ""
var _stopped: bool = false
var _rng := RandomNumberGenerator.new()

## Светлый силуэт Ходка — его видно в тёмном проёме комнаты.
const STALKER_TEXTURE := "res://assets/generated/mono_stalker.png"
const FIGURE_FADE := 0.45

var _layer: CanvasLayer
var _prompt: Label
var _counter: Label
var _figure: Sprite2D = null


func _ready() -> void:
	_rng.randomize()
	GameManager.game_ended.connect(_on_game_ended)
	_create_ui()
	reset()


## Новая игра: Ходок снова бродит по дому, подальше от игрока.
func reset() -> void:
	state = State.ROAMING
	_stopped = false
	_hide_prompt()
	_set_figure(false)
	current_room = "attic"
	last_visited_room = ""
	_schedule_next()


## Оставил ли Ходок свежие следы в этой комнате.
func left_traces_in(room_id: String) -> bool:
	return room_id != "" and (last_visited_room == room_id or current_room == room_id)


## Находится ли Ходок в этой или соседней комнате (для стука сердца).
func is_near_room(room_id: String) -> bool:
	if room_id == "":
		return false
	if current_room == room_id:
		return true
	var neighbors: Array = GRAPH.get(room_id, [])
	return neighbors.has(current_room)


# --- Силуэт в проёме -------------------------------------------------------
## Показать или спрятать Ходка. Он стоит в дверном проёме той комнаты,
## где сейчас игрок, — чтобы было видно, ОТКУДА надо уходить.
func _set_figure(shown: bool) -> void:
	if shown:
		_ensure_figure()
	if _figure == null or not is_instance_valid(_figure):
		return

	var target := 0.85 if shown else 0.0
	if is_equal_approx(_figure.modulate.a, target):
		return
	var tween := create_tween()
	tween.tween_property(_figure, "modulate:a", target, FIGURE_FADE)


func _ensure_figure() -> void:
	if _figure != null and is_instance_valid(_figure):
		return
	var scene := get_tree().current_scene
	if scene == null:
		return

	_figure = Sprite2D.new()
	_figure.texture = load(STALKER_TEXTURE)
	_figure.position = _doorway_position(scene)
	_figure.modulate = Color(1, 1, 1, 0)
	_figure.z_index = 60
	scene.add_child(_figure)


## Проём, в котором стоит Ходок: первая дверь комнаты. Если дверей нет —
## центр комнаты, чуть выше пола.
func _doorway_position(scene: Node) -> Vector2:
	for child: Node in scene.get_children():
		if child is Node2D and child.name.contains("Door"):
			return (child as Node2D).position + Vector2(0.0, 40.0)
	for child: Node in scene.get_children():
		if child is Node2D and child.name.contains("Gate"):
			return (child as Node2D).position + Vector2(0.0, 40.0)
	return Vector2(640.0, 330.0)


## Идёт ли охота прямо сейчас.
func is_hunting() -> bool:
	return state == State.HUNTING or state == State.WARNING


## Игрок спрятался от Ходока. true — укрытие сработало.
func player_hid(_spot: Node) -> bool:
	if state != State.HUNTING:
		return false
	state = State.HIDDEN
	_show_prompt("ВЫ СПРЯТАЛИСЬ", "Шаги совсем рядом…")
	Sfx.play("step", -12.0)
	state_changed.emit(state)
	return true


func _process(delta: float) -> void:
	if _stopped:
		return

	var room := _player_room()
	if room == "" or not GRAPH.has(room):
		return
	# Пока открыта головоломка, ходить нечестно: игрок не может ни уйти, ни спрятаться.
	if HUD.is_modal_open() or HUD.is_ending_shown():
		return

	match state:
		State.ROAMING:
			_set_figure(false)
			_timer -= delta * Settings.monster_rate()
			if _timer <= 0.0:
				_step_to_next_room(room)
		State.WARNING:
			_set_figure(true)
			_timer -= delta
			if _timer <= 0.0:
				_begin_hunt()
		State.HUNTING:
			_set_figure(true)
			_timer -= delta
			if _player_room() != _hunt_room:
				GameManager.unlock_achievement("walker_escaped")
				_escaped()
				return
			_refresh_counter()
			if _timer <= 0.0:
				_caught()
		State.HIDDEN:
			# Из укрытия видно, как он стоит и ждёт.
			_set_figure(true)
			_timer -= delta
			_refresh_counter()
			if _timer <= 0.0:
				_survived()


# --- Передвижение ---------------------------------------------------------
func _player_room() -> String:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path == "":
		return ""
	return scene.scene_file_path.get_file().get_basename()


func _schedule_next() -> void:
	_timer = _rng.randf_range(STEP_MIN, STEP_MAX)


## Шаг в соседнюю комнату. Если это комната игрока — начинается тревога.
func _step_to_next_room(player_room: String) -> void:
	last_visited_room = current_room
	var neighbors: Array = GRAPH.get(current_room, [])
	if neighbors.is_empty():
		current_room = player_room
	else:
		current_room = str(neighbors[_rng.randi_range(0, neighbors.size() - 1)])

	Sfx.play("step", -10.0)

	if current_room == player_room:
		_begin_warning()
	else:
		_schedule_next()


func _begin_warning() -> void:
	state = State.WARNING
	_timer = WARN_TIME
	_hunt_room = current_room
	_show_prompt("ШАГИ ЗА ДВЕРЬЮ…", "")
	Sfx.play("step", -4.0)
	state_changed.emit(state)


func _begin_hunt() -> void:
	state = State.HUNTING
	_timer = HUNT_TIME
	_show_prompt("ОНО В КОМНАТЕ", "Уходите в другую комнату или прячьтесь")
	state_changed.emit(state)


## Успел уйти в другую комнату — разминулись.
func _escaped() -> void:
	state = State.ROAMING
	_hide_prompt()
	Sfx.play("step", -14.0)
	GameManager.show_message("Вы успели выскользнуть в другую комнату. Шаги остались позади.")
	_schedule_next()
	state_changed.emit(state)


## Отсиделся в укрытии — Ходок ушёл.
func _survived() -> void:
	state = State.ROAMING
	_hide_prompt()
	GameManager.show_message("Шаги удалились. Кажется, пронесло.")

	var neighbors: Array = GRAPH.get(current_room, [])
	if not neighbors.is_empty():
		current_room = str(neighbors[_rng.randi_range(0, neighbors.size() - 1)])
	_schedule_next()
	state_changed.emit(state)


func _caught() -> void:
	state = State.CAUGHT
	_hide_prompt()
	_set_figure(false)
	Sfx.play("howl", 0.0)
	HUD.jumpscare("walker")
	GameManager.note_caught()
	state_changed.emit(state)

	await get_tree().create_timer(1.7).timeout
	GameManager.end_game(
		"ОНО НАШЛО ВАС",
		"Шаги за дверью стихли — а потом дверь открылась сама. "
		+ "Вы не ушли в другую комнату и не успели спрятаться."
	)


func _on_game_ended(_title: String, _text: String) -> void:
	_stopped = true


# --- Свой слой подсказок --------------------------------------------------
func _refresh_counter() -> void:
	if _counter != null:
		_counter.text = "Уходите или прячьтесь: %d" % maxi(0, ceili(_timer))


func _create_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 26
	add_child(_layer)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.offset_top = 128.0
	box.offset_left = -340.0
	box.offset_right = 340.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(box)

	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 34)
	_prompt.add_theme_color_override("font_color", Color(0.98, 0.86, 0.7))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_prompt)

	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", 22)
	_counter.add_theme_color_override("font_color", Color(0.9, 0.84, 0.7))
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_counter)

	_hide_prompt()


func _show_prompt(title: String, subtitle: String) -> void:
	if _prompt == null:
		return
	_prompt.text = title
	_counter.text = subtitle
	_prompt.visible = true
	_counter.visible = true


func _hide_prompt() -> void:
	if _prompt != null:
		_prompt.text = ""
		_prompt.visible = false
	if _counter != null:
		_counter.text = ""
		_counter.visible = false