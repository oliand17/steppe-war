class_name Building
extends Node2D
## Будівля: займає клітинки, будується робітниками, може тренувати юнітів.

const TILE := 32

var game: Game
var team := 0
var key := "townhall"
var stats: Dictionary = {}
var size := 3
var origin := Vector2i.ZERO
var hp := 1.0
var max_hp := 1.0
var complete := true
var progress := 0.0
var queue: Array = []      # [{ "kind": String, "left": float }]
var farm_timer := 0.0
var selected := false


func setup(g: Game, t: int, k: String, o: Vector2i, done: bool) -> void:
	game = g
	team = t
	key = k
	origin = o
	stats = GameData.BUILDINGS[k]
	size = int(stats["size"])
	max_hp = float(stats["hp"])
	hp = max_hp
	complete = done
	progress = 1.0 if done else 0.0
	position = (Vector2(o) + Vector2(size, size) * 0.5) * TILE


func footprint() -> Array:
	var out: Array = []
	for y in size:
		for x in size:
			out.append(origin + Vector2i(x, y))
	return out


func add_progress(dt: float) -> void:
	if complete:
		return
	progress += dt / maxf(0.01, float(stats["build_time"]))
	if progress >= 1.0:
		progress = 1.0
		complete = true


func can_train(kind: String) -> bool:
	return kind in stats["trains"]


func enqueue(kind: String) -> void:
	queue.append({"kind": kind, "left": float(GameData.UNITS[kind]["time"])})


func take_damage(d: float) -> void:
	if hp <= 0.0:
		return
	hp -= d
	if hp <= 0.0:
		game.on_building_destroyed(self)


func _process(delta: float) -> void:
	if complete:
		if key == "farm":
			farm_timer += delta
			if farm_timer >= 4.0:
				farm_timer -= 4.0
				game.add_res(team, "food", 8)
		if not queue.is_empty():
			var item: Dictionary = queue[0]
			item["left"] = float(item["left"]) - delta
			if float(item["left"]) <= 0.0:
				queue.pop_front()
				game.spawn_unit(team, item["kind"], self)
	queue_redraw()


func _draw() -> void:
	var s := size * TILE
	var rect := Rect2(-s * 0.5, -s * 0.5, s, s)
	var col := GameData.color_of(team)
	var acc := GameData.accent_of(team)
	var a := 1.0 if complete else 0.45
	draw_rect(rect.grow(-3), Color(col.r, col.g, col.b, a))
	match key:
		"townhall":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-s * 0.4, -s * 0.05), Vector2(0, -s * 0.4), Vector2(s * 0.4, -s * 0.05)]), acc)
			draw_rect(Rect2(-s * 0.12, s * 0.05, s * 0.24, s * 0.35), Color(0.35, 0.25, 0.15))
		"barracks":
			draw_rect(Rect2(-s * 0.3, -s * 0.3, s * 0.6, s * 0.6), acc.darkened(0.2))
			draw_line(Vector2(0, -s * 0.3), Vector2(0, -s * 0.5), Color(0.9, 0.9, 0.9), 2.0)
		"farm":
			for i in 3:
				var yy := -s * 0.2 + i * s * 0.2
				draw_line(Vector2(-s * 0.4, yy), Vector2(s * 0.4, yy), acc, 3.0)
	if selected:
		draw_rect(rect, Color(1, 1, 0.3), false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(-s * 0.5, -s * 0.5 - 6), str(stats["name"]),
		HORIZONTAL_ALIGNMENT_LEFT, s, 13, Color.WHITE)
	if not complete:
		draw_rect(Rect2(-s * 0.5, s * 0.5 + 4, s * progress, 4), Color(0.95, 0.8, 0.2))
	draw_rect(Rect2(-s * 0.5, s * 0.5 + 10, s, 3), Color(0.15, 0.15, 0.15))
	draw_rect(Rect2(-s * 0.5, s * 0.5 + 10, s * clampf(hp / max_hp, 0.0, 1.0), 3), Color(0.25, 0.9, 0.25))
	if not queue.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(-s * 0.5, s * 0.5 + 26), "Черга: %d" % queue.size(),
			HORIZONTAL_ALIGNMENT_LEFT, s, 12, Color.WHITE)
