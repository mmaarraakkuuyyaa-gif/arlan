extends Node
## ---------------------------------------------------------------------------
## Monster — «Оно» (Autoload "Monster").
##
## КУДА ПРИКРЕПИТЬ: ничего прикреплять не нужно, это автозагрузка.
##
## СЦЕНАРИЙ ОДНОГО ВИЗИТА:
##   1) СВЕТ МИГАЕТ ТРИ РАЗА — тревога, около двух секунд, с низким гулом;
##   2) свет ГАСНЕТ совсем — у игрока HIDE_TIME секунд, чтобы успеть
##      спрятаться (укрытие — узел в группе "hide", оно есть в каждой комнате);
##   3) успел спрятаться — ОНО бродит рядом и уходит;
##      не успел — громкий вопль, лицо на весь экран и конец игры.
##
## Укрытия во время темноты подсвечиваются белым пульсирующим кольцом, чтобы
## игрока не наказывали за незнание планировки.
## ---------------------------------------------------------------------------

signal state_changed(new_state: int)

enum State { CALM, WARNING, DARK, HIDDEN, CAUGHT }

## Сколько ждать первого визита после начала игры (секунды).
const FIRST_DELAY_MIN := 42.0
const FIRST_DELAY_MAX := 70.0
## Пауза между визитами.
const NEXT_DELAY_MIN := 70.0
const NEXT_DELAY_MAX := 125.0

## Сколько раз мигает свет перед темнотой (это же число — подсказка в записке).
const WARN_FLICKERS := 3
const FLICKER_DARK_TIME := 0.14
const FLICKER_LIT_TIME := 0.36

## Сколько секунд есть на то, чтобы спрятаться.
const HIDE_TIME := 8.0
## Насколько темно становится во время визита.
const DARK_LEVEL := 0.05

var state: State = State.CALM

var _timer: float = 0.0
var _stopped: bool = false
## Задержка дыхания в укрытии (#35) и память монстра об одном и том же укрытии (#34).
var is_holding_breath: bool = false
var last_hide_spot_id: String = ""
var same_spot_streak: int = 0

var _layer: CanvasLayer
var _prompt: Label
var _countdown: Label
var _light: Node = null
var _figure: Node2D = null


func _ready() -> void:
	# Обычный режим паузы: на экране паузы ОНО не должно подкрадываться.
	GameManager.game_ended.connect(_on_game_ended)
	_create_ui()
	_timer = randf_range(FIRST_DELAY_MIN, FIRST_DELAY_MAX)


func _process(delta: float) -> void:
	if _stopped:
		return

	match state:
		State.CALM:
			# Сложность ускоряет ожидание: на «кошмаре» ОНО приходит втрое чаще,
			# а на «спокойно» не приходит вовсе (rate = 0 — таймер стоит).
			_timer -= delta * Settings.monster_rate()
			if _timer <= 0.0 and _can_start():
				_start_warning()
		State.WARNING:
			_timer -= delta
			if _timer <= 0.0:
				_enter_dark()
		State.DARK:
			_timer -= delta
			_refresh_countdown()
			if _timer <= 0.0:
				_caught()
		State.HIDDEN:
			is_holding_breath = is_holding_breath or Input.is_action_pressed("ui_accept")
			var rate := 1.75 if is_holding_breath else 1.0
			_timer -= delta * rate
			_refresh_countdown()
			if _timer <= 0.0:
				_survive()


# --- Публичное API для укрытий и других объектов ---------------------------
## Включить/выключить задержку дыхания в укрытии (#35).
func set_holding_breath(holding: bool) -> void:
	is_holding_breath = holding
	if state == State.HIDDEN and _prompt != null:
		_prompt.text = "ВЫ ЗАДЕРЖАЛИ ДЫХАНИЕ" if holding else "ВЫ СПРЯТАЛИСЬ"


## Игрок успел спрятаться. true — укрытие сработало.
func player_hid(spot: Node) -> bool:
	if state != State.DARK:
		return false
	var spot_id := str(spot.get_path()) if spot != null and spot.is_inside_tree() else "spot"
	if spot_id == last_hide_spot_id:
		same_spot_streak += 1
	else:
		last_hide_spot_id = spot_id
		same_spot_streak = 1

	state = State.HIDDEN
	_set_markers(false)
	if same_spot_streak >= 3:
		_show_prompt("ОНО ПОМНИТ ЭТО УКРЫТИЕ!", "Зажмите ПРОБЕЛ — не дышите!")
	else:
		_show_prompt("ВЫ СПРЯТАЛИСЬ", "Сидите тихо (ПРОБЕЛ — задержать дыхание)…")
	Sfx.play("step", -10.0)
	_prowl()
	GameManager.note_hidden()
	GameManager.unlock_achievement("hiding")
	state_changed.emit(state)
	return true


## Полный сброс (новая игра): прекращаем визит и заводим таймер заново.
func reset() -> void:
	if is_inside_tree():
		_set_markers(false)
	_hide_prompt()
	if _light != null and _light.has_method("end_event"):
		_light.end_event()
	_light = null
	_figure = null
	state = State.CALM
	_stopped = false
	is_holding_breath = false
	last_hide_spot_id = ""
	same_spot_streak = 0
	_timer = randf_range(FIRST_DELAY_MIN, FIRST_DELAY_MAX)


## Идёт ли визит (свет мигает или уже темно).
func is_active() -> bool:
	return state != State.CALM


## Сидит ли игрок в укрытии прямо сейчас (тогда ОНО бродит вслепую).
func is_player_hiding() -> bool:
	return state == State.HIDDEN


## Запрещать ли сейчас любые клики, кроме укрытий.
func blocks_interaction() -> bool:
	return state == State.DARK or state == State.HIDDEN or state == State.CAUGHT


## Игрок в темноте жмёт что-то не то — мягко подталкиваем.
func urge_to_hide() -> void:
	GameManager.show_message("Некогда! Спрячьтесь, пока ОНО не нашло вас.")


## Есть ли под курсором укрытие. Если да — клик должен достаться ему,
## а не мебели, нарисованной поверх него.
func is_hiding_spot_under_mouse() -> bool:
	var viewport := get_viewport()
	if viewport == null:
		return false

	var world_point: Vector2 = viewport.get_canvas_transform().affine_inverse() * viewport.get_mouse_position()
	var space := viewport.get_world_2d().direct_space_state

	var params := PhysicsPointQueryParameters2D.new()
	params.position = world_point
	params.collide_with_areas = true
	params.collide_with_bodies = false

	for hit: Dictionary in space.intersect_point(params, 32):
		var collider := hit.get("collider") as Node
		if collider != null and collider.is_in_group("hide"):
			return true
	return false


# --- Фазы визита ----------------------------------------------------------
func _can_start() -> bool:
	if _stopped or not is_inside_tree():
		return false
	var tree := get_tree()
	if tree == null:
		return false
	if HUD.is_modal_open() or HUD.is_ending_shown():
		return false
	if tree.get_first_node_in_group("hide") == null:
		return false
	if tree.get_first_node_in_group("lighting") == null:
		return false
	return true


func _start_warning() -> void:
	state = State.WARNING
	_grab_nodes()
	_timer = float(WARN_FLICKERS) * (FLICKER_DARK_TIME + FLICKER_LIT_TIME)
	_show_prompt("СВЕТ МИГАЕТ…", "")
	Sfx.play("warn", -3.0)
	_flicker_three()
	state_changed.emit(state)


## Три резких мигания — предупреждение.
func _flicker_three() -> void:
	if _light == null:
		return
	var base := 1.0
	if "base" in _light:
		base = float(_light.get("base"))
	var tween := create_tween()
	for i: int in WARN_FLICKERS:
		tween.tween_property(_light, "color", Color(DARK_LEVEL, DARK_LEVEL, DARK_LEVEL), FLICKER_DARK_TIME)
		tween.tween_property(_light, "color", Color(base, base, base), FLICKER_LIT_TIME)


func _enter_dark() -> void:
	state = State.DARK
	_timer = HIDE_TIME
	_show_prompt("СПРЯЧЬТЕСЬ!", "")
	_grab_nodes()

	if _light != null:
		if _light.has_method("begin_event"):
			_light.begin_event()
		_light.set("color", Color(DARK_LEVEL, DARK_LEVEL, DARK_LEVEL))
		# Сигнал заставляет фигуру выйти из темноты.
		if _light.has_signal("darkness_changed"):
			_light.emit_signal("darkness_changed", true)

	Sfx.play("step", -4.0)
	_set_markers(true)
	state_changed.emit(state)


## Спрятался — ОНО бродит рядом, но не видит.
func _prowl() -> void:
	if _figure == null:
		return
	_figure.visible = true
	_figure.position = Vector2(randf_range(240.0, 1040.0), randf_range(300.0, 540.0))


func _survive() -> void:
	state = State.CALM
	_timer = randf_range(NEXT_DELAY_MIN, NEXT_DELAY_MAX)
	_hide_prompt()
	_set_markers(false)

	if _light != null:
		if _light.has_method("end_event"):
			_light.end_event()
		if _light.has_signal("darkness_changed"):
			_light.emit_signal("darkness_changed", false)

	GameManager.show_message("Оно прошло мимо. Можно выдохнуть.")
	state_changed.emit(state)


## Не успел спрятаться — вопль, скример и конец игры.
func _caught() -> void:
	state = State.CAUGHT
	_hide_prompt()
	_set_markers(false)

	if _figure != null:
		_figure.visible = true
		_figure.position = Vector2(640, 360)
		_figure.scale = Vector2(2.4, 2.4)

	Sfx.play("howl", 0.0)
	HUD.jumpscare()
	GameManager.note_caught()
	state_changed.emit(state)

	await get_tree().create_timer(1.7).timeout
	GameManager.end_game(
		"ОНО НАШЛО ВАС",
		"Свет мигнул трижды — и погас. Вы не успели спрятаться. "
		+ "В темноте что-то дышало совсем рядом, а потом нашло вас."
	)


func _on_game_ended(_title: String, _text: String) -> void:
	_stopped = true


# --- Туманность и подсказки ------------------------------------------------
func _grab_nodes() -> void:
	var tree := get_tree()
	if tree != null:
		_light = tree.get_first_node_in_group("lighting")
		_figure = tree.get_first_node_in_group("figure") as Node2D


func _set_markers(on: bool) -> void:
	for spot: Node in get_tree().get_nodes_in_group("hide"):
		if spot.has_method("set_marker"):
			spot.set_marker(on)


func _refresh_countdown() -> void:
	if _countdown == null:
		return
	_countdown.text = "Спрятаться: %d" % maxi(0, ceili(_timer))


# --- Свой слой интерфейса (создаётся кодом, сцену править не нужно) --------
func _create_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 25
	add_child(_layer)

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.offset_top = 64.0
	box.offset_left = -320.0
	box.offset_right = 320.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(box)

	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 40)
	_prompt.add_theme_color_override("font_color", Color(1.0, 0.92, 0.85))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_prompt)

	_countdown = Label.new()
	_countdown.add_theme_font_size_override("font_size", 26)
	_countdown.add_theme_color_override("font_color", Color(0.92, 0.86, 0.7))
	_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_countdown)

	_hide_prompt()


func _show_prompt(title: String, subtitle: String) -> void:
	if _prompt == null:
		return
	_prompt.text = title
	_countdown.text = subtitle
	_prompt.visible = true
	_countdown.visible = true


func _hide_prompt() -> void:
	if _prompt != null:
		_prompt.text = ""
		_prompt.visible = false
	if _countdown != null:
		_countdown.text = ""
		_countdown.visible = false