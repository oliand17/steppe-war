class_name HUD
extends CanvasLayer
## Інтерфейс: ресурси, повідомлення, панель вибору, кнопки будівництва і тренування.

const BTN := Vector2(150, 56)

var game: Game
var res_label: Label
var msg_label: Label
var info_label: Label
var train_row: HBoxContainer
var build_row: HBoxContainer
var box_button: Button
var overlay: Control
var end_panel: PanelContainer
var end_label: Label
var msg_time := 0.0
var box_rect := Rect2()
var box_visible := false
var sel_key := ""


func setup(g: Game) -> void:
	game = g

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_on_overlay_draw)
	root.add_child(overlay)

	var top := VBoxContainer.new()
	top.position = Vector2(12, 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	res_label = Label.new()
	res_label.add_theme_font_size_override("font_size", 22)
	top.add_child(res_label)
	msg_label = Label.new()
	msg_label.add_theme_font_size_override("font_size", 20)
	top.add_child(msg_label)

	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -200.0
	root.add_child(bottom)
	var v := VBoxContainer.new()
	bottom.add_child(v)
	info_label = Label.new()
	info_label.add_theme_font_size_override("font_size", 18)
	v.add_child(info_label)
	train_row = HBoxContainer.new()
	v.add_child(train_row)
	build_row = HBoxContainer.new()
	v.add_child(build_row)

	build_row.add_child(_button("Ферма (60 дер.)", game.start_build.bind("farm")))
	build_row.add_child(_button("Казарма (150 дер.)", game.start_build.bind("barracks")))
	build_row.add_child(_button("Скасувати", game.cancel_build))
	box_button = _button("Рамка: ВИМК", game.toggle_box_mode)
	build_row.add_child(box_button)

	end_panel = PanelContainer.new()
	end_panel.visible = false
	root.add_child(end_panel)
	var ev := VBoxContainer.new()
	end_panel.add_child(ev)
	end_label = Label.new()
	end_label.add_theme_font_size_override("font_size", 30)
	ev.add_child(end_label)
	ev.add_child(_button("Грати знову", game.restart))


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = BTN
	b.pressed.connect(cb)
	return b


func refresh(delta: float) -> void:
	var r: Dictionary = game.res[Game.PLAYER]
	res_label.text = "Дерево: %d    Їжа: %d    Золото: %d" % [int(r["wood"]), int(r["food"]), int(r["gold"])]
	if msg_time > 0.0:
		msg_time -= delta
		if msg_time <= 0.0:
			msg_label.text = ""
	box_button.text = "Рамка: УВІМК" if game.box_mode else "Рамка: ВИМК"
	var key := game.selection_key()
	if key != sel_key:
		sel_key = key
		_rebuild_selection()
	if game.game_over:
		end_panel.position = get_viewport().get_visible_rect().size * 0.5 - Vector2(180, 60)


func _rebuild_selection() -> void:
	for c in train_row.get_children():
		c.queue_free()
	var b: Building = game.selected_building
	if b != null and is_instance_valid(b):
		info_label.text = "%s: міцність %d/%d, черга: %d" % [
			str(b.stats["name"]), int(b.hp), int(b.max_hp), b.queue.size()]
		if b.complete:
			for kind in b.stats["trains"]:
				var cost: Dictionary = GameData.UNITS[kind]["cost"]
				var label := "%s (%s)" % [GameData.unit_name(b.team, kind), GameData.cost_text(cost)]
				train_row.add_child(_button(label, game.train_selected.bind(kind)))
		return
	var n := game.selected_units.size()
	if n > 0:
		info_label.text = "Вибрано юнітів: %d. Тап по ворогу — атака, по ресурсу — збір, по землі — рух." % n
	else:
		info_label.text = "Тап по юніту або будівлі — вибрати. Тягніть пальцем по карті, щоб рухати камеру. Два пальці — масштаб."


func show_message(text: String, secs: float) -> void:
	msg_label.text = text
	msg_time = secs


func show_end(text: String) -> void:
	end_label.text = text
	end_panel.visible = true
	end_panel.position = get_viewport().get_visible_rect().size * 0.5 - Vector2(180, 60)


func set_box(a: Vector2, b: Vector2, on: bool) -> void:
	box_rect = Rect2(a, b - a).abs()
	box_visible = on
	overlay.queue_redraw()


func _on_overlay_draw() -> void:
	if box_visible:
		overlay.draw_rect(box_rect, Color(1, 1, 0.3, 0.15))
		overlay.draw_rect(box_rect, Color(1, 1, 0.3), false, 2.0)
