# Game Concept

**ХОЗЯИН ЖДЁТ (The Host Is Waiting)** is a survival horror quest prototype set inside a dark house with locked rooms. The player wakes up in an empty chamber, searches for clues and notes, manages their inventory, and tries to unlock an escape route while avoiding the host entity.

# Current progress

- [x] Main menu interface with difficulty selection (`СПОКОЙНО`, `ОБЫЧНО`, `СТРАШНО`, `КОШМАР`), game toggles (`ОНО появляется в доме`, `Подсказки в загадках`, `Таймер спидрана`, `Режим «Луч фонарика»`), and audio sliders (`общая`, `гул`, `звуки`)
- [x] Starting chamber scene (`main.tscn`) with interactive room props (bed, locked chest, door, keypad, portrait), dialogue box introduction (`Вы проснулись на холодном полу...`), inventory bar (`Инвентарь: пусто`), and journal counter (`Дневник (0) записки 0/14`)
- [x] Floor monster baseline script in `res://scripts/floor_monster.gd` (partial: contains `chase_speed = 4.5`, `catches`, `MAX_CATCHES = 3`, `move_and_slide()`, and `_on_player_caught()` structure; full AI navigation and jumpscare wiring are still in progress)
- [ ] Multi-floor cleaning tasks and escape route unlocking (planned for Semester 2)
- [ ] Monster patrol AI and multi-floor pathfinding navigation
- [ ] Sound effects, footsteps, breathing, and ambient horror audio integration
- [ ] Complete HUD prompts, interactive item feedback, and game over screens

# Prototype screenshots

![Main menu of ХОЗЯИН ЖДЁТ](screenshots/screenshot1.png)
*Main menu in Godot showing the game title, difficulty options, gameplay toggles, and audio volume sliders.*

![Starting chamber gameplay](screenshots/screenshot2.png)
*Starting chamber featuring the bed, locked chest, door, keypad, portrait, inventory bar, journal counter, and introductory dialogue box.*

# How one feature works

- **File path:** `res://scripts/floor_monster.gd`
- **Function / Node:** `floor_monster.gd` / floor monster node
- **Trigger:** Activated during gameplay on a floor when the monster detects, pursues, or catches the player.
- **How it works:** Updates the floor monster's state, movement/hunting behavior, and catch/survival counter in GDScript (`chase_speed`, `catches`, `MAX_CATCHES = 3`, `move_and_slide()`, and `_on_player_caught()`).
- **What the player sees:** The monster hunting across the floor and triggering the jumpscare sequence when it catches the player (up to three catches before death).
- **Effect of one change:** Changing the monster's chase speed, detection range, or catch handling makes surviving and cleaning each floor either much tenser or more forgiving.

# Semester 2 roadmap

| Feature | Description | Priority |
| --- | --- | --- |
| Cleaning tasks & escape | Complete cleaning tasks on all three floors before unlocking the escape route | High |
| Monster AI & navigation | Improve monster patrol, chase logic, and movement across floors | High |
| Sound & horror atmosphere | Add sound effects, footsteps, breathing, and ambient audio | Medium |
| HUD & UI feedback | Improve on-screen prompts, cleaning progress display, and menus | Medium |
| Polish & extra details | Add extra props, lighting details, and minor fixes | Low |
