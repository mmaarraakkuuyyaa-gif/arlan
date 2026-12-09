class_name HubDoor
extends Interactable
## ---------------------------------------------------------------------------
## HubDoor — одна дверь, которая ведёт во ВСЕ новые комнаты дома.
##
## КУДА ПРИКРЕПИТЬ: узел HubDoor (Area2D) в сцене chamber.tscn.
##
## ЗАЧЕМ: новые комнаты спрятаны за загадками (прихожая — за светом в коридоре,
## радиорубка — за чердаком, лифт на второй этаж — за противовесами и т.д.),
## поэтому посмотреть их все сразу было нельзя. Эта дверь открывает панель
## со списком всех новых комнат и переносит в любую из них.
##
## ЛОГИКА:
##   * клик — панель со списком восьми новых комнат;
##   * уже посещённые отмечены галочкой, ещё не открытые — кружком;
##   * выбор комнаты сразу гасит экран и переносит туда.
## ---------------------------------------------------------------------------

## Все комнаты, добавленные после первых восьми. Порядок — по этажам.
const DESTINATIONS := [
	{"id": "vestibule", "name": "Прихожая", "scene": "res://scenes/rooms/vestibule.tscn"},
	{"id": "lift_shaft", "name": "Шахта старого лифта", "scene": "res://scenes/rooms/lift_shaft.tscn"},
	{"id": "upper_landing", "name": "Холл второго этажа", "scene": "res://scenes/rooms/upper_landing.tscn"},
	{"id": "music_parlor", "name": "Музыкальная гостиная", "scene": "res://scenes/rooms/music_parlor.tscn"},
	{"id": "radio_room", "name": "Радиорубка под крышей", "scene": "res://scenes/rooms/radio_room.tscn"},
	{"id": "laundry", "name": "Прачечная в подвале", "scene": "res://scenes/rooms/laundry.tscn"},
	{"id": "nursery", "name": "Детская за подполом", "scene": "res://scenes/rooms/nursery.tscn"},
	{"id": "well_yard", "name": "Колодезный двор", "scene": "res://scenes/rooms/well_yard.tscn"},
]

const HINT := (
	"эта дверь ведёт в каждую новую комнату дома: прихожая, шахта лифта, "
	+ "холл второго этажа, музыкальная гостиная, радиорубка, прачечная, "
	+ "детская за подполом и колодезный двор."
)


func interact() -> void:
	GameManager.add_journal(
		"hub_door",
		"Дверь во все новые комнаты",
		"В комнате, где вы проснулись, есть дверь-проводник. Она открывает путь "
		+ "в каждую из новых комнат дома: прихожую, шахту лифта, холл второго этажа, "
		+ "музыкальную гостиную, радиорубку, прачечную, детскую за подполом и колодезный двор."
	)
	GameManager.show_message(
		"Вы толкнули низкую дверь в стене — за ней не коридор, а сразу весь дом. "
		+ "Выберите комнату, куда хотите попасть."
	)
	HUD.open_choice_list(
		"ДВЕРЬ-ПРОВОДНИК — куда идём?",
		destination_labels(),
		_on_destination_picked,
		HINT
	)


## Список пунктов для панели: галочка — уже были, кружок — ещё нет.
func destination_labels() -> Array:
	var labels: Array = []
	for entry: Dictionary in DESTINATIONS:
		var id := str(entry.get("id", ""))
		var seen := GameManager.has_flag("visited_" + id)
		labels.append(("%s  %s" % ["✓" if seen else "○", str(entry.get("name", id))]))
	return labels


## Выбрана комната: гасим экран и переносим игрока туда.
func _on_destination_picked(label: String) -> void:
	for entry: Dictionary in DESTINATIONS:
		if label.ends_with(str(entry.get("name", ""))):
			await HUD.fade_out(0.45)
			get_tree().change_scene_to_file(str(entry.get("scene", "")))
			return
	GameManager.show_message("Эта дверь почему-то не открылась.")
