class_name SnakeGame
extends VBoxContainer

signal food_collected
signal whisper_triggered

enum Round { READY, RUNNING, PAUSED, LOST, WON }

const COLUMNS := 20
const ROWS := 14
const CELL := 20.0
const SCORES_PATH := "user://snake_scores.cfg"
const POINTS_PER_FOOD := 10
const BLUE_CAT_WHISPERS := [
	"«Не смотри на дверь. Играй дальше.»",
	"«Ты слышишь, как тикают часы? Это не часы.»",
	"«Кто-то стоял на лестнице, пока ты собирал метки.»",
	"«Я всегда сижу у окна.»",
]

class Playfield extends Control:
	var game: SnakeGame

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#111f19"))
		for x in range(SnakeGame.COLUMNS + 1):
			draw_line(Vector2(x * SnakeGame.CELL, 0), Vector2(x * SnakeGame.CELL, size.y), Color("#21372b"))
		for y in range(SnakeGame.ROWS + 1):
			draw_line(Vector2(0, y * SnakeGame.CELL), Vector2(size.x, y * SnakeGame.CELL), Color("#21372b"))
		for index in range(game.body.size()):
			var cell := Rect2(Vector2(game.body[index]) * SnakeGame.CELL, Vector2.ONE * SnakeGame.CELL).grow(-2)
			draw_rect(cell, Color("#cbedb4") if index == 0 else Color("#739c70"))
			if index == 0:
				var center := cell.get_center() + Vector2(game.heading) * 4
				var side := Vector2(game.heading).orthogonal() * 3
				draw_rect(Rect2(center + side - Vector2.ONE, Vector2(3, 3)), Color("#263c2b"))
				draw_rect(Rect2(center - side - Vector2.ONE, Vector2(3, 3)), Color("#263c2b"))
		if game.food.x >= 0:
			var center := (Vector2(game.food) + Vector2(0.5, 0.5)) * SnakeGame.CELL
			var eerie := game.is_whispering()
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -7), center + Vector2(7, 0),
				center + Vector2(0, 7), center + Vector2(-7, 0),
			]), TerminalUI.BLUE if eerie else TerminalUI.AMBER)
			if eerie:
				draw_rect(Rect2(center - Vector2(1, 4), Vector2(2, 8)), Color("#0a151b"))

var initial_round: Dictionary = {}
var eerie_mode := false
var body: Array[Vector2i] = []
var heading := Vector2i.RIGHT
var food := Vector2i(-1, -1)
var score := 0
var best := 0
var phase := Round.READY
var _food_count := 0
var _whisper_count := 0
var _last_whisper_food := -10
var _whisper := ""
var _whisper_until := 0
var _turns: Array[Vector2i] = []
var _timer: Timer
var _field: Playfield
var _score_label: Label
var _best_label: Label
var _status: Label
var _action: Button
var _restart: Button
var _swipe_finger := -1
var _swipe_origin := Vector2.ZERO
var _scores := ConfigFile.new()


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_scores.load(SCORES_PATH)
	best = maxi(0, int(_scores.get_value("snake", "best", 0)))
	_reset_board()
	if not initial_round.is_empty():
		body.assign(initial_round.body)
		heading = initial_round.heading
		food = initial_round.food
		score = initial_round.score
		phase = initial_round.phase
		initial_round = {}

	var header := TerminalUI.row(TerminalUI.panel(self, "status_bar", 5, 7), 12)
	_score_label = TerminalUI.label(header, "", 15, true)
	_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_best_label = TerminalUI.label(header, "", 15, true)
	_best_label.modulate = TerminalUI.AMBER

	var play := TerminalUI.row(self, 12)
	var frame := TerminalUI.panel(play, "text_well", 5, 6)
	_field = Playfield.new()
	_field.game = self
	_field.custom_minimum_size = Vector2(COLUMNS, ROWS) * CELL
	_field.gui_input.connect(_field_input)
	frame.add_child(_field)
	var pad := TerminalUI.column(play, 5)
	pad.alignment = BoxContainer.ALIGNMENT_CENTER
	_add_direction_row(pad, ["▲"], [Vector2i.UP])
	_add_direction_row(pad, ["◀", "▼", "▶"], [Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT])
	_status = TerminalUI.wrapped(self, "", 14)
	var actions := TerminalUI.row(self, 8)
	_action = TerminalUI.button(actions, "", _toggle_round, "", "", 36)
	TerminalUI.emphasis(_action)
	_restart = TerminalUI.button(actions, L10n.t("Сначала"), _restart_round, "", "", 36)

	_timer = Timer.new()
	add_child(_timer)
	_timer.timeout.connect(_tick)
	_refresh()
	_action.grab_focus()


func _add_direction_row(parent: Node, captions: Array, directions: Array) -> void:
	var row := TerminalUI.row(parent, 3)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for index in range(captions.size()):
		var button := TerminalUI.button(row, captions[index], _queue_turn.bind(directions[index]), "", "", 46)
		button.custom_minimum_size.x = 44
		button.focus_mode = Control.FOCUS_NONE
		button.accessibility_name = [L10n.t("Вверх"), L10n.t("Вправо"), L10n.t("Вниз"), L10n.t("Влево")][
			[Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT].find(directions[index])]


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_UP, KEY_W: _queue_turn(Vector2i.UP)
		KEY_RIGHT, KEY_D: _queue_turn(Vector2i.RIGHT)
		KEY_DOWN, KEY_S: _queue_turn(Vector2i.DOWN)
		KEY_LEFT, KEY_A: _queue_turn(Vector2i.LEFT)
		KEY_P: _toggle_round()
		_: return
	get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready():
		pause_round()


func _field_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_swipe_finger = event.index
			_swipe_origin = event.position
		elif event.index == _swipe_finger:
			_swipe_finger = -1
	elif event is InputEventScreenDrag and event.index == _swipe_finger:
		var delta: Vector2 = event.position - _swipe_origin
		if delta.length() >= 24:
			_swipe_finger = -1
			_queue_turn(Vector2i(int(signf(delta.x)), 0) if absf(delta.x) > absf(delta.y)
				else Vector2i(0, int(signf(delta.y))))


func _queue_turn(direction: Vector2i) -> void:
	if phase != Round.RUNNING or _turns.size() >= 2:
		return
	var previous := heading if _turns.is_empty() else _turns.back() as Vector2i
	if direction != previous and direction != -previous:
		_turns.append(direction)


func _reset_board() -> void:
	body.assign([Vector2i(7, 7), Vector2i(6, 7), Vector2i(5, 7), Vector2i(4, 7)])
	heading = Vector2i.RIGHT
	_turns.clear()
	score = 0
	_place_food()


func _toggle_round() -> void:
	match phase:
		Round.RUNNING:
			pause_round()
		Round.READY, Round.PAUSED:
			_start_round()
		_:
			_restart_round()


func _restart_round() -> void:
	_reset_board()
	_start_round()


func _start_round() -> void:
	phase = Round.RUNNING
	_timer.start(_interval())
	_refresh()


func pause_round() -> void:
	if phase == Round.RUNNING:
		phase = Round.PAUSED
		_turns.clear()
		_timer.stop()
		_refresh()


func snapshot_round() -> Dictionary:
	return {
		"body": body.duplicate(), "heading": heading, "food": food, "score": score,
		"phase": Round.PAUSED if phase == Round.RUNNING else phase,
	}


func _tick() -> void:
	if phase != Round.RUNNING:
		return
	if not _turns.is_empty():
		heading = _turns.pop_front()
	var next := body[0] + heading
	var growing := next == food
	var hit := body.find(next)
	if next.x < 0 or next.x >= COLUMNS or next.y < 0 or next.y >= ROWS \
		or (hit >= 0 and (growing or hit != body.size() - 1)):
		_end_round(Round.LOST)
		return
	if not growing:
		body.pop_back()
	body.push_front(next)
	if growing:
		score += POINTS_PER_FOOD
		_food_count += 1
		if eerie_mode and _food_count >= 5 and (_food_count - _last_whisper_food) >= 6 and randf() < 0.14:
			var idx := _whisper_count % BLUE_CAT_WHISPERS.size()
			_whisper_count += 1
			_last_whisper_food = _food_count
			_whisper = L10n.t(BLUE_CAT_WHISPERS[idx])
			_whisper_until = Time.get_ticks_msec() + 2600
			whisper_triggered.emit()
		if score > best:
			best = score
			_scores.set_value("snake", "best", best)
			_scores.save(SCORES_PATH)
		food_collected.emit()
		_place_food()
		if food.x < 0:
			_end_round(Round.WON)
			return
		_timer.start(_interval())
	_refresh()


func _interval() -> float:
	return maxf(0.08, 0.18 - score * 0.0005)


func _place_food() -> void:
	var free: Array[Vector2i] = []
	for y in range(ROWS):
		for x in range(COLUMNS):
			var position := Vector2i(x, y)
			if not body.has(position):
				free.append(position)
	food = Vector2i(-1, -1) if free.is_empty() else free.pick_random()


func _end_round(result: Round) -> void:
	phase = result
	_timer.stop()
	_refresh()


func trigger_whisper() -> void:
	eerie_mode = true
	_food_count = maxi(_food_count + 3, 3)
	var idx := ((_food_count / 3) - 1) % BLUE_CAT_WHISPERS.size()
	_whisper = L10n.t(BLUE_CAT_WHISPERS[idx])
	_whisper_until = Time.get_ticks_msec() + 3000
	whisper_triggered.emit()
	if phase == Round.READY:
		phase = Round.RUNNING
		_timer.start(_interval())
	_refresh()


func is_whispering() -> bool:
	return not _whisper.is_empty() and Time.get_ticks_msec() < _whisper_until


func _refresh() -> void:
	_score_label.text = L10n.t("Счёт %d") % score
	_best_label.text = L10n.t("Рекорд %d") % best
	_restart.visible = phase in [Round.RUNNING, Round.PAUSED]
	var whispering := is_whispering()
	if not whispering:
		_status.remove_theme_color_override("font_color")
	match phase:
		Round.READY:
			_status.text = L10n.t("Стрелки, WASD или свайпы по полю. Собирай жёлтые метки.")
			_action.text = L10n.t("Играть")
		Round.RUNNING:
			if whispering:
				_status.text = _whisper
				_status.add_theme_color_override("font_color", TerminalUI.BLUE)
			else:
				_status.text = L10n.t("Жёлтая метка даёт 10 очков.")
			_action.text = L10n.t("Пауза")
		Round.PAUSED:
			_status.text = L10n.t("Партия на паузе.")
			_action.text = L10n.t("Продолжить")
		Round.LOST:
			_status.text = L10n.t("Столкновение. Партия окончена.")
			_action.text = L10n.t("Играть снова")
		Round.WON:
			_status.text = L10n.t("Поле заполнено. Победа!")
			_action.text = L10n.t("Играть снова")
	_field.queue_redraw()
