class_name NavGrid
extends Node2D

@export var ground_layer: TileMapLayer
@export var obstacle_layers: Array[TileMapLayer] = []

var astar := AStarGrid2D.new()


func _ready() -> void:
	add_to_group("nav_grid")
	rebuild()


# Call this again if you add or remove tiles at runtime
func rebuild() -> void:
	var rect := ground_layer.get_used_rect()
	astar.region = rect
	astar.cell_size = Vector2(ground_layer.tile_set.tile_size)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()

	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, y)
			astar.set_point_solid(c, not is_walkable(c))


# Walkable = ground tile exists AND no obstacle layer has a tile there
func is_walkable(cell: Vector2i) -> bool:
	if ground_layer.get_cell_source_id(cell) == -1:
		return false
	for layer in obstacle_layers:
		if layer.get_cell_source_id(cell) != -1:
			return false
	return true


func world_to_cell(p: Vector2) -> Vector2i:
	return ground_layer.local_to_map(ground_layer.to_local(p))


func cell_to_world(c: Vector2i) -> Vector2:
	return ground_layer.to_global(ground_layer.map_to_local(c))


func is_walkable_world(p: Vector2) -> bool:
	var c := world_to_cell(p)
	return astar.is_in_boundsv(c) and not astar.is_point_solid(c)


# Markers (bed, table...) often sit on solid tiles, so find the closest free cell
func _nearest_walkable(c: Vector2i, max_radius := 6) -> Vector2i:
	if astar.is_in_boundsv(c) and not astar.is_point_solid(c):
		return c
	for r in range(1, max_radius + 1):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if astar.is_in_boundsv(n) and not astar.is_point_solid(n):
					return n
	return Vector2i(-99999, -99999)


# Returns world positions to walk through. Empty array = no route.
func get_path_global(from: Vector2, to: Vector2) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var a := _nearest_walkable(world_to_cell(from))
	if a.x == -99999:
		return result
	var b := _nearest_reachable(a, world_to_cell(to))
	if b.x == -99999:
		return result
	for cell in astar.get_id_path(a, b):
		result.append(cell_to_world(cell))
	return result
func debug_path(from: Vector2, to: Vector2) -> String:
	var ca := world_to_cell(from)
	var cb := world_to_cell(to)
	var a := _nearest_walkable(ca)
	var b := _nearest_walkable(cb)

	var total := 0
	var free := 0
	for x in range(astar.region.position.x, astar.region.end.x):
		for y in range(astar.region.position.y, astar.region.end.y):
			total += 1
			if not astar.is_point_solid(Vector2i(x, y)):
				free += 1

	var reachable := false
	if a.x != -99999 and b.x != -99999:
		reachable = not astar.get_id_path(a, b).is_empty()

	return "region=%s free=%d/%d | NPC cell=%s in_bounds=%s solid=%s -> using %s | target cell=%s in_bounds=%s solid=%s -> using %s | reachable=%s | obstacle_layers=%d" % [
		astar.region, free, total,
		ca, astar.is_in_boundsv(ca), astar.is_in_boundsv(ca) and astar.is_point_solid(ca), a,
		cb, astar.is_in_boundsv(cb), astar.is_in_boundsv(cb) and astar.is_point_solid(cb), b,
		reachable, obstacle_layers.size()
	]
# Free cell near the target that has a real route from the start cell
func _nearest_reachable(start: Vector2i, target: Vector2i, max_radius := 8) -> Vector2i:
	var candidates: Array[Vector2i] = []
	for dx in range(-max_radius, max_radius + 1):
		for dy in range(-max_radius, max_radius + 1):
			var c := target + Vector2i(dx, dy)
			if astar.is_in_boundsv(c) and not astar.is_point_solid(c):
				candidates.append(c)

	candidates.sort_custom(func(a, b):
		return (a - target).length_squared() < (b - target).length_squared())

	for c in candidates:
		if not astar.get_id_path(start, c).is_empty():
			return c
	return Vector2i(-99999, -99999)
var show_debug := true

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F4:
		show_debug = not show_debug
		queue_redraw()


func _draw() -> void:
	if not show_debug or astar.region.size == Vector2i.ZERO:
		return
	var size := astar.cell_size
	for x in range(astar.region.position.x, astar.region.end.x):
		for y in range(astar.region.position.y, astar.region.end.y):
			var c := Vector2i(x, y)
			var col := Color(1, 0, 0, 0.35) if astar.is_point_solid(c) else Color(0, 1, 0, 0.2)
			var top_left := to_local(cell_to_world(c)) - size * 0.5
			draw_rect(Rect2(top_left, size), col)
