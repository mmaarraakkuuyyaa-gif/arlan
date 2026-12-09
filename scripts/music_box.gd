class_name MusicBox
extends Interactable
## ---------------------------------------------------------------------------
## MusicBox — шкатулка в детской (последняя головоломка дома).
##
## КУДА ПРИКРЕПИТЬ: узел MusicBox (Area2D) в сцене nursery.
##
## ЛОГИКА:
##   * на крышке четыре кнопки с числами: 20, 5, 2, 10 — специально не по порядку;
##   * нажать нужно так, как в доме смеётся девочка: 2, 10, 20, 5;
##     этот же порядок царапан на стене над кроватью;
##   * проверить можно на слух — смех Ambience звучит ровно в этом ритме;
##   * верный порядок заводит шкатулку: внутри Медальон, а ритм уходит в дневник.
## ---------------------------------------------------------------------------

## Числа на кнопках — специально НЕ в том порядке, что в подсказке.
const NUMBERS := ["20", "5", "2", "10"]
## Порядок нажатия: «2» (индекс 2), «10» (3), «20» (0), «5» (1).
const CORRECT := [2, 3, 0, 1]

## ЦЕПОЧКА: шкатулка заперта крошечным ключиком из кукольного домика на
## втором этаже — то есть за медальоном Лизы надо сходить наверх.
@export var requires_item: String = "dollhouse_key"
@export_multiline var missing_text: String = "Крышка шкатулки заперта на крошечный замок. Нужен совсем маленький ключик."


func interact() -> void:
	if GameManager.has_flag("music_box_open"):
		if not GameManager.has_item("locket"):
			GameManager.add_item("locket")
			Sfx.play("pickup")
			GameManager.show_message("В шкатулке лежал медальон. Вы забрали его.")
			return
		GameManager.show_message("Шкатулка открыта и пуста. Только мелодия и запах пыли.")
		return

	if requires_item != "" and not GameManager.has_item(requires_item):
		GameManager.show_message(missing_text)
		return

	_add_rhythm_note()
	GameManager.show_message(
		"Маленькая шкатулка с четырьмя кнопками: 20, 5, 2, 10. "
		+ "На стене над кроватью нацарапано: «смеётся через два, потом десять, потом двадцать, потом пять»."
	)
	HUD.open_sequence(
		"Шкатулка",
		NUMBERS,
		CORRECT,
		_on_solved,
		"её смех идёт по кругу: 2, потом 10, потом 20, потом 5. Нажмите кнопки с этими числами в том же порядке.",
		"music_box"
	)


func _on_solved() -> void:
	GameManager.set_flag("music_box_open")
	Sfx.play("music")
	GameManager.unlock_achievement("nursery")
	GameManager.show_message("Шкатулка завелась: тонкая мелодия из одного и того же такта. Внутри что-то лежит.")


## Ритм её смеха уходит в дневник — он же и есть подсказка к шкатулке.
func _add_rhythm_note() -> void:
	GameManager.add_journal(
		"girl_rhythm",
		"Её ритм",
		"«Она смеётся через два, потом десять, потом двадцать, потом пять — и всё сначала.» "
		+ "Шкатулка в детской: четыре кнопки — 20, 5, 2, 10. Нажать в её порядке."
	)