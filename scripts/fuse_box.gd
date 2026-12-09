class_name FuseBox
extends Interactable
## ---------------------------------------------------------------------------
## FuseBox — щиток в коридоре (головоломка с предметом).
##
## КУДА ПРИКРЕПИТЬ: узел FuseBox (Area2D) в сцене corridor (поверх
## нарисованного в фоне щитка).
##
## ЛОГИКА:
##   * без Предохранителя — подсказка, что его не хватает;
##   * с Предохранителем — вставляем, ставим флаг "lights_on"
##     (в коридоре светлеет, открывается путь в подвал).
## ---------------------------------------------------------------------------

func interact() -> void:
	if GameManager.has_flag("lights_on"):
		GameManager.show_message("Щиток довольно гудит, лампы горят. Всё в порядке.")
		return

	if not GameManager.has_item("fuse"):
		GameManager.show_message("В щитке пусто: не хватает одного предохранителя.")
		return

	GameManager.remove_item("fuse")
	GameManager.set_flag("lights_on")
	Sfx.play("open")
	GameManager.show_message("Вы вставили предохранитель. Щиток щёлкнул — коридор залил тусклый свет!")