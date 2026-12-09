class_name SecretBox
extends Interactable
## ---------------------------------------------------------------------------
## SecretBox — потайной ящик с Ключом №1.
##
## КУДА ПРИКРЕПИТЬ: узел SecretBox (Area2D) в сцене chamber.
##
## ЛОГИКА:
##   * изначально скрыт и некликабелен;
##   * ждёт флаг "code_solved" от WallLock и появляется;
##   * клик забирает Ключ №1.
## ---------------------------------------------------------------------------

func _ready() -> void:
	super._ready()    # обязательно: подключает клик и наведение из Interactable
	GameManager.flag_changed.connect(_on_flag_changed)
	GameManager.inventory_changed.connect(_update_visibility)
	_update_visibility()


func _on_flag_changed(flag: String, value: Variant) -> void:
	if flag != "code_solved" or not value:
		return
	_update_visibility()
	Sfx.play("open")
	GameManager.show_message("Рядом щёлкнуло — потайной ящик приоткрылся. Внутри что-то блестит.")


func _update_visibility() -> void:
	# Как только ключ забрали — потайной ящик исчезает из комнаты.
	var taken: bool = GameManager.has_item("key_1")
	var opened: bool = GameManager.has_flag("code_solved") and not taken
	visible = opened
	input_pickable = opened


func interact() -> void:
	if GameManager.has_item("key_1"):
		GameManager.show_message("Ящик пуст.")
		return
	GameManager.add_item("key_1")
	Sfx.play("pickup")
	GameManager.show_message("Вы забрали Ключ №1.")