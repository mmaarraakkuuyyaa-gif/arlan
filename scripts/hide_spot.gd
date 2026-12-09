class_name HideSpot
extends Interactable
## ---------------------------------------------------------------------------
## HideSpot — укрытие в комнате (под кроватью, под столом, за ящиками…).
##
## КУДА ПРИКРЕПИТЬ: узел Area2D в каждой комнате (кровати — «под», столы — «под»).
##   * Area2D в группе "hide" — её ищет автозагрузка Monster;
##   * дочерний CollisionShape2D задаёт область укрытия;
##   * спрайт-маркер создаётся кодом, отдельная картинка в сцене не нужна.
##
## ЛОГИКА:
##   * вне визита монстра клик = подсказка игроку, что тут можно прятаться;
##   * когда свет мигает трижды и гаснет — клик здесь спасает жизнь;
##   * во время темноты укрытие подсвечивается пульсирующим кольцом.
## ---------------------------------------------------------------------------

const MARKER_TEXTURE := preload("res://assets/generated/mono_hide_marker.png")

var _marker: Sprite2D = null
var _pulse: float = 0.0
## Сколько раз подряд игрок прятался именно здесь (#34 — укрытие запоминается).
var times_used_in_row: int = 0


func _ready() -> void:
	super._ready()
	add_to_group("hide")
	_create_marker()
	set_marker(false)


## Выгорело ли укрытие от трёх пряток подряд (#34).
func is_compromised() -> bool:
	return times_used_in_row >= 3


func note_used() -> void:
	times_used_in_row += 1


func reset_usage() -> void:
	times_used_in_row = 0


func _process(delta: float) -> void:
	if _marker == null or not _marker.visible:
		return
	_pulse += delta * 4.0
	_marker.modulate.a = 0.35 + 0.35 * (0.5 + 0.5 * sin(_pulse))


## Показать/скрыть подсветку укрытия (зовёт Monster).
func set_marker(on: bool) -> void:
	if _marker == null:
		return
	_marker.visible = on
	_pulse = 0.0


func interact() -> void:
	# Укрытие спасает от обоих: и от ОНО, и от Ходока.
	if Monster.player_hid(self) or Walker.player_hid(self):
		note_used()
		return

	if Monster.is_active():
		GameManager.show_message("Вы уже спрятались. Сидите тихо (зажмите ПРОБЕЛ, чтобы задержать дыхание).")
		return

	GameManager.show_message(
		"Здесь можно спрятаться. Когда свет мигнёт три раза и погаснет — успейте сюда. Внутри гвоздём нацарапано послание прошлого пленника."
	)
	GameManager.add_journal(
		"hiding",
		"Где прятаться",
		"Свет мигает три раза — значит, ОНО близко. Успейте забраться в укрытие и зажмите ПРОБЕЛ, чтобы задержать дыхание."
	)
	GameManager.add_journal(
		"prisoner_note",
		"Послание прошлого пленника",
		"В темноте укрытия нацарапано гвоздём: «Не прячься в одном и том же углу три раза подряд — Архип Воронов запоминает, где ты дышишь»."
	)


## Маркер-кольцо создаётся кодом и подгоняется под область укрытия.
func _create_marker() -> void:
	_marker = Sprite2D.new()
	_marker.name = "Marker"
	_marker.texture = MARKER_TEXTURE
	_marker.visible = false
	_marker.z_index = 20

	var shape_node := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node != null and shape_node.shape is RectangleShape2D:
		var rect: RectangleShape2D = shape_node.shape
		var size := rect.size
		var tex_size: Vector2 = MARKER_TEXTURE.get_size()
		if tex_size.x > 0.0 and tex_size.y > 0.0:
			_marker.scale = Vector2(size.x / tex_size.x, size.y / tex_size.y) * 1.15

	add_child(_marker)