class_name Hotspot
extends Interactable
## ---------------------------------------------------------------------------
## Hotspot — «горячая точка»: любая кликабельная мелочь комнаты.
##
## КУДА ПРИКРЕПИТЬ: любой Area2D в комнатах (кровать, окно, портрет, ковёр,
## свеча, паутина...). Спрайт не обязателен — точка может лежать поверх
## нарисованной в фоне детали.
##
## НАСТРОЙКА В ИНСПЕКТОРЕ:
##   * display_name  — имя, всплывающее при наведении;
##   * look_text     — что видит игрок при клике;
##   * journal_*     — необязательная запись в дневник (при первом осмотре);
##   * gives_item    — id предмета, который точка выдаёт (или пусто);
##   * hidden_flag   — если этот флаг установлен, точка исчезает.
## ---------------------------------------------------------------------------

@export_multiline var look_text: String = "Ничего примечательного."

@export_group("Дневник")
@export var journal_id: String = ""
@export var journal_title: String = ""
@export_multiline var journal_text: String = ""

@export_group("Реакция на мир")
## Если этот флаг установлен — вместо look_text показывается alt_look_text.
@export var alt_flag: String = ""
@export_multiline var alt_look_text: String = ""

@export_group("Предмет")
@export var gives_item: String = ""
## Если этот флаг установлен — точка исчезает.
@export var hidden_flag: String = ""
## Если задан — точка появляется ТОЛЬКО после этого флага.
@export var appears_flag: String = ""

@export_group("Переход")
## Если задан путь к сцене — клик уводит в другую комнату (напр. дверь, лестница).
@export_file("*.tscn") var go_to_scene: String = ""
@export_multiline var go_to_text: String = "Вы уходите отсюда."
## Флаг, без которого переход не работает.
@export var go_requires_flag: String = ""
@export_multiline var go_locked_text: String = "Закрыто."


func _ready() -> void:
	super._ready()
	GameManager.flag_changed.connect(_refresh_visibility)
	GameManager.inventory_changed.connect(_on_inventory_changed)
	_refresh_visibility("", null)


func _on_inventory_changed() -> void:
	_refresh_visibility("", null)


func _refresh_visibility(_flag: String, _value: Variant) -> void:
	var is_hidden := hidden_flag != "" and GameManager.has_flag(hidden_flag)
	var not_yet := appears_flag != "" and not GameManager.has_flag(appears_flag)
	# Подобранный предмет исчезает с того места, где лежал, — и не появляется
	# снова, когда игрок возвращается в комнату.
	var taken := gives_item != "" and GameManager.has_item(gives_item)
	visible = not is_hidden and not not_yet and not taken
	input_pickable = visible


func interact() -> void:
	# Переход в другую комнату, если он задан.
	if go_to_scene != "":
		if go_requires_flag != "" and not GameManager.has_flag(go_requires_flag):
			GameManager.show_message(go_locked_text)
			return
		GameManager.show_message(go_to_text)
		Sfx.play("door")
		await HUD.fade_out(0.45)
		get_tree().change_scene_to_file(go_to_scene)
		return

	_add_journal()

	# Точка выдаёт предмет (например, подобранный ключ).
	if gives_item != "" and not GameManager.has_item(gives_item):
		GameManager.add_item(gives_item)
		Sfx.play("pickup")
		GameManager.show_message("Вы взяли: %s." % GameManager.item_name(gives_item))
		return

	if alt_flag != "" and GameManager.has_flag(alt_flag):
		GameManager.show_message(alt_look_text)
	else:
		GameManager.show_message(look_text)


func _add_journal() -> void:
	if journal_id != "":
		GameManager.add_journal(journal_id, journal_title, journal_text)