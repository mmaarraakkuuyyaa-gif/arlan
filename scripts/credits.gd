extends Node2D
## ---------------------------------------------------------------------------
## Credits — титры после финала (сцена credits.tscn).
##
## КУДА ПРИКРЕПИТЬ: корневой узел Credits.
##
## Строки ползут снизу вверх. Клик или ESC — сразу в меню.
## ---------------------------------------------------------------------------

const LINES := [
	"Х О З Я И Н",
	"Ж Д Ё Т",
	"",
	"Хоррор-квест в доме, который не отпускает",
	"",
	"— ДОМ —",
	"16 комнат: два этажа, подвал, подпол, колодезный двор и прачечная",
	"27 загадок: шифры, зеркальные коды, противовесы и переливание воды",
	"Ключница в прихожей открывается суммой двух дат дома: 1889 + 1974",
	"",
	"— ОНО —",
	"Приходит, когда свет мигает трижды.",
	"Ходок бродит по комнатам: от него уходят, а не прячутся.",
	"Тень на потолке ждёт в темноте — её прогоняет свет.",
	"Есть шесть концовок. Эта — одна из них.",
	"",
	"— СМЕХ —",
	"В доме иногда смеётся девочка.",
	"Паузы между смехом: 2, 10, 20, 5 секунд — и снова по кругу.",
	"",
	"— ЗВУК —",
	"Все звуки, включая вопль и смех, синтезированы кодом игры",
	"",
	"— АРТ —",
	"Плоский чёрно-белый минимализм, без перспективы",
	"",
	"— СДЕЛАНО —",
	"В Godot 4",
	"",
	"Спасибо, что доиграли до конца.",
]

const SPEED := 90.0

@onready var _box: VBoxContainer = $Layer/Box

var _finished: bool = false


func _ready() -> void:
	HUD.set_gameplay_ui_visible(false)
	HUD.set_vignette(0.0, 0.3, 0.8)
	HUD.fade_in(0.6)

	for line: String in LINES:
		if line == "":
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 16)
			_box.add_child(gap)
			continue
		var label := Label.new()
		label.text = line
		label.add_theme_font_size_override("font_size", 21)
		label.add_theme_color_override("font_color", Color(0.86, 0.84, 0.78))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(label)

	_scroll()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		_to_menu()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_to_menu()


## Ползём вверх, пока последняя строка не уйдёт за верх экрана.
func _scroll() -> void:
	await get_tree().process_frame
	var bottom := 720.0
	var top := -_box.size.y - 80.0
	var distance := bottom - top

	_box.position.y = bottom
	var tween := create_tween()
	tween.tween_property(_box, "position:y", top, distance / SPEED)
	await tween.finished

	if is_inside_tree():
		_to_menu()


func _to_menu() -> void:
	if _finished:
		return
	_finished = true
	Sfx.play("click")
	await HUD.fade_out(0.5)
	get_tree().change_scene_to_file("res://scenes/main.tscn")