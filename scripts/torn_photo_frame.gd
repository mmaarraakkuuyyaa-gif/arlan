class_name TornPhotoFrame
extends Interactable
## ---------------------------------------------------------------------------
## TornPhotoFrame — рама со рваной семейной фотографией Вороновых (#24).
##
## КУДА ПРИКРЕПИТЬ: узел TornPhoto (Area2D) в сцене upper_landing.tscn.
##
## ЛОГИКА:
##   * в раме недостаёт четырёх обрывков снимка: photo_piece_1..4;
##   * когда игрок вставляет все обрывки, снимок складывается в family_photo
##     («Семейный снимок Вороновых: Архип и Лиза, 1889–1974»), записывает
##     имена в дневник (#65) и отпирает хозяйское кресло для 5-й концовки.
## ---------------------------------------------------------------------------

const PIECES := ["photo_piece_1", "photo_piece_2", "photo_piece_3", "photo_piece_4"]
const FLAGS := ["photo_placed_1", "photo_placed_2", "photo_placed_3", "photo_placed_4"]


func interact() -> void:
	if is_complete():
		GameManager.show_message(
			"На собранном снимке — суровый Архип Воронов и маленькая Лиза со шкатулкой. Подпись: «Архип и Лиза Вороновы. Дом построен в 1889, заперт в 1974»."
		)
		return

	var placed_now := 0
	for i: int in PIECES.size():
		var item_id: String = PIECES[i]
		var flag_id: String = FLAGS[i]
		if not GameManager.has_flag(flag_id) and GameManager.has_item(item_id):
			GameManager.remove_item(item_id)
			GameManager.set_flag(flag_id)
			placed_now += 1

	var left := pieces_missing()
	if placed_now > 0:
		Sfx.play("pickup")
		if left == 0:
			GameManager.set_flag("family_photo_restored")
			GameManager.add_item("family_photo")
			GameManager.add_journal(
				"voronov_names",
				"Семья Вороновых (Архип и Лиза)",
				"На восстановленной фотографии — хозяин дома Архип Воронов и его дочь Лиза. "
				+ "Именно её тихий смех звучит за стенами, и именно его тень бродит от двери к двери."
			)
			GameManager.show_message(
				"Все четыре обрывка легли в раму! Вы восстановили Семейный снимок Архипа и Лизы Вороновых."
			)
		else:
			GameManager.show_message(
				"Вы вставили в раму обрывков: %d. Осталось найти обрывков фотографии: %d." % [placed_now, left]
			)
		return

	GameManager.show_message(
		"Рама над креслом. Снимок разорван на четыре части — осталось найти обрывков: %d." % left
	)


func pieces_missing() -> int:
	var missing := 0
	for f: String in FLAGS:
		if not GameManager.has_flag(f):
			missing += 1
	return missing


func is_complete() -> bool:
	return pieces_missing() == 0
