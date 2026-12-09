class_name WallLock
extends Interactable
## ---------------------------------------------------------------------------
## WallLock — настенный кодовый замок (головоломка №1).
##
## КУДА ПРИКРЕПИТЬ: узел WallLock (Area2D) в сцене chamber.
##
## ЛОГИКА:
##   * клик -> HUD.open_number_pad() открывает цифровую панель;
##   * верный код ставит флаг "code_solved", на который реагирует SecretBox;
##   * сам замок ничего не знает про ящик — только про флаг.
## ---------------------------------------------------------------------------

## Код — цифры года рождения хозяина (1974), расставленные по старшинству: 1479.
const CORRECT_CODE := "1479"


func interact() -> void:
	if GameManager.has_flag("code_solved"):
		GameManager.show_message("Замок снят, панель погасла.")
		return
	HUD.open_number_pad(
		"Кодовый замок",
		CORRECT_CODE,
		_on_solved,
		"записка говорит: хозяин родился в 1974 году, а цифры надо расставить по старшинству — младшая вперёд.",
		"wall_lock"
	)


func _on_solved() -> void:
	GameManager.set_flag("code_solved")