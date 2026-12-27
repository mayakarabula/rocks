class_name Landslide
extends Node

var cave: CaveWorld
var tiles: Array[Vector2i] = []
var delay: float = 28.0
var _elapsed: float = 0.0
var _phase: String = "wait"
var _rumble_left: float = 0.0
var _target: Vector2i = Vector2i(-1, -1)


func setup(p_cave: CaveWorld, p_tiles: Array[Vector2i], p_delay: float) -> void:
	cave = p_cave
	tiles = p_tiles
	delay = p_delay
	if not tiles.is_empty():
		_target = tiles[0]


func _process(delta: float) -> void:
	if Game.mission_won or _target.x < 0:
		return
	_elapsed += delta
	match _phase:
		"wait":
			if _elapsed >= delay:
				_phase = "rumble"
				_rumble_left = 3.0
				Game.show_toast("The wall is rumbling — landslide incoming!")
		"rumble":
			_rumble_left -= delta
			cave.rumble_tile(_target, int(_elapsed * 10.0) % 2 == 0)
			if _rumble_left <= 0.0:
				_collapse()
				_phase = "done"


func _collapse() -> void:
	Game.show_toast("Landslide! A tunnel just got blocked.")
	# Collapse the unstable wall and one neighbouring floor if it has been dug.
	cave.collapse_tile(_target)
	var neighbours: Array[Vector2i] = [
		_target + Vector2i(0, 1),
		_target + Vector2i(0, -1),
		_target + Vector2i(1, 0),
		_target + Vector2i(-1, 0),
	]
	for n in neighbours:
		if cave.level.in_bounds(n) and not cave.is_blocked(n):
			cave.collapse_tile(n)
			break
