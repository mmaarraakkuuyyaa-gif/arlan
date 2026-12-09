class_name Corridor
extends Lighting
## ---------------------------------------------------------------------------
## Corridor — свет в коридоре (скрипт вешается на узел Dark, не на корень).
##
## Пока в щитке нет предохранителя (нет флага lights_on), коридор почти тёмный;
## после починки щитка светлеет. Плюс обычные мерцания и просадки из Lighting.
## ---------------------------------------------------------------------------

const LIGHT_FLAG := "lights_on"
const LIT_BRIGHTNESS := 1.0
const UNLIT_BRIGHTNESS := 0.22


func _ready() -> void:
	# base нужно задать ДО super._ready(), иначе свет применится со старым значением.
	base = LIT_BRIGHTNESS if GameManager.has_flag(LIGHT_FLAG) else UNLIT_BRIGHTNESS
	super._ready()
	GameManager.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(flag: String, value: Variant) -> void:
	if flag == LIGHT_FLAG:
		set_base(LIT_BRIGHTNESS if bool(value) else UNLIT_BRIGHTNESS)