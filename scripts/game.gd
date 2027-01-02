extends Node

## Global mission state for the Rocks vertical slice.

signal resources_changed
signal mission_complete
signal mission_continued
signal priorities_changed
signal selection_changed
signal toast(text: String)

const PRIORITY_LABELS := {
	"dig": "Dig walls",
	"collect_ore": "Collect ore",
	"collect_crystal": "Collect crystals",
	"build": "Build structures",
}

var ore: int = 0
var crystals: int = 0
var win_crystals: int = 5
var mission_won: bool = false
## After the quota, the crew can keep working in the same cave.
var continued: bool = false
var level_name: String = "First Pocket"
## Seed for the generated cave. 0 means the next launch picks one.
var cave_seed: int = 0

## Highest priority first. Idle miners consult this list.
var priorities: Array[String] = ["dig", "collect_crystal", "build", "collect_ore"]

var selected_count: int = 0


func reset_for_level(p_win_crystals: int, p_level_name: String) -> void:
	ore = 0
	crystals = 0
	win_crystals = p_win_crystals
	mission_won = false
	continued = false
	level_name = p_level_name
	priorities = ["dig", "collect_crystal", "build", "collect_ore"]
	selected_count = 0
	resources_changed.emit()
	priorities_changed.emit()
	selection_changed.emit()


func add_ore(amount: int = 1) -> void:
	ore += amount
	resources_changed.emit()


func spend_ore(amount: int) -> bool:
	if amount <= 0:
		return true
	if ore < amount:
		return false
	ore -= amount
	resources_changed.emit()
	return true


func add_crystal(amount: int = 1) -> void:
	crystals += amount
	resources_changed.emit()
	if crystals >= win_crystals and not mission_won:
		mission_won = true
		mission_complete.emit()


## True while the win panel is up and the cave is frozen.
func mission_locked() -> bool:
	return mission_won and not continued


func continue_playing() -> void:
	if not mission_won or continued:
		return
	continued = true
	mission_continued.emit()


func move_priority(index: int, direction: int) -> void:
	var target := index + direction
	if index < 0 or index >= priorities.size():
		return
	if target < 0 or target >= priorities.size():
		return
	var tmp := priorities[index]
	priorities[index] = priorities[target]
	priorities[target] = tmp
	priorities_changed.emit()


func priority_rank(kind: String) -> int:
	var idx := priorities.find(kind)
	return idx if idx >= 0 else 99


func set_selected_count(count: int) -> void:
	selected_count = count
	selection_changed.emit()


func show_toast(text: String) -> void:
	toast.emit(text)
