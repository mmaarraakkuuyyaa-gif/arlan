class_name Room
extends Node2D
## ---------------------------------------------------------------------------
## Room — корневой скрипт комнаты. Отвечает только за атмосферу и вступление.
##
## КУДА ПРИКРЕПИТЬ: корневой узел каждой комнаты (chamber, corridor, basement).
##
## НАСТРОЙКА В ИНСПЕКТОРЕ:
##   * intro_message      — сообщение при входе;
##   * vignette_*         — сила виньетки (для подвала/коридора темнее);
##   * (светом управляет отдельный узел Dark со скриптом lighting.gd).
## ---------------------------------------------------------------------------

@export_multiline var intro_message: String = ""
@export var vignette_strength: float = 0.85
@export var vignette_inner: float = 0.35
@export var vignette_outer: float = 0.85

const VISITED_PREFIX := "visited_"
## Что сказать игроку при повторном входе в комнату.
const RETURN_MESSAGES := {
	"chamber": "Вы вернулись в комнату. Здесь всё так же.",
	"corridor": "Вы снова в коридоре.",
	"study": "Вы снова в кабинете.",
	"pantry": "Вы снова в кладовой.",
	"hideout": "Вы снова в тайнике за шкафом.",
	"basement": "Вы снова в подвале.",
	"subcellar": "Вы снова в подполе.",
	"attic": "Вы снова на чердаке.",
	"nursery": "Вы снова в детской. Царапины на стене всё там же.",
	"radio_room": "Вы снова в радиорубке. Приёмник тихо гудит.",
	"vestibule": "Вы снова в прихожей перед парадной дверью.",
	"well_yard": "Вы снова в колодезном дворе.",
	"lift_shaft": "Вы снова в шахте старого лифта.",
	"upper_landing": "Вы снова в холле второго этажа.",
	"music_parlor": "Вы снова в музыкальной гостиной.",
	"laundry": "Вы снова в подвальной прачечной.",
}

const CEILING_TEX := preload("res://assets/generated/mono_ceiling_shadow.png")
const WINDOW_GIRL_TEX := preload("res://assets/generated/mono_girl_silhouette.png")

var _ceiling_shadow: Sprite2D = null
var _ceiling_active: bool = false
var _window_silhouette: Sprite2D = null
var _lightning_timer: float = 16.0


func _ready() -> void:
	# Возвращаем интерфейс, если до этого были меню или катсцена.
	HUD.set_gameplay_ui_visible(true)
	HUD.set_vignette(vignette_strength, vignette_inner, vignette_outer)

	_setup_ceiling_shadow()
	_setup_window_lightning()

	# Ключ комнаты берём из имени файла сцены (chamber / corridor / basement).
	var key := scene_file_path.get_file().get_basename() if scene_file_path != "" else ""
	Navigation.enter_room(scene_file_path)

	# Запоминаем прогресс на входе в комнату — «Продолжить» в меню вернёт сюда.
	GameManager.save_game(scene_file_path)

	# Вступление показываем только при первом входе.
	var first_visit := key == "" or not GameManager.has_flag(VISITED_PREFIX + key)
	if key != "":
		GameManager.set_flag(VISITED_PREFIX + key)

	if first_visit:
		if intro_message != "":
			GameManager.show_message(intro_message)
	elif Walker.left_traces_in(key):
		_spawn_walker_trace()
		GameManager.show_message(
			RETURN_MESSAGES.get(key, "Вы вернулись.")
			+ " На полу темнеют свежие следы и вещи чуть сдвинуты — Ходок только что был здесь."
		)
	elif RETURN_MESSAGES.has(key):
		GameManager.show_message(RETURN_MESSAGES[key])

	await HUD.fade_in(0.6)


func _process(delta: float) -> void:
	_update_ceiling_shadow()
	if _window_silhouette != null:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			trigger_lightning_flash()
			_lightning_timer = randf_range(16.0, 28.0)


# --- Третий монстр: «Тень на потолке» (#31) --------------------------------
func _setup_ceiling_shadow() -> void:
	_ceiling_shadow = Sprite2D.new()
	_ceiling_shadow.name = "CeilingShadow"
	_ceiling_shadow.texture = CEILING_TEX
	_ceiling_shadow.position = Vector2(640.0, 74.0)
	_ceiling_shadow.modulate = Color(1, 1, 1, 0.0)
	_ceiling_shadow.z_index = 45
	add_child(_ceiling_shadow)


func _update_ceiling_shadow() -> void:
	if _ceiling_shadow == null:
		return
	var light := get_node_or_null("Dark") as CanvasModulate
	var dark_room := light != null and light.color.r < 0.52
	# Если навести курсор (луч фонарика) близко к потолку — Тень отступает!
	var mouse := get_viewport().get_mouse_position() if get_viewport() != null else Vector2(640, 500)
	var chased_by_beam := mouse.y < 155.0 and absf(mouse.x - _ceiling_shadow.position.x) < 220.0
	if chased_by_beam and _ceiling_active:
		banish_ceiling_shadow()
		return
	_ceiling_active = dark_room and not chased_by_beam
	_ceiling_shadow.modulate.a = 0.86 if _ceiling_active else 0.0


func is_ceiling_shadow_active() -> bool:
	return _ceiling_active


func banish_ceiling_shadow() -> void:
	_ceiling_active = false
	if _ceiling_shadow != null:
		_ceiling_shadow.modulate.a = 0.0


# --- Молния за окном и силуэт снаружи (#41) --------------------------------
func _setup_window_lightning() -> void:
	var win := get_node_or_null("Window") as Node2D
	if win == null:
		return
	_window_silhouette = Sprite2D.new()
	_window_silhouette.name = "WindowLightningSilhouette"
	_window_silhouette.texture = WINDOW_GIRL_TEX
	_window_silhouette.position = win.position + Vector2(0.0, 12.0)
	_window_silhouette.scale = Vector2(0.42, 0.42)
	_window_silhouette.modulate = Color(0.95, 0.95, 0.98, 0.0)
	_window_silhouette.z_index = 18
	add_child(_window_silhouette)


## Вспышка молнии за окном: высвечивает силуэт за стеклом и гремит громом (#41).
func trigger_lightning_flash() -> bool:
	if _window_silhouette == null:
		return false
	Sfx.play("thunder", -9.0)
	_window_silhouette.modulate.a = 0.88
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(_window_silhouette, "modulate:a", 0.0, 0.35)
	return true


## Визуальный след Ходка в комнате: сдвинутые предметы и бледная метка у проёма.
func _spawn_walker_trace() -> void:
	var mark := Polygon2D.new()
	mark.name = "WalkerTrace"
	mark.polygon = PackedVector2Array([
		Vector2(-28, -6), Vector2(28, -4), Vector2(22, 6), Vector2(-24, 5)
	])
	mark.color = Color(0.75, 0.75, 0.78, 0.28)
	mark.position = Vector2(640, 620)
	add_child(mark)