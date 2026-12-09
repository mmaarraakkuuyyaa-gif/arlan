class_name MonsterHit
extends Interactable
## ---------------------------------------------------------------------------
## MonsterHit — кликабельная зона монстра (силуэта в темноте).
##
## НЕ прикрепляется вручную: узел создаёт сам shadow_figure.gd в _ready()
## (Area2D + CollisionShape2D по размеру спрайта).
##
## ПОВЕДЕНИЕ:
##   * пока монстр невидим — зона выключена, клик невозможен;
##   * курсор и подпись при наведении НЕ показываем (иначе скример ждёшь);
##   * клик -> scare() у родителя: громкий крик + лицо на весь экран.
## ---------------------------------------------------------------------------

func _ready() -> void:
	super._ready()
	var figure := get_parent()
	if figure != null:
		figure.visibility_changed.connect(_sync_pickable)
	_sync_pickable()


func _sync_pickable() -> void:
	var figure := get_parent()
	input_pickable = figure != null and figure.visible


# Намеренно пусто: не подсказываем игроку, что тут что-то есть.
func _on_mouse_entered() -> void:
	pass


func _on_mouse_exited() -> void:
	pass


func interact() -> void:
	var figure := get_parent()
	if figure != null and figure.has_method("scare"):
		figure.scare()