class_name ChessPuzzle
extends Interactable
## ---------------------------------------------------------------------------
## ChessPuzzle — шахматная доска с одной фигурой белого коня (#19).
##
## КУДА ПРИКРЕПИТЬ: узел Chessboard (Area2D) в сцене music_parlor.tscn.
##
## ЛОГИКА:
##   * на доске не хватает белого коня ("chess_knight" из прачечной);
##   * когда конь у игрока, нужно провести его по маршруту Архипа Воронова:
##     B1 -> C3 -> D5 -> F6;
##   * при решении ящичек под доской плавно выдвигается и отдаёт
##     «Перстень Хозяина» (master_ring) и третий обрывок фото (photo_piece_3).
## ---------------------------------------------------------------------------

const SQUARES := ["F6", "B1", "C3", "D5"]
## Порядок: B1 (1), C3 (2), D5 (3), F6 (0).
const CORRECT := [1, 2, 3, 0]


func interact() -> void:
	if GameManager.has_flag("chess_solved"):
		GameManager.show_message("Ящичек шахматного столика выдвинут и пуст. Белый конь стоит на F6.")
		return

	if not GameManager.has_item("chess_knight"):
		GameManager.show_message(
			"Шахматная доска Архипа Воронова. На клетке B1 пустое круглое гнездо — не хватает фигуры Белого коня."
		)
		return

	GameManager.show_message(
		"Вы поставили Белого коня на доску. Проведите его по четырём клеткам партии Архипа Воронова (B1 -> C3 -> D5 -> F6)."
	)
	HUD.open_sequence(
		"Маршрут белого коня",
		SQUARES,
		CORRECT,
		_on_solved,
		"проведите коня по записи под крышкой пианино: B1, затем C3, затем D5, затем F6.",
		"chess_knight_path"
	)


func _on_solved() -> void:
	GameManager.remove_item("chess_knight")
	GameManager.set_flag("chess_solved")
	GameManager.add_item("master_ring")
	GameManager.add_item("photo_piece_3")
	Sfx.play("open")
	var tw := create_tween()
	tw.tween_property(self, "position:x", position.x + 12.0, 0.25)
	GameManager.show_message(
		"Магнит под клеткой F6 щёлкнул, и потайной ящичек столика выдвинулся! Внутри лежали Перстень Хозяина и Обрывок фото."
	)
