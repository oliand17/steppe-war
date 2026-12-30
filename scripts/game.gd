class_name Game
extends Node2D
## Головний контролер: карта, ресурси, вибір, керування, перемога/поразка.

const TILE := 32
const MAP_W := 48
const MAP_H := 48
const PLAYER := 0
const NO_CELL := Vector2i(-1, -1)

# Тип клітинки: 0 трава, 1 ліс, 2 вода, 3 золота жила
var rng := RandomNumberGenerator.new()
var terrain: Array = []
var resource_left := {}   # Vector2i -> int
var resource_kind := {}   # Vector2i -> "wood" / "gold"
var occupied := {}        # Vector2i -> Building
var astar := AStarGrid2D.new()
var units: Array = []
var buildings: Array = []
var res := {}             # team -> {"wood", "food", "gold"}
var ais := {}             # team -> AIPlayer
var selected_units: Array = []
var selected_building: Building = null
var build_key := ""
var box_mode := false
var box_active := false
var box_start := Vector2.ZERO
var box_end := Vector2.ZERO
var game_over := false
var camera: Camera2D
var hud: HUD
var units_root: Node2D
var buildings_root: Node2D
var touches := {}
var pinch_dist := 0.0
var press_active := false
var press_pos := Vector2.ZERO
var dragging := false
var end_timer := 0.0


func _ready() -> void:
	rng.randomize()
	units_root = Node2D.new()
	add_child(units_root)
	buildings_root = Node2D.new()
	add_child(buildings_root)

	_generate_map()
	astar.region = Rect2i(0, 0, MAP_W, MAP_H)
	astar.cell_size = Vector2(TILE, TILE)
	astar.offset = Vector2(TILE * 0.5, TILE * 0.5)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in MAP_H:
		for x in MAP_W:
			if terrain[y][x] != 0:
				astar.set_point_solid(Vector2i(x, y), true)

	for t in 3:
		res[t] = {"wood": 200, "food": 150, "gold": 60}
		var hall := create_building(t, "townhall", GameData.BASE_ORIGINS[t], true)
		for i in 3:
			spawn_unit(t, "worker", hall)

	camera = Camera2D.new()
	camera.zoom = Vector2(0.85, 0.85)
	add_child(camera)
	camera.position = _base_center(PLAYER)
	camera.make_current()

	ais[1] = AIPlayer.new(self, 1)
	ais[2] = AIPlayer.new(self, 2)

	hud = HUD.new()
	add_child(hud)
	hud.setup(self)
	hud.show_message("Захисти Ратушу і розгроми орків та росіян!", 6.0)
	queue_redraw()


func _base_center(team: int) -> Vector2:
	return (Vector2(GameData.BASE_ORIGINS[team]) + Vector2(1.5, 1.5)) * TILE


func _process(delta: float) -> void:
	if game_over:
		return
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if dir != Vector2.ZERO:
		camera.position += dir * 600.0 * delta / camera.zoom.x
	for t in ais.keys():
		ais[t].update(delta)
	end_timer -= delta
	if end_timer <= 0.0:
		end_timer = 0.5
		_check_end()
	hud.refresh(delta)


func _check_end() -> void:
	if not team_alive(PLAYER):
		_end(false)
	elif not team_alive(1) and not team_alive(2):
		_end(true)


func _end(won: bool) -> void:
	game_over = true
	hud.show_end("Перемога! Ворогів більше немає." if won else "Поразка. Вашу Ратушу знищено.")


func restart() -> void:
	get_tree().reload_current_scene()


# ---------- Карта ----------

func _generate_map() -> void:
	terrain = []
	for y in MAP_H:
		var row: Array = []
		for x in MAP_W:
			row.append(0)
		terrain.append(row)
	for i in 22:
		var c := Vector2i(rng.randi_range(2, MAP_W - 3), rng.randi_range(2, MAP_H - 3))
		_blob(c, rng.randi_range(2, 3), 1, 6)
	for i in 3:
		var c := Vector2i(rng.randi_range(4, MAP_W - 5), rng.randi_range(4, MAP_H - 5))
		_blob(c, 2, 2, 6)
	for t in 3:
		var o: Vector2i = GameData.BASE_ORIGINS[t]
		var mine := o + Vector2i(5, 1) if o.x < MAP_W / 2 else o + Vector2i(-3, 1)
		_set_terrain(mine, 3)
	for i in 2:
		var c := Vector2i(rng.randi_range(4, MAP_W - 5), rng.randi_range(4, MAP_H - 5))
		if not _near_base(c, 6):
			_set_terrain(c, 3)


func _blob(c: Vector2i, r: int, v: int, avoid: int) -> void:
	for y in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var p := Vector2i(x, y)
			if not _in_bounds(p) or _near_base(p, avoid):
				continue
			if Vector2(p).distance_to(Vector2(c)) <= r and rng.randf() < 0.85:
				_set_terrain(p, v)


func _set_terrain(p: Vector2i, v: int) -> void:
	terrain[p.y][p.x] = v
	if v == 1:
		resource_left[p] = 120
		resource_kind[p] = "wood"
	elif v == 3:
		resource_left[p] = 700
		resource_kind[p] = "gold"


func _near_base(p: Vector2i, r: int) -> bool:
	for t in 3:
		var o: Vector2i = GameData.BASE_ORIGINS[t] + Vector2i(1, 1)
		if absi(p.x - o.x) <= r and absi(p.y - o.y) <= r:
			return true
	return false


func _in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < MAP_W and c.y < MAP_H


func _draw() -> void:
	for y in MAP_H:
		for x in MAP_W:
			var t: int = terrain[y][x]
			var r := Rect2(x * TILE, y * TILE, TILE, TILE)
			var shade: float = 0.92 + 0.08 * float((x * 7 + y * 13) % 5) / 4.0
			if t == 2:
				draw_rect(r, Color(0.18, 0.42, 0.7))
				draw_line(r.position + Vector2(6, 12), r.position + Vector2(20, 12), Color(0.5, 0.75, 0.95, 0.6), 2.0)
			else:
				draw_rect(r, Color(0.5 * shade, 0.62 * shade, 0.3 * shade))
			var center := r.position + Vector2(TILE * 0.5, TILE * 0.5)
			if t == 1:
				draw_circle(center + Vector2(0, 3), TILE * 0.42, Color(0.1, 0.28, 0.1))
				draw_circle(center + Vector2(-4, -2), TILE * 0.3, Color(0.16, 0.4, 0.14))
			elif t == 3:
				draw_rect(r.grow(-5), Color(0.5, 0.5, 0.52))
				draw_circle(center, 5.0, Color(1.0, 0.82, 0.2))
	draw_rect(Rect2(0, 0, MAP_W * TILE, MAP_H * TILE), Color(0, 0, 0, 0.6), false, 3.0)


# ---------- Пошук шляху і запити ----------

func find_path(from: Vector2i, to: Vector2i) -> PackedVector2Array:
	if not _in_bounds(from) or not _in_bounds(to):
		return PackedVector2Array()
	var to_solid := astar.is_point_solid(to)
	if to_solid:
		astar.set_point_solid(to, false)
	var p := astar.get_point_path(from, to, true)
	if to_solid:
		astar.set_point_solid(to, true)
	return p


func take_resource(cell: Vector2i, amount: int) -> int:
	var left: int = resource_left[cell]
	var got := mini(left, amount)
	left -= got
	if left <= 0:
		_deplete(cell)
	else:
		resource_left[cell] = left
	return got


func _deplete(cell: Vector2i) -> void:
	resource_left.erase(cell)
	resource_kind.erase(cell)
	terrain[cell.y][cell.x] = 0
	astar.set_point_solid(cell, false)
	queue_redraw()


func nearest_resource(kind: String, pos: Vector2) -> Vector2i:
	var best := NO_CELL
	var best_d := INF
	for c in resource_kind.keys():
		if resource_kind[c] != kind:
			continue
		var d: float = (Vector2(c) * TILE + Vector2(TILE, TILE) * 0.5).distance_to(pos)
		if d < best_d:
			best_d = d
			best = c
	return best


func dropoff_for(team: int, pos: Vector2) -> Building:
	var best: Building = null
	var best_d := INF
	for b in buildings:
		if b.team != team or b.key != "townhall" or not b.complete:
			continue
		var d: float = b.position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = b
	return best


func find_enemy_near(u: Unit, radius: float, include_buildings: bool) -> Node:
	var best: Node = null
	var best_d := radius
	for o in units:
		if o.team == u.team or o.dead:
			continue
		var d: float = o.position.distance_to(u.position)
		if d < best_d:
			best_d = d
			best = o
	if include_buildings:
		for b in buildings:
			if b.team == u.team:
				continue
			var d2: float = b.position.distance_to(u.position) - b.size * TILE * 0.5
			if d2 < best_d:
				best_d = d2
				best = b
	return best


func nearest_enemy_building(team: int, pos: Vector2) -> Building:
	var best: Building = null
	var best_d := INF
	for b in buildings:
		if b.team == team:
			continue
		var d: float = b.position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = b
	return best


func is_valid_target(t) -> bool:
	if t == null or not is_instance_valid(t):
		return false
	if t is Unit:
		return not (t as Unit).dead
	if t is Building:
		return (t as Building).hp > 0.0
	return false


func find_building(team: int, key: String) -> Building:
	for b in buildings:
		if b.team == team and b.key == key:
			return b
	return null


func buildings_of(team: int, key: String) -> Array:
	var out: Array = []
	for b in buildings:
		if b.team == team and b.key == key:
			out.append(b)
	return out


func count_buildings(team: int, key: String) -> int:
	return buildings_of(team, key).size()


func units_of(team: int, kind: String) -> Array:
	var out: Array = []
	for u in units:
		if u.team == team and u.kind == kind and not u.dead:
			out.append(u)
	return out


func army_of(team: int) -> Array:
	var out: Array = []
	for u in units:
		if u.team == team and u.kind != "worker" and not u.dead:
			out.append(u)
	return out


func nearest_worker(team: int, pos: Vector2, idle_only := false) -> Unit:
	var best: Unit = null
	var best_d := INF
	for u in units:
		if u.team != team or u.kind != "worker" or u.dead:
			continue
		if idle_only and u.task != "idle":
			continue
		var d: float = u.position.distance_to(pos)
		if d < best_d:
			best_d = d
			best = u
	return best


func building_at(c: Vector2i) -> Building:
	return occupied.get(c, null)


func team_alive(team: int) -> bool:
	return find_building(team, "townhall") != null


func _unit_on_cell(c: Vector2i) -> bool:
	for u in units:
		if u.world_cell() == c:
			return true
	return false


# ---------- Ресурси ----------

func res_of(team: int, kind: String) -> int:
	return int(res[team][kind])


func add_res(team: int, kind: String, amount: int) -> void:
	res[team][kind] = int(res[team][kind]) + amount


func can_afford(team: int, cost: Dictionary) -> bool:
	for k in cost.keys():
		if res_of(team, k) < int(cost[k]):
			return false
	return true


func pay(team: int, cost: Dictionary) -> void:
	for k in cost.keys():
		res[team][k] = res_of(team, k) - int(cost[k])


# ---------- Юніти і будівлі ----------

func create_building(team: int, key: String, origin: Vector2i, done: bool) -> Building:
	var b := Building.new()
	b.setup(self, team, key, origin, done)
	buildings_root.add_child(b)
	buildings.append(b)
	for c in b.footprint():
		occupied[c] = b
		astar.set_point_solid(c, true)
	return b


func on_building_destroyed(b: Building) -> void:
	for c in b.footprint():
		occupied.erase(c)
		astar.set_point_solid(c, false)
	buildings.erase(b)
	if selected_building == b:
		selected_building = null
	b.queue_free()


func spawn_unit(team: int, kind: String, b: Building) -> Unit:
	var cell := _free_cell_near(b)
	var u := Unit.new()
	u.setup(self, team, kind)
	units_root.add_child(u)
	u.position = (Vector2(cell) + Vector2(0.5, 0.5)) * TILE
	units.append(u)
	return u


func _free_cell_near(b: Building) -> Vector2i:
	for r in range(0, 6):
		for y in range(b.origin.y - 1 - r, b.origin.y + b.size + 1 + r):
			for x in range(b.origin.x - 1 - r, b.origin.x + b.size + 1 + r):
				var c := Vector2i(x, y)
				if not _in_bounds(c) or astar.is_point_solid(c) or occupied.has(c):
					continue
				if _unit_on_cell(c):
					continue
				return c
	return b.origin


func on_unit_died(u: Unit) -> void:
	units.erase(u)
	selected_units.erase(u)
	u.queue_free()


func try_train(b: Building, kind: String) -> bool:
	if b == null or not b.complete or not b.can_train(kind):
		return false
	if b.queue.size() >= 5:
		return false
	var cost: Dictionary = GameData.UNITS[kind]["cost"]
	if not can_afford(b.team, cost):
		return false
	pay(b.team, cost)
	b.enqueue(kind)
	return true


func check_place(team: int, key: String, origin: Vector2i) -> String:
	var size: int = int(GameData.BUILDINGS[key]["size"])
	for y in size:
		for x in size:
			var c := origin + Vector2i(x, y)
			if not _in_bounds(c):
				return "Тут не можна будувати"
			if terrain[c.y][c.x] != 0 or occupied.has(c):
				return "Місце зайняте"
			if _unit_on_cell(c):
				return "Місце зайняте юнітом"
	var hall := find_building(team, "townhall")
	if hall != null:
		var center := Vector2(origin) + Vector2(size, size) * 0.5
		if center.distance_to(Vector2(hall.origin) + Vector2(1.5, 1.5)) > 10.0:
			return "Занадто далеко від Ратуші"
	if not can_afford(team, GameData.BUILDINGS[key]["cost"]):
		return "Недостатньо ресурсів"
	return ""


func find_spot(team: int, key: String) -> Vector2i:
	var hall := find_building(team, "townhall")
	if hall == null:
		return NO_CELL
	for r in range(3, 10):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var o := hall.origin + Vector2i(dx, dy)
				if check_place(team, key, o) == "":
					return o
	return NO_CELL


func _build(team: int, key: String, origin: Vector2i) -> Building:
	pay(team, GameData.BUILDINGS[key]["cost"])
	return create_building(team, key, origin, false)


## Викликається AI: знаходить місце і відправляє найближчого робітника.
func ai_build(team: int, key: String) -> bool:
	var origin := find_spot(team, key)
	if origin == NO_CELL:
		return false
	var hall := find_building(team, "townhall")
	var builder := nearest_worker(team, hall.position, true)
	if builder == null:
		builder = nearest_worker(team, hall.position)
	if builder == null:
		return false
	var b := _build(team, key, origin)
	builder.order_build(b)
	return true


# ---------- Керування гравцем ----------

func _unhandled_input(event: InputEvent) -> void:
	if game_over:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			touches[st.index] = st.position
		else:
			touches.erase(st.index)
		if touches.size() >= 2:
			press_active = false
			box_active = false
			hud.set_box(Vector2.ZERO, Vector2.ZERO, false)
			pinch_dist = _touch_gap()
		return
	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		touches[sd.index] = sd.position
		if touches.size() >= 2:
			var d := _touch_gap()
			if pinch_dist > 0.0 and d > 0.0:
				_zoom(d / pinch_dist)
			pinch_dist = d
			camera.position -= sd.relative / camera.zoom
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(1.1)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(0.9)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			if build_key != "":
				cancel_build()
			else:
				_command(screen_to_world(mb.position))
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if touches.size() >= 2:
					return
				press_active = true
				press_pos = mb.position
				dragging = false
				box_active = false
				return
			if not press_active:
				return
			press_active = false
			if box_active:
				_finish_box()
			elif not dragging:
				_tap(screen_to_world(mb.position))
			dragging = false
			box_active = false
			hud.set_box(Vector2.ZERO, Vector2.ZERO, false)
			return
	if event is InputEventMouseMotion and press_active:
		var mm := event as InputEventMouseMotion
		if touches.size() >= 2:
			return
		if not dragging and press_pos.distance_to(mm.position) > 14.0:
			dragging = true
		if not dragging:
			return
		if box_mode:
			box_active = true
			box_start = press_pos
			box_end = mm.position
			hud.set_box(box_start, box_end, true)
		else:
			camera.position -= mm.relative / camera.zoom


func _touch_gap() -> float:
	var keys := touches.keys()
	if keys.size() < 2:
		return 0.0
	return touches[keys[0]].distance_to(touches[keys[1]])


func _zoom(f: float) -> void:
	camera.zoom = (camera.zoom * f).clamp(Vector2(0.4, 0.4), Vector2(2.0, 2.0))


func screen_to_world(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * p


func world_to_cell(w: Vector2) -> Vector2i:
	return Vector2i((w / TILE).floor())


func _tap(w: Vector2) -> void:
	if build_key != "":
		_place_player_building(build_key, world_to_cell(w))
		return
	var own := _unit_near(w, true)
	if own != null:
		_select_units([own])
		return
	var b := building_at(world_to_cell(w))
	if b != null and b.team == PLAYER:
		_select_building(b)
		return
	if not selected_units.is_empty():
		_command(w)
	else:
		_clear_selection()


func _command(w: Vector2) -> void:
	_prune_selection()
	if selected_units.is_empty():
		return
	var cell := world_to_cell(w)
	var enemy: Node = _unit_near(w, false)
	if enemy == null:
		var eb := building_at(cell)
		if eb != null and eb.team != PLAYER:
			enemy = eb
	if enemy != null:
		for u in selected_units:
			u.order_attack(enemy)
		return
	if resource_kind.has(cell):
		for u in selected_units:
			if u.kind == "worker":
				u.order_gather(cell)
			else:
				u.order_move(w)
		return
	var i := 0
	for u in selected_units:
		var off := Vector2((i % 4) - 1.5, floorf(i / 4.0) - 1.0) * 24.0
		u.order_move(w + off)
		i += 1


func _unit_near(w: Vector2, own: bool) -> Unit:
	var best: Unit = null
	var best_d := TILE * 0.8
	for u in units:
		if (u.team == PLAYER) != own or u.dead:
			continue
		var d: float = u.position.distance_to(w)
		if d < best_d:
			best_d = d
			best = u
	return best


func _finish_box() -> void:
	var a := screen_to_world(box_start)
	var b := screen_to_world(box_end)
	var r := Rect2(a, b - a).abs()
	var list: Array = []
	for u in units:
		if u.team == PLAYER and not u.dead and r.has_point(u.position):
			list.append(u)
	if list.is_empty():
		_clear_selection()
	else:
		_select_units(list)


func _select_units(list: Array) -> void:
	_clear_selection()
	selected_units = list
	for u in list:
		u.selected = true


func _select_building(b: Building) -> void:
	_clear_selection()
	selected_building = b
	b.selected = true


func _clear_selection() -> void:
	for u in selected_units:
		if is_instance_valid(u):
			u.selected = false
	selected_units = []
	if selected_building != null and is_instance_valid(selected_building):
		selected_building.selected = false
	selected_building = null


func _prune_selection() -> void:
	var keep: Array = []
	for u in selected_units:
		if is_instance_valid(u) and not u.dead:
			keep.append(u)
	selected_units = keep


func selection_key() -> String:
	if selected_building != null and is_instance_valid(selected_building):
		return "b%d" % selected_building.get_instance_id()
	return "u%d" % selected_units.size()


func train_selected(kind: String) -> void:
	if selected_building == null:
		return
	if not try_train(selected_building, kind):
		hud.show_message("Не вистачає ресурсів або черга повна", 2.0)


func start_build(key: String) -> void:
	build_key = key
	selected_building = null
	hud.show_message("Тапніть на землю, щоб поставити: %s (ПКМ — скасувати)" % GameData.BUILDINGS[key]["name"], 4.0)


func cancel_build() -> void:
	build_key = ""
	hud.show_message("Будівництво скасовано", 1.5)


func toggle_box_mode() -> void:
	box_mode = not box_mode


func _place_player_building(key: String, cell: Vector2i) -> void:
	var size: int = int(GameData.BUILDINGS[key]["size"])
	var origin := cell - Vector2i(size / 2, size / 2)
	var err := check_place(PLAYER, key, origin)
	if err != "":
		hud.show_message(err, 2.0)
		return
	var builder := nearest_worker(PLAYER, Vector2(cell) * TILE)
	if builder == null:
		hud.show_message("Немає селянина для будівництва", 2.5)
		return
	var b := _build(PLAYER, key, origin)
	builder.order_build(b)
	build_key = ""
	hud.show_message("Будівництво розпочато", 2.0)
