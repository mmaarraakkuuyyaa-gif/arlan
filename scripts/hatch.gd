class_name Hatch
extends Interactable
## ---------------------------------------------------------------------------
## Hatch — люк в полу подвала. Финальная точка игры.
##
## КУДА ПРИКРЕПИТЬ: узел Hatch (Area2D) в сцене basement.
##
const SUB_CELLAR := "res://scenes/rooms/subcellar.tscn"

## ЛОГИКА:
##   * не сдвинуть, пока вентили не стравили пар (флаг "hatch_open");
##   * заперт навесным замком — нужен Ключ от люка;
##   * после этого клик уводит вниз, в подпол (subcellar.tscn).
## ---------------------------------------------------------------------------

func interact() -> void:
	if not GameManager.has_flag("hatch_open"):
		GameManager.show_message("Люк привинчен наглухо. Сдвинуть его можно, только стравив пар из труб.")
		return

	if not GameManager.has_item("hatch_key"):
		GameManager.show_message("Люк заперт на навесной замок. Нужен ключ от люка.")
		return

	Sfx.play("door")
	GameManager.show_message("Замок щёлкнул. Вы откинули тяжёлую крышку — вниз ведёт земляной лаз.")
	await HUD.fade_out(0.45)
	get_tree().change_scene_to_file(SUB_CELLAR)