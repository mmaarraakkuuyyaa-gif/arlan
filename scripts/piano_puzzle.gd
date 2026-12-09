class_name PianoPuzzle
extends Interactable
## ---------------------------------------------------------------------------
## PianoPuzzle — старое расстроенное пианино в музыкальной гостиной (#11).
##
## КУДА ПРИКРЕПИТЬ: узел Piano (Area2D) в сцене music_parlor.tscn.
##
## ЛОГИКА:
##   * на клавиатуре уцелели четыре костяные клавиши: ДО, РЕ, МИ, ЛЯ;
##   * на пюпитре рукой Лизы Вороновой подписано: «МИ — ЛЯ — ДО — РЕ»;
##   * сыграв мелодию, игрок открывает верхнюю крышку пианино (с плавным
##     сдвигом) и получает второй обрывок семейного фото (photo_piece_2).
## ---------------------------------------------------------------------------

const KEYS := ["ДО", "РЕ", "МИ", "ЛЯ"]
## Порядок: МИ (2), ЛЯ (3), ДО (0), РЕ (1).
const CORRECT := [2, 3, 0, 1]

## ЦЕПОЧКА: крышка клавиатуры прибита гвоздями — нужен рычаг, то есть лом
## из ящика в кабинете (старая комната).
@export var requires_item: String = "crowbar"
@export_multiline var missing_text: String = "Крышка клавиатуры прибита гвоздями. Голыми руками не отогнуть — нужен лом."


func interact() -> void:
	if GameManager.has_flag("piano_solved"):
		GameManager.show_message("Крышка пианино приоткрыта. Внутри на струнах выгравирован ход белого коня: B1 -> C3 -> D5 -> F6.")
		return

	if requires_item != "" and not GameManager.has_item(requires_item):
		GameManager.show_message(missing_text)
		return

	GameManager.show_message(
		"Старое пианино. Уцелели только четыре клавиши: ДО, РЕ, МИ, ЛЯ. "
		+ "В нотной тетради Лизы Вороновой выведено: «Сыграй для папы: МИ — ЛЯ — ДО — РЕ»."
	)
	HUD.open_sequence(
		"Клавиатура пианино",
		KEYS,
		CORRECT,
		_on_solved,
		"нажмите клавиши по записке Лизы: МИ, затем ЛЯ, затем ДО и РЕ.",
		"piano_keys"
	)


func _on_solved() -> void:
	GameManager.set_flag("piano_solved")
	GameManager.add_item("photo_piece_2")
	GameManager.add_journal(
		"piano_notes",
		"Нотная тетрадь Лизы Вороновой",
		"«Папа Архип слушал эту мелодию каждый вечер. На внутренней стороне крышки пианино он записал свой любимый маршрут белого коня: B1 -> C3 -> D5 -> F6»."
	)
	Sfx.play("piano", -2.0)
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y - 10.0, 0.25)
	GameManager.show_message(
		"Аккорд прозвучал гулко и печально. Верхняя крышка пианино приоткрылась: внутри лежал Обрывок фото и запись про шахматного коня (B1 -> C3 -> D5 -> F6)."
	)
