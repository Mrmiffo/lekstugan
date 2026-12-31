extends ShopStep
## The customer pays with too much, and she gives the rest back. Any coins and notes will do, as long as it's right.
## With help there's a bar that fills up: a five is as long as five ones.

const TRAY := Vector2(1085, 605)
const TRAY_SIZE := Vector2(520, 243)
const CARD := Rect2(850, 125, 480, 330)
const MOST := 20
const TRIES := 2
const DRAWER := Rect2(40, 768, 1840, 290)

var due := 0
var given: Array[int] = []
var pieces: Array[Money] = []

var _bubble: Node2D
var _paid: Array[Money] = []
var _card: Node2D
var _question: Label
var _so_far: Label
var _wrong := 0


func start() -> void:
	var paid: Array[int] = []
	paid.assign(order["paid"])
	due = Money.sum(paid) - order["total"]
	var drawer := Node2D.new()
	drawer.draw.connect(_draw_drawer.bind(drawer))
	add_child(drawer)
	var x := DRAWER.position.x + 20.0
	for value in Money.VALUES:
		var wide := 312.0 if value in Money.NOTES else 216.0
		var at := Vector2(x + wide / 2.0, DRAWER.get_center().y)
		add_shelf(str(value), at, Vector2(wide / 2.0, 140))
		for i in 3:
			var money := Money.create(value)
			money.position = at + Vector2(0, 14 - 14 * i)
			money.scale = Vector2.ONE * 1.12
			add_child(money)
		x += wide
	add_sprite("tray", TRAY, TRAY_SIZE.y)
	_card = Node2D.new()
	_card.position = CARD.get_center()
	_card.draw.connect(_draw_card)
	add_child(_card)
	_card.hide()
	_question = add_words(_card, "", Vector2.ZERO, 88)
	_so_far = add_words(_card, "", Vector2.ZERO, 64)
	add_ok(Vector2(1420, 690))
	ok.hide()
	_bubble = add_bubble(Rect2(425, 125, 370, 330))
	var many := paid.size()
	for i in many:
		var money := Money.create(paid[i])
		# So that all the numbers can be seen.
		money.position = Vector2(0, -36 + (i - (many - 1) / 2.0) * (90.0 if many == 2 else 74.0))
		money.scale = Vector2.ONE * [1.12, 0.8, 0.62][many - 1]
		_bubble.add_child(money)
		_paid.append(money)
	add_words(_bubble, "%d kr" % Money.sum(paid), Vector2(0, 112), 72)


func _draw_drawer(drawer: Node2D) -> void:
	CookArt.box(drawer, DRAWER, Color("ff9dbb"), 36, 8)
	for shelf in shelves:
		var area := Rect2(shelf.at - shelf.half + Vector2(7, 14), shelf.half * 2.0 - Vector2(14, 28))
		CookArt.box(drawer, area, Color("5b4a78"), 24, 5)


func is_helping() -> bool:
	return guided or _wrong >= TRIES


func open() -> void:
	super()
	Sounds.play("paper")
	show_popping(_bubble)
	if await after(0.5):
		show_popping(_card)
		show_popping(ok)
		_update()


func _update() -> void:
	var paid: int = order["total"] + due
	var is_helped := is_helping()
	set_words(_question, "%d − %d = %s" % [paid, order["total"], str(due) if is_helped else "?"], Vector2(0, -92 if is_helped else -40))
	_question.pivot_offset = _question.size / 2.0
	_question.scale = Vector2.ONE * minf(1.0, 420.0 / _question.get_minimum_size().x)
	# She sees what's in the tray, but on her own she has to know herself whether it's enough.
	set_words(_so_far, "%d kr" % Money.sum(given), Vector2(0, 108 if is_helped else 88))
	_so_far.add_theme_color_override("font_color", Color("d9304a") if is_helped and Money.sum(given) > due else ShopArt.INK)
	_card.queue_redraw()


func _draw_card() -> void:
	var half := CARD.size / 2.0
	CookArt.box(_card, Rect2(-half, CARD.size), Color("fffdf8"), 48, 8)
	if not is_helping():
		return
	# One box for each krona, or with many of them one for every five.
	var bar := Rect2(-205, -28, 410, 72)
	var sum := Money.sum(given)
	var unit := bar.size.x / maxf(due, sum)
	CookArt.box(_card, bar, Color("ece4f7"), 0, 0)
	var x := bar.position.x
	for value in given:
		_card.draw_rect(Rect2(x, bar.position.y, unit * value, bar.size.y), Money.COLORS[value])
		x += unit * value
	var most := maxi(due, sum)
	var every := 1 if most <= 20 else 5 if most <= 100 else 50
	for i in range(every, maxi(due, sum), every):
		_card.draw_line(Vector2(bar.position.x + unit * i, bar.position.y), Vector2(bar.position.x + unit * i, bar.end.y), Color(ShopArt.INK, 0.35 if i % 10 else 0.8), 3.0)
	x = bar.position.x
	for value in given:
		x += unit * value
		_card.draw_line(Vector2(x, bar.position.y), Vector2(x, bar.end.y), ShopArt.INK, 5.0)
	_card.draw_rect(Rect2(bar.position, Vector2(unit * due, bar.size.y)), ShopArt.INK, false, 7.0)
	if sum > due:
		_card.draw_rect(Rect2(bar.position.x + unit * due, bar.position.y, unit * (sum - due), bar.size.y), Color("d9304a"), false, 7.0)


func make(item: String) -> Node2D:
	return Money.create(int(item))


func target() -> Rect2:
	return Rect2(TRAY - Vector2(330, 220), Vector2(660, 360))


func accepts(_item: String) -> bool:
	return given.size() < MOST


func give(item: String, node: Node2D) -> void:
	given.append(int(item))
	pieces.append(node as Money)
	Sounds.play("paper" if int(item) in Money.NOTES else "coin")
	_arrange()
	_update()


## Notes to the left and coins to the right, so that all can be seen.
func _arrange() -> void:
	var notes := pieces.filter(func(one: Money) -> bool: return one.value in Money.NOTES)
	var coins := pieces.filter(func(one: Money) -> bool: return not one.value in Money.NOTES)
	var left := TRAY.x - TRAY_SIZE.x / 2.0
	# Two and two above each other. The number is to the left on them, so the next one may cover the rest.
	var columns := ceili(notes.size() / 2.0)
	var shift := minf(76.0, 230.0 / maxf(columns - 1, 1))
	for i in notes.size():
		notes[i].z_index = 2 + i
		notes[i].scale = Vector2.ONE * 0.64
		fly(notes[i], Vector2(left + 112 + shift * (i / 2), TRAY.y + (0.0 if notes.size() == 1 else -45.0 + 90.0 * (i % 2))))
	var from := left + (248.0 + shift * (columns - 1) if columns else 70.0)
	var wide := left + TRAY_SIZE.x - 62.0 - from
	var rows := 1 if coins.size() * 84.0 <= wide + 84.0 else 2
	var across := ceili(coins.size() / float(rows))
	for i in coins.size():
		coins[i].z_index = 2 + i
		coins[i].scale = Vector2.ONE * 0.72
		var step := minf(88.0, wide / maxf(across - 1, 1))
		fly(coins[i], Vector2(from + step * (i % across), TRAY.y + (0.0 if rows == 1 else -42.0 + 84.0 * (i / across))))


func touched(at: Vector2) -> bool:
	if is_ok_touched(at):
		pop(ok, 1.0)
		_check()
		return true
	for i in range(pieces.size() - 1, -1, -1):
		# Those that came last lie on top.
		var half := Money.size_of(pieces[i].value) * pieces[i].scale / 2.0
		if Rect2(pieces[i].position - half, half * 2.0).grow(6).has_point(at):
			var piece := pieces[i]
			pieces.remove_at(i)
			given.remove_at(i)
			Sounds.play("pop")
			piece.z_index = 20
			put_away(piece, shelf_of(str(piece.value)).at)
			_arrange()
			_update()
			return true
	return false


func _check() -> void:
	var sum := Money.sum(given)
	if sum == due:
		_thank()
		return
	_wrong += 1
	Sounds.play("undo")
	customer.shake()
	say("Lite till!" if sum < due else "För mycket!", Vector2(600, 665), 84)
	_update()


func _thank() -> void:
	busy = true
	ok.hide()
	Sounds.play("register")
	customer.mood = "happy"
	customer.hop()
	till.hop()
	for money in _paid:
		var at := money.global_position
		money.reparent(self)
		money.global_position = at
		money.z_index = 20
		var away := fly(money, till.position + Vector2(0, 140), 0.5)
		away.parallel().tween_property(money, "scale", money.scale * 0.4, 0.5)
		away.tween_callback(money.hide)
	_bubble.hide()
	splash(TRAY + Vector2(0, -120), Color("ffd23f"), 22, 800)
	if not await after(0.6):
		return
	say("Tack!", Vector2(560, 260), 120)
	for piece in pieces:
		var away := fly(piece, customer.position + Vector2(60, 90), 0.5)
		away.parallel().tween_property(piece, "scale", piece.scale * 0.4, 0.5)
		away.tween_callback(piece.hide)
	if await after(1.1):
		finish()


func hint() -> PackedVector2Array:
	if busy or not _card.visible or not is_helping():
		return []
	var left := due - Money.sum(given)
	if left == 0:
		return [ok.position]
	if left < 0:
		return [pieces[-1].position]
	return [shelf_of(str(Money.fewest(left)[0])).at, TRAY]
