# Game Concept

[Game Title] is a first-person survival horror prototype set across three floors. The player completes cleaning tasks on each floor while evading a monster to survive and unlock the escape route.

# Current progress

- [ ] Cleaning tasks on all three floors (planned for Semester 2)
- [ ] Escape route unlock after completing cleaning tasks (planned for Semester 2)
- [ ] Floor monster state, movement/hunting behavior, and catch/survival counter in `res://scripts/floor_monster.gd` (partial: script structure with `chase_speed`, `catches`, `MAX_CATCHES = 3`, `move_and_slide()`, and `_on_player_caught()` is drafted; confirm exact runtime wiring and jumpscare sequence in your project)
- [ ] Sound effects, footsteps, breathing, and ambient audio
- [ ] HUD, on-screen prompts, cleaning progress display, and menus

# Prototype screenshots

![Screenshot 1](screenshot1.png)
*Caption: [First prototype view — replace with what this screenshot actually shows.]*

![Screenshot 2](screenshot2.png)
*Caption: [Second prototype view — replace with what this screenshot actually shows.]*

# How one feature works

- **File path:** `res://scripts/floor_monster.gd`
- **Function / Node:** `floor_monster.gd` / floor monster node
- **Trigger:** Activated during gameplay on a floor when the monster detects, pursues, or catches the player.
- **How it works:** Updates the floor monster's state, movement/hunting behavior, and catch/survival counter in GDScript.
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
