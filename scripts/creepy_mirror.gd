class_name CreepyMirror
extends Interactable
## ---------------------------------------------------------------------------
## CreepyMirror — зеркало, в котором за спиной игрока иногда стоит кто-то лишний.
##
## КУДА ПРИКРЕПИТЬ: узел Mirror (Area2D) в прихожей (vestibule.tscn).
##
## ЛОГИКА:
##   * создаёт внутри зеркала полупрозрачный силуэт отражения;
##   * когда свет в комнате проседает, мигает или когда Ходок/ОНО рядом —
##     силуэт за спиной проявляется в раме зеркала;
##   * при клике по зеркалу силуэт вспыхивает на миг с холодным выдохом.
## ---------------------------------------------------------------------------

const REFLECTION_TEX := preload("res://assets/generated/mono_stalker.png")

var _reflection: Sprite2D = null
var _showing_behind: bool = false


func _ready() -> void:
	super._ready()
	_reflection = Sprite2D.new()
	_reflection.texture = REFLECTION_TEX
	_reflection.scale = Vector2(0.52, 0.52)
	_reflection.modulate = Color(0.85, 0.85, 0.9, 0.0)
	_reflection.z_index = 5
	add_child(_reflection)


func _process(_delta: float) -> void:
	var light := get_tree().get_first_node_in_group("lighting")
	var dim_now := false
	if light != null and "is_dim" in light:
		dim_now = bool(light.get("is_dim"))
	var danger := Monster.is_active() or Walker.is_hunting() or dim_now
	_set_reflection_visible(danger)


func _set_reflection_visible(on: bool) -> void:
	_showing_behind = on
	if _reflection != null:
		_reflection.modulate.a = 0.72 if on else 0.0


func has_reflection_behind() -> bool:
	return _showing_behind


func interact() -> void:
	Sfx.play("breath", -6.0)
	_set_reflection_visible(true)
	GameManager.set_flag("saw_mirror_reflection")
	GameManager.show_message(
		"Вы посмотрели в мутное стекло. За вашим плечом в отражении стоял высокий бледный силуэт — но когда вы обернулись, позади никого не было."
	)
	var tw := create_tween()
	tw.tween_property(_reflection, "modulate:a", 0.88, 0.15)
	tw.tween_interval(0.9)
	tw.tween_property(_reflection, "modulate:a", 0.0, 0.45)
