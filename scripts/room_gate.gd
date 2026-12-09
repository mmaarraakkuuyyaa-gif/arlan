class_name RoomGate
extends Interactable
## ---------------------------------------------------------------------------
## RoomGate — дверь/переход между комнатами.
##
## КУДА ПРИКРЕПИТЬ: узел-дверь (Area2D) в любой комнате.
##
## НАСТРОЙКА В ИНСПЕКТОРЕ:
##   * target_scene  — сцена, куда ведёт дверь (res://scenes/rooms/...);
##   * required_item — предмет, без которого дверь заперта (или пусто);
##   * required_flag — флаг, без которого дверь заперта (или пусто);
##   * locked_text / open_text — реплики.
##
## При успешном открытии HUD плавно гасит экран и загружается новая комната.
## ---------------------------------------------------------------------------

@export_file("*.tscn") var target_scene: String = ""
@export var required_item: String = ""
@export var required_flag: String = ""
@export_multiline var locked_text: String = "Заперто."
@export_multiline var open_text: String = "Дверь отворилась, и вы шагнули дальше."

## Визуальная створка и щель приоткрытой двери (создаются автоматически).
var _door_gap: Polygon2D = null
var _door_leaf: Polygon2D = null
var is_door_ajar: bool = false


func _ready() -> void:
	super._ready()
	_build_door_visuals()
	GameManager.flag_changed.connect(func(_f: String, _v: Variant) -> void: _refresh_door_state())
	GameManager.inventory_changed.connect(_refresh_door_state)
	_refresh_door_state()


## Правый клик мыши по двери — заглянуть в замочную скважину / щель (#33).
func _on_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			get_viewport().set_input_as_handled()
			peek_keyhole()
			return
	super._on_input_event(_viewport, event, _shape_idx)


## Заглянуть в замочную скважину: проверяет, не стоит ли за дверью Ходок (#33).
func peek_keyhole() -> String:
	var dest_id := target_scene.get_file().get_basename() if target_scene != "" else ""
	Sfx.play("click", -14.0)
	if dest_id != "" and Walker.current_room == dest_id:
		Sfx.play("heartbeat", -4.0)
		var warn := "Вы заглянули в замочную скважину: прямо за дверью стоит высокий бледный Ходок! Входить сейчас нельзя."
		GameManager.show_message(warn)
		return warn
	var calm := "Вы заглянули в замочную скважину: за дверью тихо и никого нет."
	GameManager.show_message(calm)
	return calm


func is_unlocked() -> bool:
	if required_flag != "" and not GameManager.has_flag(required_flag):
		return false
	if required_item != "" and not GameManager.has_item(required_item):
		return false
	return true


## Визуальное различие закрытой и приоткрытой двери + створка для анимации.
func _build_door_visuals() -> void:
	_door_gap = Polygon2D.new()
	_door_gap.name = "DoorGapVisual"
	_door_gap.polygon = PackedVector2Array([
		Vector2(34, -95), Vector2(46, -92), Vector2(46, 95), Vector2(34, 95)
	])
	_door_gap.color = Color(0.03, 0.03, 0.04, 0.0)
	add_child(_door_gap)

	_door_leaf = Polygon2D.new()
	_door_leaf.name = "DoorLeafVisual"
	_door_leaf.polygon = PackedVector2Array([
		Vector2(-36, -92), Vector2(34, -92), Vector2(34, 92), Vector2(-36, 92)
	])
	_door_leaf.color = Color(0.18, 0.18, 0.20, 0.14)
	add_child(_door_leaf)


func _refresh_door_state() -> void:
	is_door_ajar = is_unlocked()
	if _door_gap != null:
		# Когда дверь отперта — сбоку видна тёмная полоса приоткрытой щели;
		# когда заперта — створка плотно прижата.
		_door_gap.color.a = 0.62 if is_door_ajar else 0.0
	if _door_leaf != null:
		_door_leaf.scale.x = 0.88 if is_door_ajar else 1.0


## Плавная анимация распахивания створки перед переходом в комнату.
func _animate_door_swing() -> void:
	if _door_leaf == null or not is_inside_tree():
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_door_leaf, "scale:x", 0.22, 0.32).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_door_leaf, "position:x", -24.0, 0.32)
	if _door_gap != null:
		tw.tween_property(_door_gap, "color:a", 0.88, 0.28)


func interact() -> void:
	if required_flag != "" and not GameManager.has_flag(required_flag):
		GameManager.show_message(locked_text)
		return

	if required_item != "" and not GameManager.has_item(required_item):
		GameManager.show_message(locked_text)
		return

	if target_scene.is_empty():
		GameManager.show_message(open_text)
		return

	GameManager.show_message(open_text)
	Sfx.play("door")
	_animate_door_swing()
	await HUD.fade_out(0.45)
	get_tree().change_scene_to_file(target_scene)