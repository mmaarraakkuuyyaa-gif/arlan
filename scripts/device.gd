class_name Device
extends Interactable
## ---------------------------------------------------------------------------
## Device — универсальный механизм: «нужны предметы → что-то происходит».
## Подходит для лампы, рычага, лифта — всего, что не кодовый замок.
##
## КУДА ПРИКРЕПИТЬ: узел Area2D в комнате.
##
## НАСТРОЙКА В ИНСПЕКТОРЕ:
##   requires_items — какие предметы нужны;
##   missing_text   — что сказать, если чего-то не хватает;
##   success_flag/success_text — что произойдёт, когда всё на месте;
##   consume_items  — тратить ли предметы.
## ---------------------------------------------------------------------------

@export var requires_items: Array[String] = []
@export_multiline var missing_text: String = "Для этого чего-то не хватает."
@export var success_flag: String = ""
@export_multiline var success_text: String = "Готово."
## Что сказать, если механизм уже сработал (пусто — покажем success_text).
@export_multiline var done_text: String = ""
@export var consume_items: bool = false
## Стать некликабельным после срабатывания (например, отъехавший шкаф —
## дальше игрок должен попадать в открывшуюся за ним щель, а не в шкаф).
@export var disable_when_done: bool = false
## Если задано — ПОВТОРНЫЙ клик по сработавшему механизму даёт этот финал.
@export var ending_title: String = ""
@export_multiline var ending_text: String = ""
@export var journal_id: String = ""
@export var journal_title: String = ""
@export_multiline var journal_text: String = ""


func _ready() -> void:
	super._ready()
	if disable_when_done and success_flag != "" and GameManager.has_flag(success_flag):
		input_pickable = false


func interact() -> void:
	if journal_id != "":
		GameManager.add_journal(journal_id, journal_title, journal_text)

	if success_flag != "" and GameManager.has_flag(success_flag):
		# Финальный механизм: второй клик уводит в свою концовку.
		if ending_title != "":
			Sfx.play("door")
			GameManager.end_game(ending_title, ending_text)
			return
		GameManager.show_message(done_text if done_text != "" else success_text)
		return

	for item: String in requires_items:
		if not GameManager.has_item(item):
			GameManager.show_message(missing_text)
			return

	if consume_items:
		for item: String in requires_items:
			GameManager.remove_item(item)

	if success_flag != "":
		GameManager.set_flag(success_flag)
	Sfx.play("open")
	_animate_shift()
	GameManager.show_message(success_text)

	if disable_when_done:
		input_pickable = false


## Реалистичное смещение предмета, когда механизм сработал (шкаф, засов, люк).
func _animate_shift() -> void:
	if not is_inside_tree():
		return
	var tw := create_tween()
	tw.tween_property(self, "position:x", position.x - 14.0, 0.22).set_trans(Tween.TRANS_SINE)