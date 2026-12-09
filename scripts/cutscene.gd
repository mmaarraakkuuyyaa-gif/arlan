extends Node2D
## ---------------------------------------------------------------------------
## Cutscene — катсцены игры (сцена cutscene.tscn).
##
## КУДА ПРИКРЕПИТЬ: корневой узел Cutscene.
##
## ЛОГИКА:
##   * какую катсцену играть — в GameManager.pending_cutscene ("intro"/"ending");
##   * кадр = картинка + подпись + сколько держать; клик или ПРОБЕЛ — дальше;
##   * после вступления идём в первую комнату, после финала — на экран финала.
## ---------------------------------------------------------------------------

const FADE_IN := 0.55
const FADE_OUT := 0.4

## Кадры катсцен. "scare": true — крик и лицо на весь экран.
const CUTSCENES := {
	"intro": [
		{
			"image": "res://assets/generated/mono_house_night.png",
			"text": "Этот дом стоял здесь задолго до тебя.",
			"hold": 3.2,
		},
		{
			"image": "res://assets/generated/mono_house_night.png",
			"text": "Ты не помнишь, как вошёл. Только как проснулся на холодном полу.",
			"hold": 3.6,
		},
		{
			"image": "res://assets/generated/mono_face.png",
			"text": "…",
			"hold": 1.3,
			"scare": true,
		},
		{
			"image": "res://assets/generated/mono_chamber_bg.png",
			"text": "Комната. Дверь без ручки. Лампочка мигает и вот-вот погаснет.",
			"hold": 3.2,
		},
	],
	"ending": [
		{
			"image": "res://assets/generated/mono_subcellar_bg.png",
			"text": "Лаз вывел в холодную землю. Ты полз, пока не увидел небо.",
			"hold": 3.6,
		},
		{
			"image": "res://assets/generated/mono_escape_outside.png",
			"text": "Дом остался за деревьями. В его окне всё ещё горел свет.",
			"hold": 4.0,
		},
		{
			"image": "res://assets/generated/mono_escape_outside.png",
			"text": "И кто-то стоял у стекла.",
			"hold": 3.4,
		},
	],
}

## У каждого финала — свои кадры и своя финальная картинка.
## Ключ — название концовки, которое пришло из комнаты.
const ENDING_FRAMES := {
	"ПОБЕГ": {
		"frames": [
			{
				"image": "res://assets/generated/mono_subcellar_bg.png",
				"text": "Лаз вывел в холодную землю. Ты полз, пока не увидел небо.",
				"hold": 3.4,
			},
			{
				"image": "res://assets/generated/mono_escape_outside.png",
				"text": "Дом остался за деревьями. В его окне всё ещё горел свет.",
				"hold": 3.8,
			},
		],
		"card": "res://assets/generated/mono_escape_outside.png",
	},
	"ПОБЕГ ЧЕРЕЗ ДЫМОХОД": {
		"frames": [
			{
				"image": "res://assets/generated/mono_subcellar_bg.png",
				"text": "Камень был холодным даже сквозь одежду. Ты лез, не глядя вниз.",
				"hold": 3.4,
			},
			{
				"image": "res://assets/generated/mono_end_chimney.png",
				"text": "Дымоход вывел на крышу. Ветка, земля, ночь — и ни одного огня в доме.",
				"hold": 4.0,
			},
		],
		"card": "res://assets/generated/mono_end_chimney.png",
	},
	"ВЫ ПОНЯЛИ, ЧЕЙ ЭТО ДОМ": {
		"frames": [
			{
				"image": "res://assets/generated/mono_end_truth.png",
				"text": "Дом был не тюрьмой. Он был чьей-то памятью — и она не хотела оставаться одна.",
				"hold": 4.2,
			},
			{
				"image": "res://assets/generated/mono_escape_outside.png",
				"text": "Ты ушёл. Смех остался за спиной — тише, тише, совсем тихо.",
				"hold": 4.0,
			},
		],
		"card": "res://assets/generated/mono_end_truth.png",
	},
	"ПАРАДНАЯ ДВЕРЬ": {
		"frames": [
			{
				"image": "res://assets/generated/mono_vestibule_bg.png",
				"text": "Ключ Хозяина с детским медальоном повернулся мягко, без единого скрипа.",
				"hold": 3.4,
			},
			{
				"image": "res://assets/generated/mono_end_front_door.png",
				"text": "На пороге стояла Лиза — и бережно держала свой медальон. Парадная дверь выпустила тебя сама.",
				"hold": 4.0,
			},
		],
		"card": "res://assets/generated/mono_end_front_door.png",
	},
	"НОВЫЙ ХОЗЯИН ДОМА": {
		"frames": [
			{
				"image": "res://assets/generated/mono_upper_landing_bg.png",
				"text": "Серебряный перстень Архипа Воронова лёг на палец как влитой.",
				"hold": 3.4,
			},
			{
				"image": "res://assets/generated/mono_end_new_master.png",
				"text": "Ты сел в кресло под портретом. Засовы закрылись сами — теперь этот дом ждёт по твоей воле.",
				"hold": 4.0,
			},
		],
		"card": "res://assets/generated/mono_end_new_master.png",
	},
	"ПЕПЕЛ": {
		"frames": [
			{
				"image": "res://assets/generated/mono_end_ashes.png",
				"text": "Пламя охватило бумаги Архипа Воронова и поползло вверх по сухим балкам.",
				"hold": 3.5,
			},
			{
				"image": "res://assets/generated/mono_end_ashes.png",
				"text": "Дом рухнул в искры и пепел. Смех за спиной стих навсегда.",
				"hold": 4.0,
			},
		],
		"card": "res://assets/generated/mono_end_ashes.png",
	},
}

@onready var _image: TextureRect = $Layer/Image
@onready var _caption: Label = $Layer/Caption
@onready var _more: Label = $Layer/More

var _frames: Array = []
var _skip: bool = false
var _finished: bool = false
## Какой финал показываем: название, текст, кадры и картинка для финального экрана.
var _ending: Dictionary = {}


func _ready() -> void:
	HUD.set_gameplay_ui_visible(false)
	HUD.set_vignette(0.0)
	HUD.fade_in(0.6)

	_image.modulate.a = 0.0
	_caption.modulate.a = 0.0
	if GameManager.pending_cutscene == "ending":
		_ending = _resolve_ending()
		_frames = _ending.get("frames", [])
	else:
		_frames = CUTSCENES.get(GameManager.pending_cutscene, [])
	_more.text = "клик — дальше"
	_play()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		_skip = true
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_skip = true


func _play() -> void:
	if _frames.is_empty():
		_finish()
		return

	for index: int in _frames.size():
		await _show_frame(_frames[index], index == _frames.size() - 1)

	_finish()


func _show_frame(frame: Dictionary, is_last: bool) -> void:
	_image.texture = load(str(frame.get("image", "")))
	_caption.text = str(frame.get("text", ""))
	_image.modulate.a = 0.0
	_caption.modulate.a = 0.0

	if bool(frame.get("scare", false)):
		Sfx.play("scream", -2.0)
		HUD.jumpscare()

	var appear := create_tween()
	appear.set_parallel(true)
	appear.tween_property(_image, "modulate:a", 1.0, FADE_IN)
	appear.tween_property(_caption, "modulate:a", 1.0, FADE_IN)
	await appear.finished

	await _wait(float(frame.get("hold", 3.0)))

	if is_last:
		return

	var vanish := create_tween()
	vanish.set_parallel(true)
	vanish.tween_property(_image, "modulate:a", 0.0, FADE_OUT)
	vanish.tween_property(_caption, "modulate:a", 0.0, FADE_OUT)
	await vanish.finished


## Ждёт нужное время — или клик, если игрок торопится.
func _wait(seconds: float) -> void:
	_skip = false
	var left := seconds
	while left > 0.0 and not _skip:
		await get_tree().process_frame
		left -= get_process_delta_time()


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_more.visible = false

	if GameManager.pending_cutscene == "ending":
		# Гасим последний кадр в черноту — и показываем финальный экран.
		var fade := create_tween()
		fade.set_parallel(true)
		fade.tween_property(_image, "modulate:a", 0.0, 1.2)
		fade.tween_property(_caption, "modulate:a", 0.0, 0.8)
		await fade.finished

		GameManager.check_ending_achievements(str(_ending.get("title", "")))
		GameManager.end_game(
			str(_ending.get("title", "ПОБЕГ")),
			str(_ending.get("text", "")),
			str(_ending.get("card", ""))
		)
		return

	GameManager.pending_cutscene = ""
	await HUD.fade_out(0.7)
	get_tree().change_scene_to_file("res://scenes/rooms/chamber.tscn")


## Какой финал играем: название, текст, кадры и картинка для финального экрана.
## Собранные записки дома превращают любой уход в главный финал.
func _resolve_ending() -> Dictionary:
	var title := GameManager.pending_ending_title
	var text := GameManager.pending_ending_text

	if GameManager.all_notes_found():
		title = "ВЫ ПОНЯЛИ, ЧЕЙ ЭТО ДОМ"
		text += "\n\nИ ещё: вы прочли все записки до одной. Теперь вы знаете, кем был хозяин и зачем он держал вас здесь. От этого бежать не легче — но хотя бы понятно."
	elif title == "":
		title = "ПОБЕГ"

	var known: Dictionary = ENDING_FRAMES.get(title, {})
	var frames: Array = known.get("frames", [])
	if frames.is_empty():
		frames = CUTSCENES["ending"]

	return {
		"title": title,
		"text": text,
		"frames": frames,
		"card": str(known.get("card", "res://assets/generated/mono_escape_outside.png")),
	}