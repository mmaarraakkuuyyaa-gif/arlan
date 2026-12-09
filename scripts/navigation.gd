extends Node
## ---------------------------------------------------------------------------
## Navigation — история комнат и кнопка «Назад» (Autoload "Navigation").
##
## КУДА ПРИКРЕПИТЬ: Project Settings > Globals (Autoload), имя Navigation.
##
## КАК РАБОТАЕТ:
##   * корень каждой комнаты в _ready() зовёт Navigation.enter_room(path);
##   * история — обычный стек: «Назад» возвращает туда, откуда вы пришли;
##   * кнопка «Назад» создаётся кодом и видна только когда есть куда вернуться.
##
## Сброс прогресса: новая игра определяется по входу в первую комнату
## с пустым инвентарём — тогда история очищается.
## ---------------------------------------------------------------------------

const FIRST_ROOM := "res://scenes/rooms/chamber.tscn"

var _history: Array[String] = []
var _button: Button


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)

	_button = Button.new()
	_button.text = "← Назад"
	_button.custom_minimum_size = Vector2(150, 44)
	_button.position = Vector2(16, 86)
	_button.add_theme_font_size_override("font_size", 18)
	_button.visible = false
	_button.pressed.connect(_on_back_pressed)
	layer.add_child(_button)


## Вызывается из Room._ready() при входе в комнату.
func enter_room(path: String) -> void:
	if path.is_empty():
		return

	# Новая игра: вошли в первую комнату с пустыми руками.
	if path == FIRST_ROOM and GameManager.inventory.is_empty():
		_history.clear()

	# Одну и ту же комнату подряд в историю не пишем.
	if _history.is_empty() or _history[_history.size() - 1] != path:
		_history.append(path)

	_refresh()


func can_go_back() -> bool:
	return _history.size() >= 2


## Куда вернёмся, если нажать «Назад».
func previous_room() -> String:
	if _history.size() < 2:
		return ""
	return _history[_history.size() - 2]


func _refresh() -> void:
	if _button != null:
		_button.visible = can_go_back()


func _on_back_pressed() -> void:
	if not can_go_back():
		return

	var target := previous_room()
	_history.remove_at(_history.size() - 1)
	_refresh()

	Sfx.play("door")
	await HUD.fade_out(0.45)
	get_tree().change_scene_to_file(target)