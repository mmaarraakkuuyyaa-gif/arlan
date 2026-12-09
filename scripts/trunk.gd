class_name Trunk
extends Interactable
## ---------------------------------------------------------------------------
## Trunk — сундук на чердаке (головоломка №5).
##
## КУДА ПРИКРЕПИТЬ: узел Trunk (Area2D) в сцене attic.
##
## ЛОГИКА: код (7142) записан в накладной из ящика в кабинете.
## Верный код открывает сундук и выдаёт Ключ от люка.
## ---------------------------------------------------------------------------

## Код — разность лет: 1974 − 1889 = 85.
const CORRECT_CODE := "85"


func interact() -> void:
	if GameManager.has_flag("trunk_open"):
		GameManager.show_message("Сундук пуст. Только пыль и запах старой ткани.")
		return

	# Первый шаг: поддеть ломом прибитую крышку.
	if not GameManager.has_flag("trunk_pried"):
		if not GameManager.has_item("crowbar"):
			GameManager.show_message("Крышка сундука прибита гвоздями. Голыми руками не открыть — нужен лом.")
			return
		GameManager.set_flag("trunk_pried")
		Sfx.play("open")
		GameManager.show_message("Вы поддели крышку ломом. Она поддалась — но под ней ещё кодовый замок.")
		return

	# Второй шаг: подобрать код (записан в накладной из ящика в кабинете).
	if not GameManager.has_journal("attic_code"):
		GameManager.show_message("Сундук заперт на кодовый замок. Кода вы пока не знаете.")

	HUD.open_number_pad(
		"Замок на сундуке",
		CORRECT_CODE,
		_on_solved,
		"накладная из кабинета: код — разность лет. Хозяин родился в 1974-м, дом построен в 1889-м.",
		"attic_trunk"
	)


func _on_solved() -> void:
	GameManager.set_flag("trunk_open")
	GameManager.add_item("hatch_key")
	Sfx.play("open")
	GameManager.show_message("Замок щёлкнул. В сундуке лежал небольшой ключ с биркой «ЛЮК».")