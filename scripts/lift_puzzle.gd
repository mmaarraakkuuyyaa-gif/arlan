class_name LiftPuzzle
extends Interactable
## ---------------------------------------------------------------------------
## LiftPuzzle — механизм противовесов старого лифта (открывает Второй этаж).
##
## КУДА ПРИКРЕПИТЬ: узел LiftControls (Area2D) в сцене lift_shaft.tscn.
##
## ЛОГИКА:
##   * три чугунных противовеса: «III», «I», «II» и финальный рычаг «ПУСК»;
##   * нужно сбалансировать грузы по возрастанию: I -> II -> III -> ПУСК;
##   * когда решено — клеть лифта плавно сдвигается вверх и открывает выход
##     на Второй этаж (флаг "lift_repaired").
## ---------------------------------------------------------------------------

const WEIGHTS := ["Груз III", "Груз I", "Груз II", "ПУСК"]
## Порядок: Груз I (1), Груз II (2), Груз III (0), ПУСК (3).
const CORRECT := [1, 2, 0, 3]

## ЦЕПОЧКА: ворот лифта без рукоятки не крутится, а рукоятка лежит в ключнице
## прихожей (загадка «Ключница Архипа Воронова»).
@export var requires_item: String = "lift_crank"
@export_multiline var missing_text: String = "В гнезде ворота пусто — рукоятку сняли. Без заводной рукоятки тросы не натянуть."


func interact() -> void:
	if GameManager.has_flag("lift_repaired"):
		GameManager.show_message(
			"Противовесы натянуты, клеть лифта стоит вровень с площадкой второго этажа."
		)
		return

	if requires_item != "" and not GameManager.has_item(requires_item):
		GameManager.show_message(missing_text)
		return

	GameManager.show_message(
		"Коробка управления подъёмником. На табличке Архипа Воронова: «Снимай стопоры с грузов по старшинству: I, II, III — и жми ПУСК»."
	)
	HUD.open_sequence(
		"Противовесы лифта",
		WEIGHTS,
		CORRECT,
		_on_solved,
		"сначала нажмите Груз I, затем Груз II, затем Груз III и последним — ПУСК.",
		"lift_weights"
	)


func _on_solved() -> void:
	GameManager.set_flag("lift_repaired")
	Sfx.play("lift")
	_animate_cage_movement()
	GameManager.show_message(
		"Тросы натянулись со звоном! Тяжёлая клеть плавно пошла вверх и зафиксировалась у площадки второго этажа."
	)


## Реалистичное движение клети лифта при запуске механизма.
func _animate_cage_movement() -> void:
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y - 18.0, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "position:y", position.y, 0.25)
