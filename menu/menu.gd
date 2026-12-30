extends Control
## Start screen. Pages side by side: the meadow to play in is furthest to the left (page 0),
## then the games in Games.LIST, up to 12 per page. She swipes between them.
## In the meadow a swipe is wind instead, so a home button leads back.

const MEADOW := 0
const COLUMNS := 6
const PER_PAGE := COLUMNS * 2
## With only one row of games there is room for bigger cards.
const BIG_CARD := 480.0
const SMALL_CARD := 290.0
const GAP := 44
const TITLE_HEIGHT := 160.0
const DOTS_HEIGHT := 64.0

## A finger that has moved this far sideways is swiping, not tapping (about 3 mm).
const SWIPE_DISTANCE := 48.0
## Part of the screen to pull, or speed in pixels per second, to turn the page.
const TURN_DISTANCE := 0.15
const TURN_SPEED := 900.0
## How long to hold the button that puts the meadow back.
const RESET_TIME := 1.5

static var games: Array[Dictionary] = Games.LIST
## Come back to the page she left from.
static var _page := 1

## Which page is in view. In between two pages while sliding.
var _scroll := 1.0:
	set(value):
		_scroll = value
		_place_pages()

var _pages: Array[Control] = []
var _frame: Control
var _dots: Array[Panel] = []
var _home_button: IconButton
var _reset_button: IconButton
var _next_button: IconButton
var _previous_button: IconButton
var _reset_hold: Tween
var _meadow_touch: MeadowTouch
var _slide: Tween

var _finger := -1
var _start := Vector2.ZERO
var _start_scroll := 0.0
var _last_x := 0.0
var _last_time := 0
var _speed := 0.0
## Stays true until the next touch, so that the card under a swipe doesn't open.
var _swiped := false


func _ready() -> void:
	Sounds.music("meadow")
	_meadow_touch = MeadowTouch.new()
	add_child(_meadow_touch)

	_add_meadow_page()
	for first in range(0, games.size(), PER_PAGE):
		_add_games_page(games.slice(first, first + PER_PAGE))
	_add_frame()

	_page = clampi(_page, 1, _pages.size() - 1)
	resized.connect(_place_pages)
	_scroll = _page
	_update_dots()


func _exit_tree() -> void:
	# Never start inside the meadow when coming back from somewhere else.
	_page = maxi(_page, 1)


func go_back() -> void:
	if _page == MEADOW:
		_turn_to(1)
	else:
		get_tree().quit()


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	if _page == MEADOW:
		if touch and touch.pressed:
			if not _is_on_button(touch.position):
				_meadow_touch.press(touch.index, touch.position)
		elif touch:
			_meadow_touch.release(touch.index, touch.position)
		elif drag:
			_meadow_touch.drag(drag.index, drag.position)
		return

	if touch and touch.pressed and (_finger == -1 or _finger == touch.index):
		_finger = touch.index
		_start = touch.position
		_start_scroll = _scroll
		_last_x = touch.position.x
		_last_time = Time.get_ticks_msec()
		_speed = 0.0
		_swiped = false
	elif drag and drag.index == _finger:
		_pull(drag.position)
	elif touch and not touch.pressed and touch.index == _finger:
		_finger = -1
		if _swiped:
			_finish_swipe(touch.position.x - _start.x)


func _is_on_button(at: Vector2) -> bool:
	return _home_button.get_global_rect().has_point(at) \
			or (_reset_button.visible and _reset_button.get_global_rect().has_point(at))


func _pull(at: Vector2) -> void:
	var moved := at - _start
	if not _swiped:
		if absf(moved.x) < SWIPE_DISTANCE or absf(moved.x) < absf(moved.y):
			return
		_swiped = true
		if _slide:
			_slide.kill()
	var now := Time.get_ticks_msec()
	if now > _last_time:
		_speed = lerpf(_speed, (at.x - _last_x) * 1000.0 / (now - _last_time), 0.5)
		_last_x = at.x
		_last_time = now
	var target := _start_scroll - moved.x / size.x
	var last := float(_pages.size() - 1)
	if target > last:
		# Nothing more there: give a little, like a rubber band.
		target = last + (target - last) * 0.25
	_scroll = clampf(target, MEADOW, last + 0.25)


func _finish_swipe(moved: float) -> void:
	# A finger that stopped before letting go isn't flicking.
	if Time.get_ticks_msec() - _last_time > 100:
		_speed = 0.0
	var to := _page
	if moved < 0.0 and (moved < -size.x * TURN_DISTANCE or _speed < -TURN_SPEED):
		to += 1
	elif moved > 0.0 and (moved > size.x * TURN_DISTANCE or _speed > TURN_SPEED):
		to -= 1
	_turn_to(clampi(to, MEADOW, _pages.size() - 1))


func _turn_to(page: int) -> void:
	if page != _page:
		Sounds.play("page")
	_page = page
	_finger = -1
	_meadow_touch.let_go()
	_update_dots()
	if _slide:
		_slide.kill()
	_slide = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_slide.tween_property(self, "_scroll", float(page), 0.35)


func _place_pages() -> void:
	for i in _pages.size():
		_pages[i].size = size
		_pages[i].position = Vector2((i - _scroll) * size.x, 0)
	# The title and dots stay put between games, but slide away for the meadow.
	_frame.size = size
	_frame.position = Vector2(maxf(1.0 - _scroll, 0.0) * size.x, 0)


func _add_page() -> SafeArea:
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	_pages.append(page)
	var safe := SafeArea.new()
	page.add_child(safe)
	return safe


func _add_meadow_page() -> void:
	var safe := _add_page()
	_home_button = IconButton.create("res://core/icons/home.svg", Color("ffd6a5"), Vector2(170, 170))
	_home_button.name = "LeaveMeadow"
	_home_button.pressed.connect(_turn_to.bind(1))
	var buttons := HBoxContainer.new()
	buttons.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	buttons.add_theme_constant_override("separation", 24)
	safe.add_child(buttons)
	buttons.add_child(_home_button)

	# A tap takes back one move at a time. Held, it puts everything back: that's not so easy to do by accident.
	_reset_button = IconButton.create("res://core/icons/undo.svg", Color("e4f5d5"), Vector2(170, 170))
	_reset_button.name = "ResetMeadow"
	_reset_button.visible = Meadow.is_rearranged
	_reset_button.button_down.connect(_hold_reset)
	_reset_button.button_up.connect(_let_go_reset)
	_reset_button.pressed.connect(Meadow.undo)
	buttons.add_child(_reset_button)
	Meadow.changed.connect(_update_reset)


func _update_reset() -> void:
	_reset_button.visible = Meadow.is_rearranged


func _hold_reset() -> void:
	_reset_hold = create_tween()
	_reset_hold.tween_property(_reset_button, "modulate", Color("ff9f1c"), RESET_TIME)
	_reset_hold.tween_callback(func() -> void:
		_reset_button.modulate = Color.WHITE
		Sounds.play("sparkle")
		Meadow.reset())


func _let_go_reset() -> void:
	if _reset_hold:
		_reset_hold.kill()
	_reset_button.modulate = Color.WHITE


func _add_games_page(on_page: Array[Dictionary]) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	_add_page().add_child(column)
	column.add_child(_space(TITLE_HEIGHT))

	var columns := mini(games.size(), COLUMNS)
	var card := BIG_CARD if games.size() <= COLUMNS else SMALL_CARD
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", 8)
	# As wide as a full row: the last page fills up from the left, like the others.
	grid.custom_minimum_size.x = columns * card + (columns - 1) * GAP
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.size_flags_vertical = Control.SIZE_EXPAND | \
			(Control.SIZE_SHRINK_CENTER if games.size() <= COLUMNS else Control.SIZE_SHRINK_BEGIN)
	column.add_child(grid)
	for game in on_page:
		grid.add_child(_card(game, card))

	column.add_child(_space(DOTS_HEIGHT))


func _add_frame() -> void:
	_frame = Control.new()
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)
	var safe := SafeArea.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame.add_child(safe)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(column)
	column.add_child(GameLabel.create("Lekstugan", 92))
	safe.add_child(_mute_button())
	safe.add_child(_settings_button())
	_next_button = _turn_button("next", 1, Control.SIZE_SHRINK_END)
	safe.add_child(_next_button)
	_previous_button = _turn_button("previous", -1, Control.SIZE_SHRINK_BEGIN)
	safe.add_child(_previous_button)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	row.add_theme_constant_override("separation", 24)
	column.add_child(row)
	# A little flower instead of a dot: that way to the meadow.
	var flower := TextureRect.new()
	flower.texture = load("res://core/meadow/flower_1.svg")
	flower.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flower.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flower.custom_minimum_size = Vector2(38, DOTS_HEIGHT)
	flower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(flower)
	for i in _pages.size() - 1:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(30, 30)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dot)
		_dots.append(dot)


## Arrows between the pages with games, for those who don't think of swiping.
func _turn_button(art: String, by: int, side: Control.SizeFlags) -> IconButton:
	var button := IconButton.create("res://core/icons/%s.svg" % art, Color("fff1c9"), Vector2(150, 128))
	button.name = art.capitalize() + "Page"
	button.size_flags_horizontal = side
	button.size_flags_vertical = Control.SIZE_SHRINK_END
	button.sound = ""
	button.pressed.connect(func() -> void:
		if not _swiped:
			_turn_to(clampi(_page + by, 1, _pages.size() - 1)))
	return button


func _mute_button() -> IconButton:
	var button := IconButton.create("", Color("e4f5d5"), Vector2(150, 150))
	button.name = "Mute"
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var show_state := func() -> void:
		button.icon = load("res://core/icons/sound_%s.svg" % ("off" if Sounds.muted else "on"))
	show_state.call()
	button.sound = ""
	button.pressed.connect(func() -> void:
		if not _swiped:
			Sounds.muted = not Sounds.muted
			Sounds.play("tap")
			show_state.call())
	return button


## For grown-ups: smaller than the rest, and it asks for a sum first.
func _settings_button() -> IconButton:
	var button := IconButton.create("res://core/icons/settings.svg", Color("e6dcf5"), Vector2(120, 120))
	button.name = "OpenSettings"
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	button.sound = ""
	button.pressed.connect(func() -> void:
		if not _swiped:
			Sounds.play("tap")
			Nav.open("res://settings/settings.tscn"))
	return button


func _update_dots() -> void:
	_next_button.visible = _page < _pages.size() - 1
	_previous_button.visible = _page > 1
	for i in _dots.size():
		var box := StyleBoxFlat.new()
		box.bg_color = IconButton.INK if i + 1 == _page else Color.WHITE
		box.border_color = IconButton.INK
		box.set_border_width_all(4)
		box.set_corner_radius_all(15)
		_dots[i].add_theme_stylebox_override("panel", box)


func _card(game: Dictionary, card_size: float) -> Control:
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 0)
	var button := IconButton.create(game["icon"], game["color"], Vector2(card_size, card_size))
	button.name = "Open" + String(game["title"])
	button.sound = ""
	button.pressed.connect(func() -> void:
		if not _swiped:
			Sounds.play("tap")
			Nav.open(game["scene"]))
	card.add_child(button)
	card.add_child(GameLabel.create(game["title"], 72 if card_size == BIG_CARD else 54))
	return card


func _space(height: float) -> Control:
	var space := Control.new()
	space.custom_minimum_size.y = height
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return space
