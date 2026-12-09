class_name Chest
extends Interactable
## ---------------------------------------------------------------------------
## Chest — сундук с Главным ключом.
##
## КУДА ПРИКРЕПИТЬ: узел Chest (Area2D) в сцене chamber.
## Внутри узла есть дочерний Sprite2D — его текстуру меняем при открытии.
##
## ЛОГИКА:
##   * клик -> нужен Ключ №1 в инвентаре;
##   * при успехе меняем спрайт на открытый и выдаём Главный ключ.
## ---------------------------------------------------------------------------

const TEXTURE_CLOSED := preload("res://assets/generated/mono_chest.png")
const TEXTURE_OPEN := preload("res://assets/generated/mono_chest_open.png")

@onready var _sprite: Sprite2D = $Sprite2D

var _is_open := false


func interact() -> void:
	if _is_open:
		GameManager.show_message("Сундук пуст.")
		return

	if not GameManager.has_item("key_1"):
		GameManager.show_message("Сундук заперт на врезной замок. Сначала нужен Ключ №1.")
		return

	_is_open = true
	_sprite.texture = TEXTURE_OPEN
	Sfx.play("open")

	GameManager.add_item("main_key")
	GameManager.set_flag("chest_opened")
	GameManager.show_message("Сундук открыт! Внутри лежал Главный ключ.")