class_name AIPlayer
extends RefCounted
## Простий ШІ: тренує робітників і армію, будує ферми та казарми, атакує.

var game: Game
var team := 0
var think := 0.0
var attack_cd := 0.0


func _init(g: Game, t: int) -> void:
	game = g
	team = t
	think = randf()


func update(delta: float) -> void:
	think -= delta
	attack_cd -= delta
	if think > 0.0:
		return
	think = 1.5
	if not game.team_alive(team):
		return

	var hall: Building = game.find_building(team, "townhall")
	var workers: Array = game.units_of(team, "worker")
	var army: Array = game.army_of(team)

	# Робітники
	var farms_now := game.count_buildings(team, "farm")
	if workers.size() < 8 and (workers.size() < 5 or game.res_of(team, "food") >= 150):
		game.try_train(hall, "worker")

	# Будівлі
	var farms := game.count_buildings(team, "farm")
	var barracks := game.count_buildings(team, "barracks")
	var wood := game.res_of(team, "wood")
	if farms < 2 and wood >= 60:
		game.ai_build(team, "farm")
	elif barracks < 1:
		# Відкладаємо дерево на першу казарму
		if wood >= 150:
			game.ai_build(team, "barracks")
	elif farms < 8 and game.res_of(team, "food") < 120 and wood >= 60:
		game.ai_build(team, "farm")
	elif barracks < 3 and barracks <= army.size() / 8 and wood >= 150:
		game.ai_build(team, "barracks")

	# Армія
	var kinds := ["melee", "ranged", "cavalry"]
	for b in game.buildings_of(team, "barracks"):
		if b.complete and b.queue.size() < 2:
			game.try_train(b, kinds[randi() % kinds.size()])

	# Збір ресурсів: на золото не більше трьох робітників, решта на дерево
	var gold_miners := 0
	for u in workers:
		if u.task == "gather" and game.resource_kind.get(u.gather_cell, "") == "gold":
			gold_miners += 1
	for w in workers:
		if w.task != "idle":
			continue
		var want := "gold" if gold_miners < 1 and game.res_of(team, "gold") < 150 else "wood"
		if want == "gold":
			gold_miners += 1
		var cell: Vector2i = game.nearest_resource(want, w.position)
		if cell == Game.NO_CELL:
			var other := "wood" if want == "gold" else "gold"
			cell = game.nearest_resource(other, w.position)
		if cell != Game.NO_CELL:
			w.order_gather(cell)

	# Атака великою армією
	if army.size() >= 6 and attack_cd <= 0.0:
		attack_cd = 25.0
		var from := hall.position if hall != null else Vector2.ZERO
		var tgt: Building = game.nearest_enemy_building(team, from)
		if tgt != null:
			for u in army:
				u.order_amove(tgt.position)
