class_name FlagLight
extends Lighting
## ---------------------------------------------------------------------------
## FlagLight — свет в комнате включается по флагу прогресса.
##
## КУДА ПРИКРЕПИТЬ: узел Dark (CanvasModulate) комнаты.
##
## Например, в подполе темно, пока не зажгут лампу (флаг "lamp_lit").
## ---------------------------------------------------------------------------

## Флаг, который зажигает свет.
@export var flag: String = ""
@export var lit_brightness: float = 1.0
@export var unlit_brightness: float = 0.3


func _ready() -> void:
	# base нужно задать ДО super._ready(), иначе свет применится со старым значением.
	base = lit_brightness if GameManager.has_flag(flag) else unlit_brightness
	super._ready()
	GameManager.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(changed: String, value: Variant) -> void:
	if changed == flag:
		set_base(lit_brightness if bool(value) else unlit_brightness)