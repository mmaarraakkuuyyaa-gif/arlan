class_name ShadowFigure
extends Sprite2D
## ---------------------------------------------------------------------------
## ShadowFigure — силуэт, который появляется в комнате, когда свет просел.
##
## КУДА ПРИКРЕПИТЬ: узел Sprite2D (текстура mono_figure.png) в комнате.
##
## ЛОГИКА:
##   * подписывается на сигнал darkness_changed у узла Lighting (группа "lighting");
##   * когда свет просел — с шансом appeared_chance появляется в случайной точке;
##   * когда свет вернулся — исчезает.
## ---------------------------------------------------------------------------

## Шанс появления при каждой просадке света (0..1).
@export var appeared_chance: float = 0.65
## Область случайного появления (в координатах комнаты).
@export var area_min: Vector2 = Vector2(180, 240)
@export var area_max: Vector2 = Vector2(1080, 560)
## Как долго силуэт остаётся видимым после возврата света (сек).
@export var linger_after_light: float = 0.35

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	visible = false
	add_to_group("figure")   # автозагрузка Monster ищет фигуру по этой группе
	_rng.randomize()
	_create_hit_area()

	var lighting := get_tree().get_first_node_in_group("lighting")
	if lighting != null:
		lighting.darkness_changed.connect(_on_darkness_changed)


func _on_darkness_changed(active: bool) -> void:
	if active:
		if _rng.randf() > appeared_chance:
			return
		position = Vector2(
			_rng.randf_range(area_min.x, area_max.x),
			_rng.randf_range(area_min.y, area_max.y)
		)
		visible = true
		Sfx.play("step", -12.0)
	else:
		# Небольшая задержка: силуэт видно ещё миг, пока свет возвращается.
		await get_tree().create_timer(linger_after_light).timeout
		visible = false


## Скример: очевидный клик по монстру. Крик + лицо на весь экран, монстр исчезает.
func scare() -> void:
	Sfx.play("scream", 0.0)
	HUD.jumpscare()
	visible = false


## Зона клика создаётся кодом: отдельный Area2D по размеру спрайта.
func _create_hit_area() -> void:
	var area := Area2D.new()
	area.name = "HitArea"
	area.set_script(load("res://scripts/monster_hit.gd"))

	var collision := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	var size := Vector2(200, 400)
	if texture != null:
		size = texture.get_size()
	# Зона чуть меньше картинки — чтобы попадать именно по фигуре.
	rect.size = size * 0.7
	collision.shape = rect

	area.add_child(collision)
	add_child(area)