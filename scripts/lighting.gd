class_name Lighting
extends CanvasModulate
## ---------------------------------------------------------------------------
## Lighting — «проблемы со светом» для комнаты.
##
## КУДА ПРИКРЕПИТЬ: узел Dark (CanvasModulate) в каждой комнате.
##
## ЧТО ДЕЛАЕТ:
##   * ровный базовый свет (base);
##   * частые короткие просадки (мерцание);
##   * «свет просел» — комната тускнеет на пару секунд (dim);
##   * сообщает об этом сигналом darkness_changed — на него реагирует фигура
##     в темноте (shadow_figure.gd).
##
## ВАЖНО: CanvasModulate умножает цвета всей 2D-сцены (мира), но не трогает
## UI на отдельных CanvasLayer — интерфейс остаётся читаемым.
## ---------------------------------------------------------------------------

## Свет просел (true) / вернулся (false).
signal darkness_changed(active: bool)

## Базовая яркость 0..1. Меняется извне (например, коридор темнеет без света).
@export var base: float = 1.0

@export_group("Мерцание")
@export var enable_flicker: bool = true
@export var flicker_min_delay: float = 2.0
@export var flicker_max_delay: float = 6.0

@export_group("Просадки света")
@export var enable_dims: bool = true
@export var dim_level: float = 0.28          # до какой яркости проседает
@export var dim_min_delay: float = 9.0
@export var dim_max_delay: float = 20.0
@export var dim_hold_time: float = 1.8

## Сейчас темно (свет просел).
var is_dim: bool = false

## Идёт визит монстра — собственные мерцания и просадки временно молчат,
## светом распоряжается автозагрузка Monster.
var _event: bool = false
var _tween: Tween = null

var _rng := RandomNumberGenerator.new()
var _dip_busy: bool = false


func _ready() -> void:
	add_to_group("lighting")
	_rng.randomize()

	# Сложность из настроек: чем выше, тем чаще мигает и проседает свет.
	var rate := Settings.light_rate()
	enable_flicker = enable_flicker and rate > 0.0
	enable_dims = enable_dims and rate > 0.0
	if rate > 0.0:
		flicker_min_delay /= rate
		flicker_max_delay /= rate
		dim_min_delay /= rate
		dim_max_delay /= rate

	_apply(base)

	if enable_flicker:
		var flicker_timer := Timer.new()
		flicker_timer.timeout.connect(_on_flicker_timeout)
		add_child(flicker_timer)
		flicker_timer.start(_rng.randf_range(flicker_min_delay, flicker_max_delay))

	if enable_dims:
		var dim_timer := Timer.new()
		dim_timer.one_shot = true
		dim_timer.timeout.connect(_on_dim_timeout)
		add_child(dim_timer)
		dim_timer.start(_rng.randf_range(dim_min_delay, dim_max_delay))


## Установить базовую яркость (вызывается из скрипта комнаты).
func set_base(value: float) -> void:
	base = value
	if not is_dim and not _event:
		_apply(base)


## Начался визит монстра: глушим собственные мерцания, светом правит Monster.
func begin_event() -> void:
	_event = true
	if _tween != null:
		_tween.kill()
		_tween = null
	_dip_busy = false


## Визит окончен: возвращаем обычное поведение света.
func end_event() -> void:
	_event = false
	is_dim = false
	_apply(base)


func _apply(level: float) -> void:
	color = Color(level, level, level)


func _on_flicker_timeout() -> void:
	# Перезапуск таймера со случайной задержкой.
	var timer := (get_children().filter(func(n: Node) -> bool: return n is Timer)[0]) as Timer
	timer.start(_rng.randf_range(flicker_min_delay, flicker_max_delay))

	if is_dim or _dip_busy or _event:
		return
	_dip_busy = true
	_tween = create_tween()
	var low := base * 0.22
	_tween.tween_property(self, "color", Color(low, low, low), 0.05)
	_tween.tween_property(self, "color", Color(base, base, base), 0.14)
	_tween.tween_callback(func() -> void: _dip_busy = false)


func _on_dim_timeout() -> void:
	var timers := get_children().filter(func(n: Node) -> bool: return n is Timer)
	# Перезапускаем и планируем следующую просадку.
	for node: Node in timers:
		var t := node as Timer
		if t.one_shot:
			t.start(_rng.randf_range(dim_min_delay, dim_max_delay))

	if is_dim or _event:
		return
	_do_dim()


func _do_dim() -> void:
	is_dim = true
	darkness_changed.emit(true)

	var low := base * dim_level
	_tween = create_tween()
	_tween.tween_property(self, "color", Color(low, low, low * 1.05), 0.12)
	_tween.tween_interval(dim_hold_time)
	_tween.tween_property(self, "color", Color(base, base, base), 0.35)
	_tween.tween_callback(_end_dim)


func _end_dim() -> void:
	is_dim = false
	darkness_changed.emit(false)