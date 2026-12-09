class_name ThreeLockChest
extends Interactable
## ---------------------------------------------------------------------------
## ThreeLockChest — тяжёлый сундук с тремя навесными замками в прихожей.
##
## КУДА ПРИКРЕПИТЬ: узел ThreeLockChest (Area2D) в сцене vestibule.tscn.
##
## ЛОГИКА:
##   * на сундуке три замка: нужны tri_key_1, tri_key_2 и tri_key_3;
##   * каждый найденный ключ можно применить сразу — замок щёлкает и снимается;
##   * когда сняты все три замка, крышка открывается и внутри лежит «Ключ Хозяина»
##     (master_seal), который соединяется с детским медальоном для 4-й концовки.
## ---------------------------------------------------------------------------

const KEYS := ["tri_key_1", "tri_key_2", "tri_key_3"]
const FLAGS := ["tri_lock_1", "tri_lock_2", "tri_lock_3"]
const REWARD := "master_seal"


func interact() -> void:
	# Если все три замка уже сняты — выдаём награду или говорим, что пусто.
	if is_fully_unlocked():
		if not GameManager.has_item(REWARD) and not GameManager.has_item("sealed_locket_key") and not GameManager.has_flag("front_door_unlocked"):
			GameManager.add_item(REWARD)
			Sfx.play("pickup")
			GameManager.show_message("Внутри на бархате лежал длинный Ключ Хозяина с пустым гнездом под медальон.")
			return
		GameManager.show_message("Сундук с тремя замками открыт и пуст.")
		return

	# Пробуем открыть любые замки, от которых у игрока уже есть ключи.
	var opened_now := 0
	for i: int in KEYS.size():
		var k: String = KEYS[i]
		var f: String = FLAGS[i]
		if not GameManager.has_flag(f) and GameManager.has_item(k):
			GameManager.remove_item(k)
			GameManager.set_flag(f)
			opened_now += 1

	var left := locks_remaining()
	if opened_now > 0:
		Sfx.play("open")
		if left == 0:
			GameManager.set_flag("three_locks_open")
			GameManager.add_item(REWARD)
			GameManager.show_message(
				"Последний замок рухнул на пол. В сундуке лежал Ключ Хозяина — в его кольце выемка ровно под детский медальон."
			)
		else:
			GameManager.show_message(
				"Вы сняли замков: %d. Осталось замков на сундуке: %d." % [opened_now, left]
			)
		return

	GameManager.show_message(
		"Кованый сундук заперт на три навесных замка (I, II, III). Осталось открыть: %d." % left
	)


func locks_remaining() -> int:
	var left := 0
	for f: String in FLAGS:
		if not GameManager.has_flag(f):
			left += 1
	return left


func is_fully_unlocked() -> bool:
	return locks_remaining() == 0
