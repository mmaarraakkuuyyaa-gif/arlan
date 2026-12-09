extends Node2D
## ---------------------------------------------------------------------------
## MainMenu — стартовый экран игры (сцена main.tscn).
##
## КУДА ПРИКРЕПИТЬ: корневой узел Main в сцене main.tscn.
##
## СЛЕВА — настройки: сложность (чем выше, тем чаще приходит ОНО и тем чаще
## мигает свет) и переключатели «ОНО появляется» / «Подсказки».
## СПРАВА — живая сцена: свет мигает трижды, гаснет, и в темноте появляется ОНО.
##
## Кнопка «НАЧАТЬ ИГРУ» запускает вступление (катсцену) и первую комнату.
## ---------------------------------------------------------------------------

const LIGHT_ON := Color(0.44, 0.44, 0.47, 1.0)
## Свет «выключился», но не в абсолютную черноту: силуэт ОНО чёрный,
## и на фоне тусклой стены он читается как фигура в проёме.
const LIGHT_OFF := Color(0.17, 0.17, 0.19, 1.0)

## Название игры. Экран почти пустой, как в FNAF: только оно и строки пунктов.
const GAME_TITLE := "ХОЗЯИН ЖДЁТ"
const GAME_SUBTITLE := "Хоррор-квест в доме, который не отпускает"

@onready var _backlight: ColorRect = $UI/Stage/Backlight
@onready var _figure: TextureRect = $UI/Stage/Figure
@onready var _stage_caption: Label = $UI/Stage/Caption
@onready var _dim: ColorRect = $Dim/Rect
@onready var _left: PanelContainer = $UI/Left
@onready var _title: Label = $UI/Left/VBox/Title
@onready var _subtitle: Label = $UI/Left/VBox/Subtitle
@onready var _diff_row: HBoxContainer = $UI/Left/VBox/DiffRow
@onready var _diff_info: Label = $UI/Left/VBox/DiffInfo
@onready var _monster_check: CheckButton = $UI/Left/VBox/MonsterCheck
@onready var _hints_check: CheckButton = $UI/Left/VBox/HintsCheck
@onready var _master_slider: HSlider = $UI/Left/VBox/MasterRow/MasterSlider
@onready var _music_slider: HSlider = $UI/Left/VBox/MusicRow/MusicSlider
@onready var _sfx_slider: HSlider = $UI/Left/VBox/SfxRow/SfxSlider
@onready var _start: Button = $UI/Left/VBox/StartButton
@onready var _continue: Button = $UI/Left/VBox/ContinueButton
@onready var _quit: Button = $UI/Left/VBox/QuitButton

var _speedrun_check: CheckButton = null
var _flashlight_check: CheckButton = null
var _lang_button: Button = null
var _reset_ach_button: Button = null

const MONSTER_FIG_TEX := preload("res://assets/generated/mono_figure.png")
const GIRL_FIG_TEX := preload("res://assets/generated/mono_girl_silhouette.png")


func _ready() -> void:
	# Прогресс стирает только «НАЧАТЬ ИГРУ»: «ПРОДОЛЖИТЬ» грузит сохранение.
	HUD.set_gameplay_ui_visible(false)
	HUD.set_vignette(0.85, 0.30, 0.80)
	_ensure_extra_menu_controls()
	_apply_blank_menu_style()
	HUD.fade_in(0.8)

	_start.pressed.connect(_on_start_pressed)
	_continue.pressed.connect(_on_continue_pressed)
	_quit.pressed.connect(_on_quit_pressed)
	_monster_check.toggled.connect(_on_monster_toggled)
	_hints_check.toggled.connect(_on_hints_toggled)
	_master_slider.value_changed.connect(_on_volume_changed)
	_music_slider.value_changed.connect(_on_volume_changed)
	_sfx_slider.value_changed.connect(_on_volume_changed)

	var buttons: Array = _diff_row.get_children()
	for index: int in buttons.size():
		var button := buttons[index] as Button
		if button != null:
			button.pressed.connect(_on_difficulty_pressed.bind(index))

	_refresh_settings()
	_run_stage_loop()


# --- Пустой экран как в FNAF -------------------------------------------------
## Ни рамок, ни плашек: почти чёрный экран и строки текста на нём.
func _apply_blank_menu_style() -> void:
	_title.text = GAME_TITLE
	_subtitle.text = GAME_SUBTITLE
	_title.add_theme_font_size_override("font_size", 38)

	# Экран почти чёрный — как заставка FNAF.
	_dim.color = Color(0.02, 0.02, 0.03, 0.80)

	# Сцена справа — тёмное окно в рамке, а не бесформенная серая плашка.
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0, 0, 0, 0)
	frame.border_color = Color(0.55, 0.55, 0.58, 1.0)
	frame.set_border_width_all(2)
	($UI/Stage/Frame as Panel).add_theme_stylebox_override("panel", frame)

	# Панель настроек теряет рамку и растворяется в темноте.
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.02, 0.02, 0.03, 0.55)
	panel.content_margin_left = 26.0
	panel.content_margin_top = 22.0
	panel.content_margin_right = 26.0
	panel.content_margin_bottom = 22.0
	_left.add_theme_stylebox_override("panel", panel)

	# Главные пункты — просто строки, как в меню FNAF.
	_blank_button(_start, 26, HORIZONTAL_ALIGNMENT_LEFT)
	_blank_button(_continue, 20, HORIZONTAL_ALIGNMENT_LEFT)
	_blank_button(_quit, 18, HORIZONTAL_ALIGNMENT_LEFT)

	# Сложность — такие же строки, но по центру и мельче.
	for node: Node in _diff_row.get_children():
		var diff_button := node as Button
		if diff_button == null:
			continue
		_blank_button(diff_button, 15, HORIZONTAL_ALIGNMENT_CENTER)
		# Выбранную сложность всё же должно быть видно: тихая подсветка фона.
		var chosen := StyleBoxFlat.new()
		chosen.bg_color = Color(1.0, 1.0, 1.0, 0.14)
		diff_button.add_theme_stylebox_override("pressed", chosen)
		diff_button.add_theme_color_override("font_pressed_color", Color(1.0, 0.99, 0.96, 1.0))
		diff_button.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.99, 0.96, 1.0))


## Убирает у кнопки плашку и рамку: остаётся текст, который светлеет при наведении.
func _blank_button(button: Button, font_size: int, align: HorizontalAlignment) -> void:
	if button == null:
		return

	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "pressed", "focus", "disabled", "hover_pressed"]:
		button.add_theme_stylebox_override(state, empty)

	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1.0, 1.0, 1.0, 0.06)
	button.add_theme_stylebox_override("hover", hover)

	button.add_theme_color_override("font_color", Color(0.70, 0.69, 0.65, 1.0))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.99, 0.96, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.99, 0.96, 1.0))
	button.add_theme_color_override("font_focus_color", Color(0.70, 0.69, 0.65, 1.0))
	button.add_theme_font_size_override("font_size", font_size)
	button.alignment = align
	button.focus_mode = Control.FOCUS_NONE


# --- Настройки слева ------------------------------------------------------
func _ensure_extra_menu_controls() -> void:
	var vbox := $UI/Left/VBox
	if _speedrun_check == null:
		_speedrun_check = CheckButton.new()
		_speedrun_check.name = "SpeedrunCheck"
		_speedrun_check.add_theme_font_size_override("font_size", 15)
		_speedrun_check.toggled.connect(_on_speedrun_toggled)
		vbox.add_child(_speedrun_check)
		vbox.move_child(_speedrun_check, _hints_check.get_index() + 1)

	if _flashlight_check == null:
		_flashlight_check = CheckButton.new()
		_flashlight_check.name = "FlashlightCheck"
		_flashlight_check.add_theme_font_size_override("font_size", 15)
		_flashlight_check.toggled.connect(_on_flashlight_toggled)
		vbox.add_child(_flashlight_check)
		vbox.move_child(_flashlight_check, _speedrun_check.get_index() + 1)

	if _lang_button == null:
		_lang_button = Button.new()
		_lang_button.name = "LangButton"
		_blank_button(_lang_button, 15, HORIZONTAL_ALIGNMENT_LEFT)
		_lang_button.pressed.connect(_on_lang_pressed)
		vbox.add_child(_lang_button)
		vbox.move_child(_lang_button, _flashlight_check.get_index() + 1)

	if _reset_ach_button == null:
		_reset_ach_button = Button.new()
		_reset_ach_button.name = "ResetAchievementsButton"
		_blank_button(_reset_ach_button, 14, HORIZONTAL_ALIGNMENT_LEFT)
		_reset_ach_button.pressed.connect(_on_reset_achievements_pressed)
		vbox.add_child(_reset_ach_button)


func _refresh_settings() -> void:
	var buttons := _diff_row.get_children()
	var diff_labels := Settings.NAMES_EN if Settings.language == "en" else Settings.NAMES
	for index: int in buttons.size():
		var button := buttons[index] as Button
		if button != null:
			button.button_pressed = index == Settings.difficulty
			button.text = diff_labels[index]
	_monster_check.button_pressed = Settings.monster_enabled
	_hints_check.button_pressed = Settings.hints_enabled
	if _speedrun_check != null:
		_speedrun_check.button_pressed = Settings.speedrun_timer
		_speedrun_check.text = Settings.tr_text("Таймер спидрана", "Speedrun timer")
	if _flashlight_check != null:
		_flashlight_check.button_pressed = Settings.flashlight_mode
		_flashlight_check.text = Settings.tr_text("Режим «Луч фонарика»", "Flashlight beam mode")
	if _lang_button != null:
		_lang_button.text = Settings.tr_text("Язык / Language: RU", "Language / Язык: EN")
	if _reset_ach_button != null:
		_reset_ach_button.text = Settings.tr_text(
			"Сбросить достижения (%d/%d)" % [GameManager.achievements_unlocked(), GameManager.achievements_total()],
			"Reset achievements (%d/%d)" % [GameManager.achievements_unlocked(), GameManager.achievements_total()]
		)
	_monster_check.text = Settings.tr_text("ОНО появляется в доме", "IT appears in the house")
	_hints_check.text = Settings.tr_text("Подсказки в загадках", "Puzzle hints")
	_subtitle.text = Settings.tr_text(GAME_SUBTITLE, "A horror escape quest in a house that never lets go")
	_start.text = Settings.tr_text("НАЧАТЬ ИГРУ", "NEW GAME")
	_continue.text = Settings.tr_text("ПРОДОЛЖИТЬ", "CONTINUE")
	_quit.text = Settings.tr_text("ВЫХОД", "QUIT")
	_master_slider.value = Settings.master_volume
	_music_slider.value = Settings.music_volume
	_sfx_slider.value = Settings.sfx_volume
	_continue.visible = GameManager.has_save()
	_refresh_difficulty_info()


func _on_speedrun_toggled(pressed: bool) -> void:
	Sfx.play("click")
	Settings.speedrun_timer = pressed
	Settings.save()


func _on_flashlight_toggled(pressed: bool) -> void:
	Sfx.play("click")
	Settings.flashlight_mode = pressed
	Settings.save()


func _on_reset_achievements_pressed() -> void:
	Sfx.play("error")
	GameManager.reset_achievements()
	_refresh_settings()


func _on_lang_pressed() -> void:
	Sfx.play("click")
	Settings.toggle_language()
	Settings.save()
	_refresh_settings()


func _refresh_difficulty_info() -> void:
	var text := Settings.difficulty_name() + ". " + Settings.difficulty_description()
	if Settings.monster_rate() <= 0.0:
		text += "  ОНО сейчас выключено."
	_diff_info.text = text


func _on_difficulty_pressed(index: int) -> void:
	Sfx.play("click")
	Settings.set_difficulty(index)
	Settings.save()
	_refresh_settings()


func _on_monster_toggled(pressed: bool) -> void:
	Sfx.play("click")
	Settings.monster_enabled = pressed
	Settings.save()
	_refresh_difficulty_info()


func _on_hints_toggled(pressed: bool) -> void:
	Sfx.play("click")
	Settings.hints_enabled = pressed
	Settings.save()


func _on_volume_changed(_value: float) -> void:
	Settings.master_volume = _master_slider.value
	Settings.music_volume = _music_slider.value
	Settings.sfx_volume = _sfx_slider.value
	Settings.save()
	Sfx.refresh_volumes()


func _on_start_pressed() -> void:
	Sfx.play("door")
	Settings.save()
	GameManager.clear_save()
	GameManager.reset()
	GameManager.reset_counters()
	Monster.reset()
	Walker.reset()
	Ambience.reset()
	await HUD.fade_out(0.5)
	GameManager.play_cutscene("intro")


## Продолжить с сохранения: вернуть игрока в ту комнату, где он остановился.
func _on_continue_pressed() -> void:
	Sfx.play("click")
	GameManager.reset_counters()
	var scene_path := GameManager.load_game()
	if scene_path == "":
		GameManager.show_message("Сохранение не найдено.")
		return
	await HUD.fade_out(0.5)
	get_tree().change_scene_to_file(scene_path)


func _on_quit_pressed() -> void:
	get_tree().quit()


# --- Живая сцена справа ---------------------------------------------------
## Свет трижды мигает и гаснет — в темноте появляется ОНО. Потом всё повторяется.
func _run_stage_loop() -> void:
	while is_inside_tree():
		_backlight.color = LIGHT_ON
		_figure.modulate.a = 0.0
		_stage_caption.text = "Дом как будто ждёт"
		if not await _sleep(randf_range(1.4, 2.8)):
			return

		_stage_caption.text = "Свет мигает…"
		for i: int in 3:
			_backlight.color = LIGHT_OFF
			if not await _sleep(0.13):
				return
			_backlight.color = LIGHT_ON
			if not await _sleep(0.24):
				return

		_backlight.color = LIGHT_OFF
		var girl_came := choose_stage_figure(randf())
		_stage_caption.text = "Лиза смотрит из темноты…" if girl_came else "ОНО рядом"
		Sfx.play("giggle" if girl_came else "step", -16.0)
		var appear := create_tween()
		appear.tween_property(_figure, "modulate:a", 0.85, 0.7)
		await appear.finished
		if not is_inside_tree():
			return

		if not await _sleep(1.8):
			return

		_stage_caption.text = "Оно ушло"
		var vanish := create_tween()
		vanish.tween_property(_figure, "modulate:a", 0.0, 0.4)
		await vanish.finished
		if not is_inside_tree():
			return

		_backlight.color = LIGHT_ON
		if not await _sleep(0.6):
			return


## Пауза. false — если сцену уже сменили и ждать больше нечего.
func _sleep(seconds: float) -> bool:
	await get_tree().create_timer(seconds).timeout
	return is_inside_tree()


## Пасхалка в меню: с вероятностью 1 из 10 (roll < 0.1) вместо ОНО появляется силуэт девочки Лизы (#79).
func choose_stage_figure(roll: float) -> bool:
	var is_girl := roll < 0.10
	if _figure != null:
		_figure.texture = GIRL_FIG_TEX if is_girl else MONSTER_FIG_TEX
	return is_girl
