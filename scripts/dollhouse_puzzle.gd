class_name DollhousePuzzle
extends Interactable
## ---------------------------------------------------------------------------
## DollhousePuzzle — Кукольный домик, точная копия особняка Вороновых (#27).
##
## КУДА ПРИКРЕПИТЬ: узел Dollhouse (Area2D) в сцене upper_landing.tscn.
##
## ЛОГИКА:
##   * перед игроком макет дома с четырьмя мини-створками комнат;
##   * нужно нажать комнаты сверху вниз от крыши до фундамента:
##     Чердак -> 2-й этаж -> 1-й этаж -> Подпол;
##   * крыша макета плавно приподнимается, отдавая Крошечный ключик (dollhouse_key)
##     и четвёртый обрывок семейного фото (photo_piece_4).
## ---------------------------------------------------------------------------

const MINI_FLOORS := ["1-й этаж", "Подпол", "Чердак", "2-й этаж"]
## Сверху вниз: Чердак (2), 2-й этаж (3), 1-й этаж (0), Подпол (1).
const CORRECT := [2, 3, 0, 1]

## ЦЕПОЧКА: макет связан с настоящей клетью лифта — пока противовесы не
## уравновешены, крышка макета заперта (и через дверь-проводник тоже).
@export var requires_flag: String = "lift_repaired"
@export_multiline var missing_text: String = "Крышка макета заперта на защёлку. На ней вырезано: «Дом откроется тому, кто поднял его лифт»."


func interact() -> void:
	if GameManager.has_flag("dollhouse_open"):
		GameManager.show_message("Крыша кукольного домика откинута. Внутри крошечные фигурки Архипа и Лизы.")
		return

	if requires_flag != "" and not GameManager.has_flag(requires_flag):
		GameManager.show_message(missing_text)
		return

	GameManager.show_message(
		"Деревянный кукольный домик — точная копия особняка Вороновых. На цоколе надпись: "
		+ "«Обойди дом сверху до самого дна: от конька крыши до сырого подпола»."
	)
	HUD.open_sequence(
		"Кукольный домик",
		MINI_FLOORS,
		CORRECT,
		_on_solved,
		"нажимайте ярусы сверху вниз: Чердак, 2-й этаж, 1-й этаж, Подпол.",
		"dollhouse_floors"
	)


func _on_solved() -> void:
	GameManager.set_flag("dollhouse_open")
	GameManager.add_item("dollhouse_key")
	GameManager.add_item("photo_piece_4")
	Sfx.play("open")
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y - 12.0, 0.3)
	GameManager.show_message(
		"Крыша кукольного домика откинулась! В крошечной детской лежали Крошечный ключик и четвёртый Обрывок семейной фотографии."
	)
