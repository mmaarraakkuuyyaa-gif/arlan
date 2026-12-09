extends Node
## ---------------------------------------------------------------------------
## Settings — настройки игры (Autoload "Settings").
##
## КУДА ПРИКРЕПИТЬ: ничего, это автозагрузка.
##
## Сложность влияет на две вещи сразу:
##   * как часто приходит ОНО (Monster читает monster_rate());
##   * как часто мигает и проседает свет (Lighting читает light_rate()).
## Чем выше сложность — тем чаще и то, и другое.
##
## Настройки сохраняются в user://settings.cfg и переживают перезапуск.
## ---------------------------------------------------------------------------

signal changed

enum Difficulty { CALM, NORMAL, SCARY, NIGHTMARE }

const PATH := "user://settings.cfg"

const NAMES := ["СПОКОЙНО", "ОБЫЧНО", "СТРАШНО", "КОШМАР"]
const NAMES_EN := ["CALM", "NORMAL", "SCARY", "NIGHTMARE"]
const DESCRIPTIONS := [
	"ОНО почти не приходит, свет почти не мигает. Для тех, кто хочет спокойно подумать над загадками.",
	"Как задумано: ОНО приходит раз в одну–две минуты, свет мигает заметно, прятки решают всё.",
	"ОНО приходит вдвое чаще, свет гаснет вдвое чаще. Загадки придётся решать под давлением.",
	"ОНО почти не уходит, свет мигает и гаснет без передышки. Выжить здесь очень трудно.",
]
const DESCRIPTIONS_EN := [
	"IT never comes and the lights barely flicker. For solving puzzles in peace.",
	"As intended: IT visits every one to two minutes, lights flicker, hiding decides everything.",
	"IT comes twice as often, lights fail twice as often. Solve puzzles under pressure.",
	"IT barely leaves and the lights fail non-stop. Surviving here is very hard.",
]

## Множитель частоты визитов ОНО. 0 — ОНО не приходит вовсе.
const MONSTER_RATE := [0.0, 1.0, 1.9, 3.0]
## Множитель частоты миганий и просадок света.
const LIGHT_RATE := [0.55, 1.0, 1.9, 3.0]

var difficulty: int = Difficulty.NORMAL
var monster_enabled: bool = true
var hints_enabled: bool = true
## Показывать ли секундомер спидрана в углу экрана.
var speedrun_timer: bool = false
## Режим «Фонарик / луч вокруг курсора» (#83).
var flashlight_mode: bool = false
## Язык интерфейса: "ru" или "en".
var language: String = "ru"

## Громкость 0..1. Итоговая = канал × общая.
var master_volume: float = 1.0
var music_volume: float = 0.8
var sfx_volume: float = 1.0


func _ready() -> void:
	load_settings()


# --- Что читают игра и свет ------------------------------------------------
## Во сколько раз чаще должен приходить монстр (0 — не приходит).
func monster_rate() -> float:
	if not monster_enabled:
		return 0.0
	return MONSTER_RATE[clampi(difficulty, 0, 3)]


## Во сколько раз чаще должен мигать и проседать свет.
func light_rate() -> float:
	return LIGHT_RATE[clampi(difficulty, 0, 3)]


func difficulty_name() -> String:
	var idx := clampi(difficulty, 0, 3)
	return NAMES_EN[idx] if language == "en" else NAMES[idx]


func difficulty_description() -> String:
	var idx := clampi(difficulty, 0, 3)
	return DESCRIPTIONS_EN[idx] if language == "en" else DESCRIPTIONS[idx]


func set_difficulty(value: int) -> void:
	difficulty = clampi(value, 0, 3)
	changed.emit()


## Переключить язык RU <-> EN и оповестить интерфейс.
func set_language(lang: String) -> void:
	language = "en" if lang == "en" else "ru"
	changed.emit()


func toggle_language() -> void:
	set_language("en" if language == "ru" else "ru")


## Выбрать строку по текущему языку.
func tr_text(ru: String, en: String) -> String:
	return en if language == "en" else ru


# --- Громкость ------------------------------------------------------------
## Громкость «музыки» (фоновый гул) в децибелах.
func music_db() -> float:
	return linear_to_db(clampf(music_volume * master_volume, 0.0005, 1.0))


## Громкость звуковых эффектов в децибелах.
func sfx_db() -> float:
	return linear_to_db(clampf(sfx_volume * master_volume, 0.0005, 1.0))


# --- Сохранение -----------------------------------------------------------
func save() -> void:
	var config := ConfigFile.new()
	config.set_value("game", "difficulty", difficulty)
	config.set_value("game", "monster", monster_enabled)
	config.set_value("game", "hints", hints_enabled)
	config.set_value("game", "master", master_volume)
	config.set_value("game", "music", music_volume)
	config.set_value("game", "sfx", sfx_volume)
	config.set_value("game", "speedrun", speedrun_timer)
	config.set_value("game", "flashlight", flashlight_mode)
	config.set_value("game", "language", language)
	config.save(PATH)


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(PATH) != OK:
		return
	difficulty = clampi(int(config.get_value("game", "difficulty", difficulty)), 0, 3)
	monster_enabled = bool(config.get_value("game", "monster", monster_enabled))
	hints_enabled = bool(config.get_value("game", "hints", hints_enabled))
	master_volume = clampf(float(config.get_value("game", "master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(config.get_value("game", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(config.get_value("game", "sfx", sfx_volume)), 0.0, 1.0)
	speedrun_timer = bool(config.get_value("game", "speedrun", speedrun_timer))
	flashlight_mode = bool(config.get_value("game", "flashlight", flashlight_mode))
	language = str(config.get_value("game", "language", language))