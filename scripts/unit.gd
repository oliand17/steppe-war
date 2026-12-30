class_name Unit
extends Node2D
## Юніт: рухається по сітці, атакує, збирає ресурси, будує.

const TILE := 32

var game: Game
var team := 0
var kind := "worker"
var stats: Dictionary = {}
var hp := 1.0
var max_hp := 1.0
var dead := false
var selected := false
var task := "idle"        # idle, move, amove, attack, gather, build
var path: Array = []
var target: Node = null
var cooldown := 0.0
var scan_timer := 0.0
var repath_timer := 0.0
var carry := 0
var carry_kind := ""
var gather_cell := Vector2i(-1, -1)
var gather_phase := ""    # to_res, harvest, to_drop
var gather_timer := 0.0
var build_target: Building = null
var flash := 0.0
var flash_to := Vector2.ZERO


func setup(g: Game, t: int, k: String) -> void:
	game = g
	team = t
	kind = k
	stats = GameData.UNITS[k]
	max_hp = float(stats["hp"])
	hp = max_hp


func world_cell() -> Vector2i:
	return Vector2i((position / TILE).floor())


# ---------- Накази ----------

func order_move(w: Vector2) -> void:
	task = "move"
	target = null
	_path_to(Vector2i((w / TILE).floor()))


func order_amove(w: Vector2) -> void:
	task = "amove"
	target = null
	_path_to(Vector2i((w / TILE).floor()))


func order_attack(t: Node) -> void:
	task = "attack"
	target = t
	path.clear()
	repath_timer = 0.0


func order_gather(cell: Vector2i) -> void:
	task = "gather"
	gather_cell = cell
	path.clear()
	repath_timer = 0.0
	if carry > 0:
		gather_phase = "to_drop"
	else:
		gather_phase = "to_res"


func order_build(b: Building) -> void:
	task = "build"
	build_target = b
	path.clear()
	repath_timer = 0.0


# ---------- Цикл ----------

func _process(delta: float) -> void:
	if dead:
		return
	cooldown = maxf(0.0, cooldown - delta)
	flash = maxf(0.0, flash - delta)
	match task:
		"idle":
			if kind == "worker":
				_scan(delta, 2.5, false)
			else:
				_scan(delta, float(stats["sight"]), true)
		"move":
			if _step(delta):
				task = "idle"
		"amove":
			if not _scan(delta, float(stats["sight"]), true):
				if _step(delta):
					task = "idle"
		"attack":
			_do_attack(delta)
		"gather":
			_do_gather(delta)
		"build":
			_do_build(delta)
	queue_redraw()


func _scan(delta: float, tiles: float, buildings_too: bool) -> bool:
	scan_timer -= delta
	if scan_timer > 0.0:
		return false
	scan_timer = 0.4
	var found: Node = game.find_enemy_near(self, tiles * TILE, buildings_too)
	if found != null:
		order_attack(found)
		return true
	return false


func _path_to(cell: Vector2i) -> void:
	path = []
	for p in game.find_path(world_cell(), cell):
		path.append(p)


# Рух по шляху. Повертає true, коли шлях пройдено.
func _step(delta: float) -> bool:
	if path.is_empty():
		return true
	var nxt: Vector2 = path[0]
	var to := nxt - position
	var step := float(stats["speed"]) * delta
	if to.length() <= step:
		position = nxt
		path.pop_front()
		return path.is_empty()
	position += to.normalized() * step
	return false


func _do_attack(delta: float) -> void:
	if not game.is_valid_target(target):
		task = "idle"
		target = null
		path.clear()
		return
	var tgt: Node2D = target
	var radius := 10.0
	if tgt is Building:
		radius = (tgt as Building).size * TILE * 0.5
	var dist := position.distance_to(tgt.position) - radius
	if dist <= float(stats["range"]) * TILE:
		path.clear()
		if cooldown <= 0.0:
			cooldown = float(stats["cooldown"])
			_strike(tgt)
	else:
		repath_timer -= delta
		if repath_timer <= 0.0:
			repath_timer = 0.6
			_path_to(Vector2i((tgt.position / TILE).floor()))
		_step(delta)


func _strike(tgt: Node2D) -> void:
	var dmg := float(stats["damage"])
	flash = 0.12
	flash_to = tgt.position - position
	if tgt is Unit:
		(tgt as Unit).take_damage(dmg)
	elif tgt is Building:
		(tgt as Building).take_damage(dmg)


func take_damage(d: float) -> void:
	if dead:
		return
	hp -= d
	if hp <= 0.0:
		dead = true
		game.on_unit_died(self)


func _do_gather(delta: float) -> void:
	match gather_phase:
		"to_res":
			if not game.resource_left.has(gather_cell):
				task = "idle"
				path.clear()
				return
			if _cheb(world_cell(), gather_cell) <= 1:
				path.clear()
				gather_phase = "harvest"
				gather_timer = 2.0
				return
			repath_timer -= delta
			if repath_timer <= 0.0:
				repath_timer = 0.8
				_path_to(gather_cell)
			_step(delta)
		"harvest":
			if not game.resource_left.has(gather_cell):
				task = "idle"
				return
			gather_timer -= delta
			if gather_timer <= 0.0:
				carry_kind = game.resource_kind[gather_cell]
				carry = game.take_resource(gather_cell, 10)
				gather_phase = "to_drop"
				path.clear()
				repath_timer = 0.0
		"to_drop":
			var b := game.dropoff_for(team, position)
			if b == null:
				task = "idle"
				return
			if position.distance_to(b.position) <= b.size * TILE * 0.5 + TILE * 1.5:
				game.add_res(team, carry_kind, carry)
				carry = 0
				path.clear()
				if game.resource_left.has(gather_cell):
					gather_phase = "to_res"
				else:
					task = "idle"
				return
			repath_timer -= delta
			if repath_timer <= 0.0:
				repath_timer = 0.8
				_path_to(Vector2i((b.position / TILE).floor()))
			_step(delta)


func _do_build(delta: float) -> void:
	var b := build_target
	if b == null or not is_instance_valid(b) or b.complete or b.hp <= 0.0:
		task = "idle"
		build_target = null
		path.clear()
		return
	if position.distance_to(b.position) <= b.size * TILE * 0.5 + TILE * 1.5:
		path.clear()
		b.add_progress(delta)
		return
	repath_timer -= delta
	if repath_timer <= 0.0:
		repath_timer = 0.8
		_path_to(Vector2i((b.position / TILE).floor()))
	_step(delta)


func _cheb(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


# ---------- Малювання (без зовнішніх ассетів) ----------

func _draw() -> void:
	var col := GameData.color_of(team)
	var acc := GameData.accent_of(team)
	var r := 9.0 if kind == "cavalry" else 7.0
	if selected:
		draw_arc(Vector2.ZERO, r + 4.0, 0.0, TAU, 20, Color(1, 1, 0.3), 2.0)
	if kind == "cavalry":
		draw_rect(Rect2(-9, -4, 18, 9), col.darkened(0.25))
		draw_circle(Vector2(9, -6), 4.0, col)
	draw_circle(Vector2.ZERO, r, col)
	draw_circle(Vector2.ZERO, r * 0.4, acc)
	match kind:
		"melee":
			draw_line(Vector2(4, 0), Vector2(16, -8), Color(0.55, 0.4, 0.2), 2.0)
		"ranged":
			draw_arc(Vector2(6, 0), 6.0, -1.3, 1.3, 8, Color(0.45, 0.28, 0.1), 2.0)
		"worker":
			draw_line(Vector2(4, 2), Vector2(11, -5), Color(0.4, 0.3, 0.2), 2.0)
	if flash > 0.0:
		draw_line(Vector2.ZERO, flash_to, Color(1, 0.9, 0.4, 0.9), 2.0)
	if carry > 0:
		var cc := Color(1, 0.85, 0.2) if carry_kind == "gold" else Color(0.5, 0.3, 0.1)
		draw_circle(Vector2(0, -r - 3), 2.5, cc)
	var w := 18.0
	draw_rect(Rect2(-w * 0.5, -r - 8, w, 3), Color(0.15, 0.15, 0.15))
	draw_rect(Rect2(-w * 0.5, -r - 8, w * clampf(hp / max_hp, 0.0, 1.0), 3), Color(0.25, 0.9, 0.25))
