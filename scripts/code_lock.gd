class_name CodeLock
extends Interactable
## ---------------------------------------------------------------------------
## CodeLock — УНИВЕРСАЛЬНЫЙ кодовый замок. Отдельный скрипт под каждый замок
## больше не нужен: всё настраивается в инспекторе.
##
## КУДА ПРИКРЕПИТЬ: узел Area2D в любой комнате.
##
## НАСТРОЙКА В ИНСПЕКТОРЕ:
##   title/code/hint/puzzle_id — что показать в панели кода;
##   success_flag / success_item / success_text — что дать при верном коде;
##   requires_item / requires_flag — что нужно ДО ввода кода;
##   ending_title — если задан, второй клик по открытому замку завершает игру.
## ---------------------------------------------------------------------------

@export var title: String = "Кодовый замок"
@export var code: String = ""
@export_multiline var hint: String = ""
@export var puzzle_id: String = ""

@export_group("Успех")
@export var success_flag: String = ""
@export var success_item: String = ""
@export_multiline var success_text: String = "Замок щёлкнул и открылся."

@export_group("Условия")
## Предмет, без которого замок даже не открыть.
@export var requires_item: String = ""
@export_multiline var requires_text: String = "Тут чем-то нужно поддеть."
## Флаг, без которого замок не открыть.
@export var requires_flag: String = ""
@export_multiline var requires_flag_text: String = "Сейчас здесь ничего не сделать."
@export_multiline var opened_text: String = "Уже открыто."

@export_group("Дневник")
@export var journal_id: String = ""
@export var journal_title: String = ""
@export_multiline var journal_text: String = ""

@export_group("Финал")
## Если задано — повторный клик по открытому замку заканчивает игру.
@export var ending_title: String = ""
@export_multiline var ending_text: String = ""

var _opened: bool = false


func _ready() -> void:
	super._ready()
	_opened = success_flag != "" and GameManager.has_flag(success_flag)


func interact() -> void:
	if _opened:
		# Открытая решётка/люк: второй клик — уходим в катсцену финала.
		if ending_title != "":
			Sfx.play("door")
			GameManager.play_cutscene("ending", ending_title, ending_text)
			return
		GameManager.show_message(opened_text)
		return

	if requires_flag != "" and not GameManager.has_flag(requires_flag):
		GameManager.show_message(requires_flag_text)
		return

	if requires_item != "" and not GameManager.has_item(requires_item):
		GameManager.show_message(requires_text)
		return

	if journal_id != "":
		GameManager.add_journal(journal_id, journal_title, journal_text)

	HUD.open_number_pad(title, code, _on_solved, hint, puzzle_id)


func _on_solved() -> void:
	_opened = true
	if success_flag != "":
		GameManager.set_flag(success_flag)
	if success_item != "":
		GameManager.add_item(success_item)
	Sfx.play("open")
	GameManager.show_message(success_text)