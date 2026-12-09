class_name Interactable
extends Area2D
## ---------------------------------------------------------------------------
## Interactable — базовый класс всех кликабельных объектов.
##
## КУДА ПРИКРЕПИТЬ:
##   Это НЕ готовый объект, а база. Наследники: Hotspot, Note, WallLock,
##   Portrait, SecretBox, Chest, RoomGate, FuseBox, PipeValves, Hatch.
##
## ЧТО ДЕЛАЕТ:
##   * ловит клик ЛКМ по Area2D (сигнал input_event);
##   * меняет курсор на «руку» и всплывающее имя при наведении;
##   * вызывает interact(), который переопределяют наследники.
##
## НАСТРОЙКА В СЦЕНЕ:
##   * у Area2D должен быть дочерний CollisionShape2D с формой;
##   * Input > Pickable = ON (input_pickable);
##   * display_name — подпись при наведении (можно задать в инспекторе).
## ---------------------------------------------------------------------------

## Имя объекта, всплывающее рядом с курсором при наведении.
@export var display_name: String = ""


func _ready() -> void:
	input_pickable = true
	input_event.connect(_on_input_event)
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


func _on_input_event(
	_viewport: Node,
	event: InputEvent,
	_shape_index: int
) -> void:
	# Реагируем только на нажатие ЛКМ.
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.pressed and mouse_event.button_index == MOUSE_BUTTON_LEFT:
			# Пока ОНО рядом, работает только укрытие — остальное не до этого.
			if Monster.blocks_interaction() and not is_in_group("hide"):
				# Под курсором укрытие? Тогда молча пропускаем клик дальше,
				# чтобы он достался укрытию, а не столу поверх него.
				if not Monster.is_hiding_spot_under_mouse():
					Monster.urge_to_hide()
					get_viewport().set_input_as_handled()
				return
			# Гасим событие, чтобы клик по верхней точке не срабатывал
			# ещё и по объектам под ней (стол + ящик на столе).
			get_viewport().set_input_as_handled()
			Sfx.play("click", -14.0)
			interact()


func _on_mouse_entered() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)
	if display_name != "":
		HUD.show_hover(display_name)


func _on_mouse_exited() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	HUD.hide_hover()


func _exit_tree() -> void:
	# При смене комнаты mouse_exited не приходит, и подпись осталась бы висеть.
	if is_instance_valid(HUD):
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		HUD.hide_hover()


## Переопределяется в наследниках: что происходит при клике.
func interact() -> void:
	pass