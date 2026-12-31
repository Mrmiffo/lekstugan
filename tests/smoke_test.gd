extends Node
## Plays through the app with simulated touches. Run with tests/smoke_test.tscn.
## Options after "--":
##   --part=menu, settings, capitals, meadow, draw, colors, gallery, letters, letters-alone, letters-bar, trace-1 to trace-6, words, words-alone, words-capitals, words-both, words-both-capitals, numbers, numbers-alone, sums, sums-alone, sums-small to sums-times, reading, reading-alone, coloring, coloring-tools, puzzle-12, puzzle-24, puzzle-40, puzzle-own, fire-small, fire-middle, fire-large, police-small, police-middle, police-large, ambulance-small, ambulance-middle, ambulance-large, ambulance-large-end, ambulance-leave, night-bath, night-bed, night-all, night-leave, shop-orders, shop-ice, shop-vegetables, shop-grocery, shop-alone, shop-leave, bites, a recipe such as cake, or clumsy-cake  run one part (they can run at the same time)
##   --shots=<folder>                save screenshots, and a recording of the sound

const TIMEOUT := 50.0
const TRACE_PARTS := 6

var _failures := 0
var _shots := ""
var _part := "all"
var _recorder: AudioEffectRecord


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
		if arg.begins_with("--part="):
			_part = arg.trim_prefix("--part=")
	if _shots:
		_recorder = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, _recorder)
		_recorder.set_recording_active(true)
	DrawingStore.folder = "user://test-drawings-" + _part
	_wipe()
	# Survive scene changes: this node moves to the root, next to the autoloads.
	await get_tree().process_frame
	reparent(get_tree().root)
	get_tree().current_scene = null
	get_tree().create_timer(TIMEOUT, true, false, true).timeout.connect(func() -> void:
		print("SMOKE TEST: TIMED OUT")
		get_tree().quit(1))
	# The real mouse must not disturb the simulated fingers.
	get_window().mouse_passthrough = true
	# Don't touch her real settings or meadow.
	Sounds.save_path = "user://test-sound-%s.cfg" % _part
	Sounds.muted = false
	Settings.save_path = "user://test-settings-%s.cfg" % _part
	Settings.capitals = false
	WritingProgress.save_path = "user://test-writing-%s.cfg" % _part
	DirAccess.remove_absolute(WritingProgress.save_path)
	Meadow.save_path = "user://test-meadow-%s.cfg" % _part
	StencilStore.folder = "user://test-stencils-" + _part
	PuzzleStore.save_path = "user://test-puzzle-%s.cfg" % _part
	_wipe_puzzles()
	Meadow.reset()
	if _part in ["all", "menu"]:
		await _test_menu()
	if _part in ["all", "settings"]:
		await _test_settings()
	if _part in ["all", "capitals"]:
		await _test_capitals()
	if _part in ["all", "meadow"]:
		await _test_meadow()
	if _part in ["all", "draw"]:
		await _test_drawing()
	if _part in ["all", "colors"]:
		await _test_colors()
	if _part in ["all", "gallery"]:
		await _test_gallery()
	if _part in ["all", "letters"]:
		await _test_letters()
	if _part in ["all", "letters-alone"]:
		await _test_letters_alone()
	if _part in ["all", "words"]:
		await _test_words()
	if _part in ["all", "words-alone"]:
		await _test_words_alone()
	if _part in ["all", "words-capitals"]:
		await _test_words_capitals()
	if _part in ["all", "words-both"]:
		await _test_words_both(false)
	if _part in ["all", "words-both-capitals"]:
		await _test_words_both(true)
	if _part in ["all", "numbers"]:
		await _test_numbers()
	if _part in ["all", "numbers-alone"]:
		await _test_numbers_alone()
	if _part in ["all", "numbers-own"]:
		await _test_numbers_own(true)
	if _part in ["all", "letters-bar"]:
		await _test_letters_bar()
	if _part in ["all", "half-done"]:
		await _test_half_done()
	if _part in ["all", "numbers-own-alone"]:
		await _test_numbers_own(false)
	if _part in ["all", "sums"]:
		await _test_sums()
	if _part in ["all", "sums-alone"]:
		await _test_sums_alone()
	for level in Sum.LEVELS:
		if _part in ["all", "sums-" + level]:
			await _test_sum_level(level)
	for i in TRACE_PARTS:
		if _part in ["all", "trace-%d" % (i + 1)]:
			await _test_all_letters(i)
	if _part in ["all", "reading"]:
		await _test_reading(true)
	if _part in ["all", "reading-alone"]:
		await _test_reading(false)
	if _part in ["all", "coloring"]:
		await _test_coloring()
	if _part in ["all", "coloring-tools"]:
		await _test_coloring_tools()
	for level: Vector2i in [Vector2i(4, 3), Vector2i(6, 4), Vector2i(8, 5)]:
		if _part in ["all", "puzzle-%d" % (level.x * level.y)]:
			await _test_puzzle(level)
	if _part in ["all", "puzzle-own"]:
		await _test_puzzle_own()
	for level: String in CityGame.LEVELS:
		if _part in ["all", "fire-" + level]:
			await _test_fire(level)
		if _part in ["all", "police-" + level]:
			await _test_police(level)
		if _part in ["all", "ambulance-" + level]:
			# The large city takes long, so its last mission is a part of its own.
			await _test_ambulance(level, 0, 2 if level == "large" else 3)
	if _part in ["all", "ambulance-large-end"]:
		await _test_ambulance("large", 2, 3)
	if _part in ["all", "ambulance-leave"]:
		await _test_ambulance_leave()
	if _part in ["all", "night-bath"]:
		await _test_night_bath()
	if _part in ["all", "night-bed"]:
		await _test_night_bed()
	if _part in ["all", "night-all"]:
		await _test_night_all()
	if _part in ["all", "night-leave"]:
		await _test_night_leave()
	if _part in ["all", "shop-orders"]:
		_test_shop_orders()
	for shop: String in ShopGame.SHOPS:
		if _part in ["all", "shop-" + shop]:
			await _test_shop(shop)
	if _part in ["all", "shop-alone"]:
		await _test_shop_alone()
	if _part in ["all", "shop-leave"]:
		await _test_shop_leave()
	if _part in ["all", "bites"]:
		await _test_bites()
	for recipe in CookRecipes.BAKE + CookRecipes.COOK:
		if _part in ["all", recipe["id"]]:
			await _test_recipe(recipe)
	for recipe in CookRecipes.BAKE + CookRecipes.COOK:
		if _part in ["all", "clumsy-" + recipe["id"]]:
			await _test_clumsy(recipe)
	Meadow.reset()
	DirAccess.remove_absolute(Sounds.save_path)
	DirAccess.remove_absolute(Settings.save_path)
	DirAccess.remove_absolute(WritingProgress.save_path)
	_wipe()
	_wipe_puzzles()
	if _recorder:
		_recorder.set_recording_active(false)
		_recorder.get_recording().save_to_wav(_shots.path_join("sound-%s.wav" % _part))
	print("SMOKE TEST: ", "OK" if _failures == 0 else "%d FAILED" % _failures)
	get_tree().quit(1 if _failures else 0)


func _open_drawing_game(menu_shot := false) -> PaintCanvas:
	Nav.home()
	await _wait(0.4)
	if menu_shot:
		await _shot("1-menu")
	await _tap_node("OpenRita")
	await _wait(0.4)
	var canvas := _find("Canvas") as PaintCanvas
	_check(canvas != null, "drawing game opens from menu")
	return canvas


func _heard(sounds: Array) -> void:
	var missing := sounds.filter(func(sound: String) -> bool: return Sounds.count.get(sound, 0) == 0)
	_check(missing.is_empty(), "sounds are played" + ("" if missing.is_empty() else ", but not " + ", ".join(missing)))


func _test_menu() -> void:
	var menu_script: GDScript = load("res://menu/menu.gd")
	Nav.home()
	await _wait(0.4)
	var last_page := ceili(Games.LIST.size() / 12.0)
	for page in range(2, last_page + 1):
		await _tap_node("NextPage")
		await _wait(0.5)
		_check(_menu_page() == page, "the arrow leads to page %d" % page)
	await _shot("8-menu-last-page")
	_check(not (_find("NextPage") as Control).visible, "no arrow on the last page")
	await _swipe(Vector2(1500, 500), Vector2(700, 520))
	_check(_menu_page() == last_page, "nothing after the last page")
	for page in range(last_page - 1, 0, -1):
		await _tap_node("PreviousPage")
		await _wait(0.5)
	_check(_menu_page() == 1 and not (_find("PreviousPage") as Control).visible, "and back to the first")
	for title in ["OpenLäsa", "OpenAmbulans"]:
		_check(not (_find("NextPage") as Control).get_global_rect().intersects((_find(title) as Control).get_parent().get_global_rect()), "the arrow isn't on top of a game")

	var sun := _things(MeadowThing.Kind.SUN)[0]
	_touch(0, Vector2(300, 900), true)
	await _wait(0.4)
	_check(sun.face._look.x < -0.5 and sun.face._look.y > 0.1, "the sun looks at her finger")
	_touch(0, Vector2(300, 900), false)
	_check(absf(sun.face.global_rotation) < 0.01 and absf(sun.node.rotation) > 0.01, "its face stays straight while it turns")

	var mute := _find("Mute") as Control
	var middle := mute.get_global_rect().get_center()
	_check(get_tree().root.get_visible_rect().encloses(mute.get_global_rect()), "the mute button is in view")
	await _swipe(middle, middle - Vector2(60, 0), 8, 0.2)
	_check(not Sounds.muted, "a swipe over the mute button doesn't mute")
	await _tap_node("Mute")
	await _wait(0.3)
	_check(Sounds.muted and AudioServer.is_bus_mute(0), "a tap mutes everything")
	await _shot("9-muted")
	# As after a restart.
	AudioServer.set_bus_mute(0, false)
	Sounds._load()
	_check(AudioServer.is_bus_mute(0), "and it's remembered")
	Nav.home()
	await _wait(0.4)
	_check((_find("Mute") as Button).icon.resource_path.ends_with("sound_off.svg"), "the button shows that it's muted")
	await _tap_node("Mute")
	await _wait(0.3)
	_check(not Sounds.muted and not AudioServer.is_bus_mute(0), "another tap turns the sound back on")

	# Pretend there are fourteen games.
	var many: Array[Dictionary] = []
	for i in 14:
		var game: Dictionary = Games.LIST[0].duplicate()
		game["title"] = "Spel %d" % (i + 1)
		game["color"] = Color.from_hsv(i / 14.0, 0.45, 1.0)
		many.append(game)
	menu_script.games = many
	Nav.home()
	await _wait(0.4)
	await _shot("10-menu-many")
	var first := _find("OpenSpel 1") as Control
	var last := _find("OpenSpel 12") as Control
	var next := _find("OpenSpel 13") as Control
	var screen := get_tree().root.get_visible_rect()
	_check(screen.encloses(first.get_global_rect()) and screen.encloses(last.get_global_rect()),
			"twelve games fit on a page")
	_check(not (_find("OpenSpel 6") as Control).get_global_rect().intersects((_find("Mute") as Control).get_global_rect()),
			"the mute button isn't on top of a game")
	_check(not screen.intersects(next.get_global_rect()), "the thirteenth is on the next page")
	# Starts and ends on the same card, which follows the finger.
	await _swipe(first.get_global_rect().get_center(), first.get_global_rect().get_center() + Vector2(60, 0), 8, 0.2)
	_check(_menu_page() == 1 and _find("Canvas") == null, "a small pull goes back and opens nothing")
	await _swipe(last.get_global_rect().get_center(), last.get_global_rect().get_center() - Vector2(700, 0))
	_check(_menu_page() == 2 and _find("Canvas") == null, "swiping on a card turns the page and opens nothing")
	_check(screen.encloses(next.get_global_rect()), "the thirteenth game is in view")
	await _shot("11-menu-page-2")
	await _tap_node("OpenSpel 13")
	await _wait(0.4)
	_check(_find("Canvas") != null, "a game on page 2 opens")
	await _tap_node("Home")
	await _wait(0.4)
	_check(_menu_page() == 2, "home leads back to page 2")
	var few: Array[Dictionary] = []
	few.assign(Games.LIST.slice(0, 12))
	menu_script.games = few
	Nav.home()
	await _wait(0.4)
	_check(_menu_page() == 1, "a page that no longer exists falls back")
	menu_script.games = Games.LIST


func _type(number: int) -> void:
	for digit in str(number):
		await _tap_node("Key_" + digit)
		await _wait(0.05)
	await _tap_node("Key_ok")
	await _wait(0.2)


func _labels(from: Node = get_tree().current_scene) -> Array[Label]:
	var found: Array[Label] = []
	for child in from.get_children():
		if child is Label and child.is_visible_in_tree() and child.text != "":
			found.append(child)
		found.append_array(_labels(child))
	return found


## Capitals are wider: they must still fit on the screen and beside each other.
func _check_capitals(where: String) -> void:
	var labels := _labels()
	var screen := get_tree().root.get_visible_rect()
	_check(not labels.is_empty() and labels.all(func(label: Label) -> bool: return label.uppercase),
			"all words are in capitals: " + where)
	for label in labels:
		var rect := label.get_global_rect()
		if rect.position.x >= screen.end.x:
			# On another page of the menu: it has to fit there.
			rect.position.x = fposmod(rect.position.x, screen.size.x)
		_check(screen.encloses(rect), "%s fits: %s" % [label.text, where])
		for other in labels:
			if other != label and other.get_global_rect().grow(-2).intersects(label.get_global_rect().grow(-2)):
				_check(false, "%s and %s overlap: %s" % [label.text, other.text, where])


func _test_settings() -> void:
	var script: GDScript = load("res://settings/settings.gd")
	var good := true
	for i in 2000:
		var sum: Dictionary = script.make_sum()
		var parts := (sum["question"] as String).split(" ")
		var a := int(parts[0])
		var b := int(parts[2])
		good = good and sum["answer"] >= 10 and sum["answer"] <= 99 \
				and (a * b == sum["answer"] if parts[1] == "×" else a == b * sum["answer"])
	_check(good, "all sums are right and have answers with two digits")

	Nav.home()
	await _wait(0.4)
	_check(_labels().all(func(label: Label) -> bool: return not label.uppercase), "small letters from the beginning")
	await _tap_node("OpenSettings")
	await _wait(0.4)
	var page := get_tree().current_scene
	_check(_find("Key_ok") != null and _find("Capitals") == null, "a sum comes first")
	await _shot("30-sum")
	var question: String = page._question
	await _tap_node("Key_ok")
	_check(page._question == question, "nothing happens without an answer")
	await _type(page._answer + 1)
	_check(_find("Capitals") == null and page._question != question, "a wrong answer gives another sum")
	await _tap_node("Key_1")
	await _tap_node("Key_erase")
	await _type(page._answer)
	_check(_find("Capitals") != null and _find("Key_ok") == null, "the right answer opens the settings")
	await _shot("31-settings")
	await _tap_node("Capitals")
	await _wait(0.2)
	_check(Settings.capitals and (_find("Capitals") as IconButton).selected
			and not (_find("Mixed") as IconButton).selected, "capitals are chosen")
	await _shot("32-settings-capitals")
	# As after a restart.
	var path := Settings.save_path
	Settings.save_path = "user://test-settings-other.cfg"
	Settings.capitals = false
	DirAccess.remove_absolute(Settings.save_path)
	Settings.save_path = path
	Settings._load()
	_check(Settings.capitals, "and remembered")

	await _tap_node("Home")
	await _wait(0.4)
	_check_capitals("menu after choosing")
	await _tap_node("OpenSettings")
	await _wait(0.4)
	_check(_find("Mixed") == null, "the sum is asked for every time")
	await _type(get_tree().current_scene._answer)
	await _tap_node("Mixed")
	await _tap_node("Home")
	await _wait(0.4)
	_check(not Settings.capitals and _labels().all(func(label: Label) -> bool: return not label.uppercase),
			"back to small letters")


func _test_capitals() -> void:
	Settings.capitals = true
	Nav.home()
	await _wait(0.4)
	_check_capitals("menu")
	await _shot("33-menu-capitals")
	await _tap_node("OpenKöket")
	await _wait(0.4)
	_check_capitals("recipes")
	await _shot("34-recipes-capitals")
	# The first steps of all recipes, with all their words.
	for recipe: Dictionary in CookRecipes.BAKE + CookRecipes.COOK:
		await _tap_node("Cook_" + recipe["id"])
		var kitchen := get_tree().current_scene
		for i in recipe["steps"].size():
			kitchen._index = i - 1
			kitchen._next_step()
			await _wait(1.8 if recipe["steps"][i]["do"] == "chop" else 0.5)
			_check_capitals("%s %d" % [recipe["id"], i + 1])
			if recipe["id"] == "soup" and i in [2, 5]:
				await _shot("35-soup-%d-capitals" % i)
		await _tap_node("Home")
		await _wait(0.2)
	for game in ["Siffror", "Räkna", "Läsa", "Bokstäver", "Ord"]:
		Nav.home()
		await _wait(0.4)
		await _tap_node("Open" + game)
		await _wait(0.4)
		_check_capitals(game)
		(get_tree().current_scene as WritingGame).item = {"Siffror": "3", "Räkna": "times", "Läsa": "long", "Bokstäver": "A", "Ord": "sol"}[game]
		(get_tree().current_scene as WritingGame)._show_end()
		await _wait(0.2)
		_check_capitals(game + ", the end")
	Nav.open("res://games/night/night.tscn")
	await _wait(0.5)
	_check_capitals("bedtime")
	for shop: String in ShopGame.SHOPS:
		Nav.open("res://games/shop/shop.tscn")
		await _wait(0.5)
		_check_capitals("the shops")
		await _tap_node("Pick_" + shop)
		await _wait(1.5)
		_check_capitals("the shop " + shop)
	Settings.capitals = false


func _test_meadow() -> void:
	Nav.home()
	await _wait(0.4)
	# On top of the card, and stop halfway for a picture.
	_touch(0, Vector2(1100, 500), true)
	for i in 10:
		_drag(0, Vector2(1100 + i * 90, 500))
		await get_tree().process_frame
	await _shot("12-half-way")
	_touch(0, Vector2(1910, 500), false)
	await _wait(0.5)
	var screen := get_tree().root.get_visible_rect()
	_check(_menu_page() == 0 and _find("Canvas") == null, "swiping to the far left shows the meadow")
	_check(not screen.intersects((_find("OpenRita") as Control).get_global_rect()), "only the meadow is in view")
	_check(screen.encloses((_find("LeaveMeadow") as Control).get_global_rect()), "with a home button")
	await _shot("13-meadow")

	var cloud := _things(MeadowThing.Kind.CLOUD)[1]
	var plants := _things(MeadowThing.Kind.PLANT)
	var rooted: Array[Vector2] = []
	for plant in plants:
		rooted.append(plant.at)
	var cloud_x := cloud.at.x
	_touch(0, Vector2(500, 700), true)
	var lean := 0.0
	for i in 18:
		_drag(0, Vector2(500 + i * 80, 700))
		await _wait(0.02)
		for plant in plants:
			lean = maxf(lean, plant.bend)
	await _shot("14-wind")
	print("        %d frames per second" % Engine.get_frames_per_second())
	_touch(0, Vector2(1860, 700), false)
	# By the clock: the number of frames per second differs between screens.
	var until := Time.get_ticks_msec() + 800
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		for plant in plants:
			lean = maxf(lean, plant.bend)
	_check(lean > 0.25 and lean < 0.95, "wind bends the flowers (%.2f)" % lean)
	_check(cloud.at.x - cloud_x > 80.0, "wind moves the clouds (%d px)" % (cloud.at.x - cloud_x))
	_check(_menu_page() == 0, "a swipe in the meadow doesn't turn the page")
	var moved := false
	for i in plants.size():
		moved = moved or plants[i].at != rooted[i]
	_check(not moved, "a swipe across flowers doesn't move them")
	await _wait(2.5)
	var left := 0.0
	for plant in plants:
		left = maxf(left, absf(plant.bend))
	_check(left < 0.05, "the flowers settle again (%.3f)" % left)

	# A flower from the front hill, let go high up in the sky.
	var flower := plants[14 + 6]
	var from := flower.node.position - Vector2(0, 120)
	await _hold_and_move(from, Vector2(1000, 330), "15-holding")
	_check(flower.at.distance_to(Vector2(1000, 330)) > 100.0 and absf(flower.at.x - 1000.0) < 40.0,
			"a flower can be moved")
	await _wait(1.0)
	_check(not flower.falling and absf(flower.at.y - Meadow._back_hill(flower.at.x)) < 20.0,
			"let go in the sky, it lands on the hill")
	_check(flower.node.get_parent() == Meadow._back_plants and flower.node.z_index == 0,
			"and stands behind the front hill")

	await _hold_and_move(cloud.node.position, Vector2(1200, 900))
	await _wait(1.5)
	_check(absf(cloud.at.x - 1200.0) < 80.0 and cloud.at.y < 600.0, "a cloud can be moved, but stays in the sky")
	var sun := _things(MeadowThing.Kind.SUN)[0]
	await _hold_and_move(sun.node.position, Vector2(500, 300))
	_check(sun.at.distance_to(Vector2(500, 300)) < 40.0, "the sun can be moved")
	var fly := _things(MeadowThing.Kind.BUTTERFLY)[2]
	await _hold_and_move(fly.node.position, Vector2(1600, 500))
	_check(fly.node.position.distance_to(Vector2(1600, 410)) < 90.0,
			"a butterfly flies on from where it's let go (%s)" % fly.node.position)
	await _shot("16-rearranged")

	# As if the app was closed and opened again.
	var sun_place := sun.at
	var flower_place := flower.at
	Meadow.things.clear()
	Meadow._size = Vector2.ZERO
	Meadow._build()
	await _wait(0.2)
	plants = _things(MeadowThing.Kind.PLANT)
	sun = _things(MeadowThing.Kind.SUN)[0]
	_check(sun.at.distance_to(sun_place) < 2.0 and plants[14 + 6].at.distance_to(flower_place) < 2.0,
			"her meadow is remembered after a restart")
	await _shot("17-restarted")
	var moves: int = Meadow._moves.size()
	_check(moves >= 2, "the moves are remembered too")
	Meadow.pick_up(sun)
	Meadow.move(sun, Vector2(900, 200))
	Meadow.drop(sun)
	Meadow.pick_up(plants[3])
	var plant_place: Vector2 = plants[3].at
	Meadow.move(plants[3], plant_place + Vector2(300, 60))
	Meadow.drop(plants[3])
	await _tap_node("ResetMeadow")
	await _wait(0.6)
	_check(plants[3].at.distance_to(plant_place) < 2.0 and sun.at.distance_to(Vector2(900, 200)) < 2.0, "undo takes back the last move only")
	await _tap_node("ResetMeadow")
	await _wait(0.6)
	_check(sun.at.distance_to(sun_place) < 2.0 and Meadow._moves.size() == moves, "and then the one before")

	await _tap_node("LeaveMeadow")
	await _wait(0.5)
	_check(_menu_page() == 1, "the home button leads back to the games")
	_check(sun.at.distance_to(Vector2(500, 300)) < 40.0, "what she moved stays moved")
	await _swipe(Vector2(300, 500), Vector2(1200, 500))
	_check(_menu_page() == 0, "and she can go back to the meadow")
	_touch(0, sun.at, true)
	await _wait(0.4)
	_check(sun.held, "holding the sun")
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.5)
	_touch(0, sun.at, false)
	_check(_menu_page() == 1 and not sun.held, "Android's back button leads back too, and lets go")

	# Another screen size, while she holds something.
	await _swipe(Vector2(300, 500), Vector2(1200, 500))
	_touch(0, sun.at, true)
	await _wait(0.4)
	get_tree().root.size = Vector2i(1800, 1080)
	await _wait(0.3)
	var width := get_tree().root.get_visible_rect().size.x
	var new_sun := _things(MeadowThing.Kind.SUN)[0]
	_check(new_sun != sun and absf(new_sun.at.x / width - 500.0 / 2240.0) < 0.03,
			"a new screen size keeps what she moved")
	_touch(0, Vector2(500, 300), false)
	var button := _find("ResetMeadow") as Control
	_touch(0, button.get_global_rect().get_center(), true)
	await _wait(1.8)
	_touch(0, button.get_global_rect().get_center(), false)
	await _wait(0.2)
	new_sun = _things(MeadowThing.Kind.SUN)[0]
	_check(absf(new_sun.at.x / width - 0.87) < 0.02 and not button.visible
			and not FileAccess.file_exists(Meadow.save_path), "holding put-back restores the meadow")
	await _tap_node("LeaveMeadow")
	await _wait(0.5)
	_check(_menu_page() == 1 and get_tree().root.get_visible_rect().encloses(
			(_find("OpenRita") as Control).get_global_rect()), "and the menu fits")
	await _tap_node("OpenRita")
	await _wait(0.4)
	_check(_find("Canvas") != null, "the game still opens with a tap")
	_heard(["tap", "page", "pop", "drop", "whoosh", "sparkle"])
	_check(Sounds.tune == "drawing", "the drawing game has its own tune")
	await _wait(2.0)
	_check(Sounds._music.playing and Sounds._music.stream.resource_path.ends_with("music_drawing.ogg")
			and absf(Sounds._music.volume_linear - Sounds.MUSIC_VOLUME) < 0.01, "and it's playing softly")
	# As when the phone rings.
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_PAUSED)
	_check(Sounds._music.stream_paused, "the music stops while the app is away")
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_RESUMED)
	_check(not Sounds._music.stream_paused, "and goes on after")


## Bites all around the edge of the food: the plate must stay whole.
func _test_bites() -> void:
	for food: String in ["pizza", "cake", "muffins", "cookies"]:
		var dish := CookDish.new()
		dish.baked = 1.0
		for i in 5:
			dish.cookies.append({"art": "cookie_round", "at": Vector2((i - 2) * 250, (i % 2) * 260 - 130)})
		var step: CookStep = load("res://games/cooking/steps/eat.gd").new()
		step.dish = dish
		step.options = {"do": "eat", "food": food}
		var table := Node2D.new()
		get_tree().root.add_child(table)
		table.z_index = 90
		table.add_child(step)
		step.start()
		# The plate as it is without any food.
		step._food.hide()
		await _wait(0.1)
		await RenderingServer.frame_post_draw
		var empty := get_tree().root.get_texture().get_image()
		step._food.show()
		await _wait(0.1)
		await RenderingServer.frame_post_draw
		var full := get_tree().root.get_texture().get_image()
		for place in step._food.leftovers():
			for way in 8:
				dish.bites.append(place + Vector2.from_angle(TAU * way / 8.0) * 90.0)
		dish.bites = dish.bites.filter(func(bite: Vector2) -> bool: return bite.x < 60.0)
		step.show_bites()
		await _wait(0.1)
		await RenderingServer.frame_post_draw
		var bitten := get_tree().root.get_texture().get_image()
		await _shot("22-bites-" + food)
		var spoiled := 0
		var gone := 0
		for x in range(200, 1800, 7):
			for y in range(120, 1060, 7):
				# Only the plate: the meadow behind it moves.
				if ((Vector2(x, y) - step.MIDDLE) / Vector2(760, 420)).length() > 1.0:
					continue
				var now := bitten.get_pixel(x, y)
				var bare := _alike(now, empty.get_pixel(x, y))
				if not bare and not _alike(now, full.get_pixel(x, y)):
					spoiled += 1
				if bare and not _alike(full.get_pixel(x, y), now):
					gone += 1
		# Right at the edge of a bite the colours are mixed.
		_check(gone > 300 and spoiled < gone * 0.12, "%s: bites take food only (%d places eaten, %d spoiled)" % [food, gone, spoiled])
		table.queue_free()
		await _wait(0.1)


func _alike(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.06


## Cooks a whole recipe by doing what the helping hand shows.
func _test_recipe(recipe: Dictionary) -> void:
	var id: String = recipe["id"]
	Nav.home()
	await _wait(0.4)
	await _tap_node("OpenKöket")
	await _wait(0.4)
	if id == "cake":
		await _shot("20-recipes")
	await _tap_node("Cook_" + id)
	var kitchen := get_tree().current_scene
	Engine.time_scale = 4.0
	var steps: Array = recipe["steps"]
	for i in steps.size():
		var name: String = "%s %d %s" % [id, i + 1, steps[i]["do"]]
		while kitchen._changing:
			await get_tree().process_frame
		var step: CookStep = kitchen._step
		var turns := 0
		if i == 1 and id == "cake":
			await _test_mistakes(kitchen)
		var until := Time.get_ticks_msec() + 10000
		while not step.is_done and turns < 40 and Time.get_ticks_msec() < until:
			var path := step.hint()
			if path.is_empty():
				await _wait(0.1)
				continue
			turns += 1
			if steps[i]["do"] == "oven" and turns == 2:
				# Too cold.
				await _follow(kitchen, [step._knob.place(100.0), step._knob.place(110.0)])
				_check(step._phase == step.Phase.HEAT, "the wrong heat doesn't count")
				path = step.hint()
			await _follow(kitchen, path)
			if turns == 3:
				await _shot("%s-%d-%s" % [id, i + 1, steps[i]["do"]])
		_check(step.is_done and kitchen._index == i, "%s (%d turns)" % [name, turns])
		if not step.is_done:
			await _shot("stuck-" + id)
			break
		await _wait(0.5)
		await _shot("%s-%d-%s-done" % [id, i + 1, steps[i]["do"]])
	Engine.time_scale = 1.0
	await _wait(1.2)
	_check(_find("CookAgain") != null, id + " is finished")
	_check(Sounds.tune == "kitchen", "the kitchen has its own tune")
	var baking := ["right", "tick", "door", "oven_tick", "pling", "bite"]
	_heard(["done", "fanfare"] + {
		"cake": ["egg_tap", "egg_crack", "plop", "powder", "pour", "stir", "sparkle"] + baking,
		"muffins": ["egg_tap", "egg_crack", "plop", "powder", "pour", "stir"] + baking,
		"cookies": ["egg_tap", "egg_crack", "plop", "powder", "stir", "roll", "cut"] + baking,
		"pasta": ["right", "tick", "bubble", "rattle", "stir", "chop", "sizzle", "pour", "bite"],
		"soup": ["right", "tick", "bubble", "rattle", "stir", "chop", "pour", "slurp"],
		"pizza": ["plop", "powder", "pour", "stir", "roll", "chop", "pop"] + baking,
	}[id])
	for loop in Sounds.LOOPS:
		if Sounds._loops[loop].playing:
			_check(false, loop + " goes on after the cooking")
	await _shot(id + "-end")
	await _tap_node("CookAgain")
	await _wait(0.8)
	_check(kitchen._index == 0 and kitchen._dish.pans.size() <= 1 and kitchen._dish.toppings.is_empty(), "again starts over")
	await _tap_node("Home")
	await _wait(0.2)
	_check(kitchen._step == null and (_find("Cook_" + id) as Control).is_visible_in_tree(), "home leads to the recipes")
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.4)
	_check(_find("OpenKöket") != null, "and back to the menu")


func _test_mistakes(kitchen: Node) -> void:
	var step: CookStep = kitchen._step
	var item: Node2D = step._items[0]
	var home := item.position
	await _follow(kitchen, [home, home + Vector2(150, -250)])
	await _wait(0.6)
	_check(step._items.has(item) and item.position.distance_to(home) < 2.0, "dropped beside the bowl it goes back")
	while kitchen._idle < 4.0:
		await get_tree().process_frame
	_check(kitchen._hand.visible, "the hand shows what to do")
	await _shot("21-hand")


## A child who does anything at all: nothing may crash or get stuck.
func _test_clumsy(recipe: Dictionary) -> void:
	seed(7)
	Nav.home()
	await _wait(0.4)
	await _tap_node("OpenKöket")
	await _wait(0.4)
	var kitchen := get_tree().current_scene
	Engine.time_scale = 4.0
	kitchen._start(recipe)
	var until := Time.get_ticks_msec() + 35000
	var at_step := -1
	var since := Time.get_ticks_msec()
	var log := ""
	while kitchen._end == null and Time.get_ticks_msec() < until:
		if kitchen._index != at_step:
			if at_step >= 0:
				log += " %s %.1fs," % [recipe["steps"][at_step]["do"], (Time.get_ticks_msec() - since) / 1000.0]
			at_step = kitchen._index
			since = Time.get_ticks_msec()
		if randf() < 0.45 and kitchen._step and not kitchen._changing:
			var path: PackedVector2Array = kitchen._step.hint()
			if not path.is_empty():
				await _follow(kitchen, path)
				continue
		# Anywhere but the home button, sometimes with a second finger, not always let go in order.
		var from := Vector2(randf_range(250, 2200), randf_range(200, 1060))
		_touch(0, from, true)
		if randf() < 0.4:
			_touch(1, Vector2(randf_range(250, 2200), randf_range(200, 1060)), true)
		for i in randi_range(0, 8):
			_drag(0, from + Vector2.from_angle(randf() * TAU) * randf_range(0, 500))
			_drag(1, from + Vector2.from_angle(randf() * TAU) * randf_range(0, 500))
			await get_tree().process_frame
		_touch(0, from, false)
		_touch(1, from, false)
		await _wait(0.03)
	_check(kitchen._end != null, "%s gets done with clumsy fingers (step %d:%s)" % [recipe["id"], kitchen._index + 1, log])
	# Leaving in the middle of things.
	for i in 12:
		kitchen._start((CookRecipes.BAKE + CookRecipes.COOK)[i % 6])
		await _wait(randf_range(0.0, 1.5))
		kitchen.go_back()
		await get_tree().process_frame
	_check(kitchen._step == null and kitchen._picker.visible, "leaving at any time is fine")
	Engine.time_scale = 1.0


func _follow(kitchen: Node, path: PackedVector2Array) -> void:
	var stage: Vector2 = kitchen._stage.position
	_touch(0, stage + path[0], true)
	await _wait(0.03)
	for i in range(1, 16):
		_drag(0, stage + kitchen._along(path, i / 15.0) if path.size() > 1 else stage + path[0])
		await _wait(0.015)
	await _wait(0.05)
	# Pouring takes a while.
	if kitchen._step and kitchen._step.options["do"] == "pour":
		await _wait(1.0)
	_touch(0, stage + path[-1], false)
	await _wait(0.08)


# --- Writing ---

## Moves a finger along a line on the paper, several steps in each frame.
func _pen(pad: WritingPad, line: PackedVector2Array, lift := true) -> void:
	var at := func(i: int) -> Vector2: return pad.global_position + pad.to_paper(line[i])
	_touch(0, at.call(0), true)
	for i in range(1, line.size()):
		_drag(0, at.call(i))
		if i % 4 == 0:
			await get_tree().process_frame
	if lift:
		_touch(0, at.call(line.size() - 1), false)
	await get_tree().process_frame


## Follows the letter on the paper to its end, a stroke at a time.
func _follow_letter(pad: WritingPad) -> void:
	for i in 12:
		await get_tree().process_frame
		if pad.path().is_empty() or pad.busy or _dones > _dones_seen:
			return
		await _pen(pad, pad.path())


## A stroke of a letter as written freehand: a little wavy.
func _freehand(letter: String, stroke: int, at: Vector2) -> PackedVector2Array:
	var line := PackedVector2Array()
	for part in LetterShapes.parts(letter):
		if part.stroke == stroke:
			line.append_array(part.points)
	for i in line.size():
		line[i] = line[i] * 0.95 + at + Vector2(sin(i * 0.15), cos(i * 0.11)) * 1.5
	return line


func _write_freehand(pad: WritingPad, letter: String, at: Vector2) -> void:
	for stroke in LetterShapes.parts(letter)[-1].stroke + 1:
		await _pen(pad, _freehand(letter, stroke, at))


var _dones := 0
var _dones_seen := 0
var _misses := 0


## Whether a letter has been finished since the last time this was asked.
func _was_done(_pad: WritingPad) -> bool:
	var done := _dones > _dones_seen
	_dones_seen = _dones
	return done


func _open_writing(title: String) -> WritingGame:
	Nav.home()
	await _wait(0.4)
	await _tap_node("Open" + title)
	await _wait(0.4)
	Input.use_accumulated_input = false
	var game := get_tree().current_scene as WritingGame
	_check(game != null, title + " opens from the menu")
	_dones_seen = _dones
	_misses = 0
	if game.pad == null:
		return game
	game.pad.letter_done.connect(func(_letter: String) -> void: _dones += 1)
	game.pad.mistake.connect(func(_count: int) -> void: _misses += 1)
	return game


func _check_picker(game: WritingGame) -> void:
	var screen := get_tree().root.get_visible_rect().grow(-10)
	var all := game.items().all(func(item: String) -> bool:
		var tile := _find("Pick_" + item) as Control
		return tile and screen.encloses(tile.get_global_rect()) and minf(tile.size.x, tile.size.y) > 140.0)
	_check(all, "all %d tiles are in view and big enough" % game.items().size())


func _test_letters() -> void:
	var game := await _open_writing("Bokstäver")
	_check_picker(game)
	_check(game.guided, "starts with help")
	await _shot("36-letters")
	await _tap_node("Pick_A")
	await _wait(2.6)
	var pad := _find("Pad") as WritingPad
	_check(pad._hand.visible, "the hand shows how")
	await _shot("37-letter-help")
	var line := pad.path()
	await _pen(pad, PackedVector2Array([Vector2(8, 120), Vector2(30, 125), Vector2(60, 128)]))
	_check(pad._progress == 0, "nothing happens outside the letter")
	line.reverse()
	await _pen(pad, line)
	_check(pad._tries[0].left.size() == 2, "from the bottom up is fine too")
	game.start("A")
	await _wait(0.2)
	line = pad.path()
	await _pen(pad, line.slice(0, line.size() / 2))
	_check(pad._progress > 10 and pad._ink.get_child_count() == 1, "half a stroke stays when she lifts the finger")
	await _shot("38-letter-half")
	await _pen(pad, line.slice(line.size() / 2 - 4))
	_check(pad._tries[0].left.size() == 2, "and she can go on from there")
	await _follow_letter(pad)
	_check(_was_done(pad), "the capital letter is done")
	await _wait(0.9)
	_check(game._small and pad._tries[0].letter == "a", "now the small one")
	# Both parts without lifting the finger.
	line = pad.path()
	await _pen(pad, line, false)
	await get_tree().process_frame
	for point in pad.path():
		_drag(0, pad.global_position + pad.to_paper(point))
		await get_tree().process_frame
	_touch(0, Vector2(1200, 900), false)
	_check(_was_done(pad), "the small letter is done in one go")
	await _wait(0.5)
	await _shot("39-letter-done")
	await _wait(1.8)
	_check(_find("Again") != null and _find("Next") != null, "again or the next one?")
	await _shot("40-letters-end")
	WritingProgress._file = null
	_check(WritingProgress.is_finished("letters", "A", true) and not WritingProgress.is_finished("letters", "A", false),
			"it's remembered, for this level")
	await _tap_node("Next")
	await _wait(0.3)
	_check(game.item == "B" and pad.is_visible_in_tree(), "B is next")
	await _tap_node("Home")
	await _wait(0.2)
	_check(_find("Pick_B") != null, "home goes to the letters first")
	_heard(["tap", "right", "done", "fanfare", "scribble"])
	_check(Sounds.tune == "letters", "it has its own tune")


func _test_letters_alone() -> void:
	var game := await _open_writing("Bokstäver")
	var pad := _find("Pad") as WritingPad
	await _tap_node("Alone")
	await _tap_node("Pick_H")
	await _wait(3.0)
	_check(not pad.is_helping() and not pad._hand.visible, "no help on her own")
	var up := _freehand("H", 0, Vector2(40, 3))
	await _pen(pad, up)
	_check(pad._tries[0].left.size() == 2 and pad.mistakes == 0, "a good stroke is accepted")
	var zigzag := PackedVector2Array()
	for i in 30:
		zigzag.append(Vector2(90 + (i % 2) * 60, 5 + i * 3))
	for i in 2:
		await _pen(pad, zigzag)
		await _wait(0.6)
	_check(pad.mistakes == 2 and not pad.is_helping(), "no help after two mistakes")
	await _pen(pad, zigzag)
	_check(pad.mistakes == 3 and pad.is_helping(), "help comes after three")
	await _wait(1.6)
	_check(pad._hand.visible, "with the hand")
	await _shot("41-letter-mistake")
	_check(absf(pad.path()[0].x - pad._left) < 8.0 and pad.strokes().is_empty(), "from the beginning, in its usual place")
	await _pen(pad, pad.path())
	_check(not pad.is_helping() and pad._tries[0].left.size() == 2, "then she's on her own again")
	for i in [1, 2]:
		await _pen(pad, _freehand("H", i, Vector2(pad._left, 0)))
	_check(_was_done(pad), "the letter is done")
	await _wait(0.9)
	await _pen(pad, PackedVector2Array([Vector2(200, 60), Vector2(202, 61)]))
	_misses = 0
	_check(pad.mistakes == 0, "a small touch isn't a mistake")
	await _write_freehand(pad, "h", Vector2(170, 2))
	_check(_was_done(pad), "the small one is done too")
	await _wait(0.4)
	await _shot("42-letter-alone")
	# Leaving in the middle of the party.
	await _tap_node("Home")
	await _wait(2.0)
	_check(_find("Pick_H") != null and _find("Again") == null, "home during the party stays at the letters")
	await _shot("43-letters-prizes")
	game = await _open_writing("Bokstäver")
	_check(not game.guided, "the level is remembered")
	_heard(["tap", "right", "done", "fanfare", "undo", "scribble"])


## Every letter in both levels, as she would do it.
func _test_all_letters(share: int) -> void:
	var game := await _open_writing("Bokstäver")
	var pad := _find("Pad") as WritingPad
	for level in [true, false]:
		game.guided = level
		for i in range(share, LetterShapes.ALPHABET.length(), TRACE_PARTS):
			var letter := LetterShapes.ALPHABET[i]
			game.start(letter)
			await _wait(0.1)
			var ends := pad.paper_width()
			_check(pad._left > 5.0 and pad._left + LetterShapes.width(letter) + 46.0 + LetterShapes.width(letter.to_lower()) < ends - 5.0,
					letter + " fits on the paper")
			for small in [false, true]:
				if small:
					await _wait(0.8)
				var written := letter.to_lower() if small else letter
				if level:
					var place: Transform2D = pad._tries[0].pose
					var number: int = pad._count
					await _follow_letter(pad)
					# The guide mustn't move under her finger, so what's written is the letter itself.
					var written_length := 0.0
					for ink: Line2D in pad._ink.get_children():
						if ink.get_meta("letter") == number:
							written_length += LetterShapes.length_of(ink.points) / pad.unit()
					var length := 0.0
					for part in LetterShapes.parts(written):
						length += LetterShapes.length_of(place * part.points)
					_check(absf(written_length - length) < 12.0 + 0.06 * length, "%s keeps its shape (%d of %d)" % [written, written_length, length])
				else:
					await _write_freehand(pad, written, pad._tries[0].pose.origin + Vector2(4, 2))
				_check(_was_done(pad) and _misses == 0, "%s %s" % [written, "with help" if level else "on her own"])
			if letter in ["M", "Å", "G", "Q", "Y", "B"]:
				await _shot("44-letter-%d-%s" % [i, "guided" if level else "alone"])


## Everything a new word in core/words.gd may have wrong.
func _check_word_list() -> void:
	var wrong: Array[String] = []
	var pictures := {}
	for word in Words.ALL:
		var art := Words.picture(word)
		if not ResourceLoader.exists(art):
			wrong.append("%s has no picture: %s" % [word, art])
		if pictures.has(art):
			wrong.append("%s and %s have the same picture" % [word, pictures[art]])
		pictures[art] = word
		if word.length() < Words.LEAST or word.length() > Words.MOST:
			wrong.append("%s should have %d to %d letters" % [word, Words.LEAST, Words.MOST])
		for letter in word:
			if letter != letter.to_lower() or not LetterShapes.has(letter) or not LetterShapes.has(letter.to_upper()):
				wrong.append("'%s' in %s can't be written" % [letter, word])
	for group: Array in Words.ALIKE:
		for word: String in group:
			if not Words.ALL.has(word):
				wrong.append("%s is in ALIKE, but isn't a word" % word)
	for problem in wrong:
		_check(false, problem)
	_check(wrong.is_empty() and Words.list().size() == Words.ALL.size(), "all %d words are fine" % Words.ALL.size())


## Every word is on one of the pages, large enough. Leaves the last page open.
func _check_word_pages(game: WritingGame) -> void:
	var screen := get_tree().root.get_visible_rect().grow(-10)
	var seen: Array[String] = []
	_check(not (_find("PreviousPage") as Control).visible, "nothing before the first page")
	for page in game.last_page() + 1:
		for word: String in game._tiles:
			var tile := _find("Pick_" + word) as Control
			seen.append(word)
			if not screen.encloses(tile.get_global_rect()) or minf(tile.size.x, tile.size.y) < 140.0:
				_check(false, word + " is in view and big enough")
		for by: int in game._arrows:
			var arrow := game._arrows[by].get_global_rect()
			if game._arrows[by].visible:
				_check(screen.encloses(arrow) and not game._pages.get_global_rect().intersects(arrow), "the arrow is in view, beside the words")
		await _shot("45-words-%d" % (page + 1))
		if page < game.last_page():
			await _tap_node("NextPage")
			await _wait(0.5)
	_check(seen == game.items(), "all %d words are on the %d pages, once each" % [seen.size(), game.last_page() + 1])
	_check(not (_find("NextPage") as Control).visible, "nothing after the last page")


## Turns to the right page, like she would.
func _tap_word(game: WritingGame, word: String) -> void:
	var page := game.items().find(word) / game.per_page()
	while game._page != page:
		await _tap_node("NextPage" if game._page < page else "PreviousPage")
		await _wait(0.45)
	await _tap_node("Pick_" + word)


func _test_words() -> void:
	_check_word_list()
	var game := await _open_writing("Ord")
	await _check_word_pages(game)
	var last := game.last_page()
	await _swipe(Vector2(1500, 500), Vector2(700, 520))
	_check(game._page == last and game._picker != null, "a swipe at the end does nothing")
	await _swipe(Vector2(700, 300), Vector2(1500, 320))
	_check(game._page == last - 1 and game._picker != null, "a swipe turns the page and opens no word")
	await _tap_word(game, "enhörning")
	await _wait(0.4)
	_check(game.item == "enhörning", "a word on the last page opens")
	game._show_word()
	await _wait(0.1)
	var screen := get_tree().root.get_visible_rect().grow(-10)
	_check(screen.encloses(game._boxes.get_child(0).get_global_rect()) and screen.encloses(game._boxes.get_child(8).get_global_rect()), "a long word fits")
	await _shot("46-word-long")
	await _tap_node("Home")
	await _wait(0.3)
	_check(game._page == last, "and home leads back to its page")
	await _tap_word(game, "sol")
	await _wait(0.4)
	var pad := _find("Pad") as WritingPad
	_check(game._view(0).letters == "s" and game._view(2).letters == "l", "the letters are shown")
	await _shot("47-word-help")
	for i in 3:
		await _follow_letter(pad)
		_check(_was_done(pad) and not game._view(i).ink.is_empty(), "letter %d is in its box" % (i + 1))
		await _wait(0.8 if i < 2 else 0.3)
	_check(game._word.text == "Sol", "the whole word is shown")
	await _shot("48-word-done")
	await _wait(2.0)
	await _tap_node("Next")
	await _wait(0.3)
	_check(game.item == game.items()[1], "the next word")
	_check(Sounds.tune == "words", "it has its own tune")


func _test_words_alone() -> void:
	var game := await _open_writing("Ord")
	var pad := _find("Pad") as WritingPad
	await _tap_node("Alone")
	await _tap_word(game, "lök")
	await _wait(0.4)
	_check(game._view(0).letters == "" and not pad.is_helping(), "no letters are shown on her own")
	var middle := pad._left
	var wrong := _freehand("o", 0, Vector2(middle, 0))
	await _pen(pad, wrong)
	_check(game._view(0).letters == "l" and not pad.is_helping(), "after a mistake the letter is shown in its box")
	await _wait(0.6)
	await _shot("49-word-mistake")
	await _pen(pad, wrong)
	await _wait(0.6)
	await _pen(pad, wrong)
	_check(pad.is_helping(), "after three she sees how to write it")
	await _follow_letter(pad)
	await _wait(0.8)
	_misses = 0
	await _write_freehand(pad, "Ö", Vector2(middle - 10, 0))
	_check(_was_done(pad) and _misses == 0, "a capital letter is fine too")
	await _wait(0.8)
	await _write_freehand(pad, "k", Vector2(middle, 0))
	await _wait(0.4)
	await _shot("50-word-alone")
	_check(game._word.text == "Lök", "the word is done")
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.3)
	_check(_find("Pick_lök") != null, "the back button goes to the words")
	_check(WritingProgress.is_finished("words", "lök", false), "it's remembered")
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.4)
	_check(_find("OpenOrd") != null, "and then to the menu")
	_check(Sounds.tune == "meadow", "with the menu's tune")


func _test_words_capitals() -> void:
	Settings.capitals = true
	var words := await _open_writing("Ord")
	for page in words.last_page() + 1:
		_check_capitals("the words, page %d" % (page + 1))
		words._turn(1)
		await _wait(0.4)
	for word in words.items():
		words.start(word)
		words._show_word()
		await _wait(0.05)
		_check_capitals("the word " + word)
		if word == "stjärna":
			_check(words._view(0).letters == "S", "the letters to write are capitals too")
			await _shot("46-word-capitals")
	Settings.capitals = false


## Capitals and small letters are both fine, whatever the grown-ups have chosen.
func _test_words_both(capitals: bool) -> void:
	Settings.capitals = capitals
	var game := await _open_writing("Ord")
	var pad := _find("Pad") as WritingPad
	await _tap_node("Alone")
	for written: String in ["sked", "SKED", "visp", "VISP", "hjärta"]:
		await _tap_word(game, written.to_lower())
		await _wait(0.4)
		_misses = 0
		for i in written.length():
			_check(game._index == i and not pad.busy, "letter %d of %s is next" % [i + 1, written])
			await _write_freehand(pad, written[i], Vector2(pad._left, 0))
			for wait in 40:
				if pad.busy:
					break
				await _wait(0.05)
			var strokes := LetterShapes.parts(written[i])[-1].stroke + 1
			_check(_was_done(pad) and _misses == 0 and pad.strokes().size() == strokes, "%s in %s" % [written[i], written])
			if i < written.length() - 1:
				await _wait(0.75)
		if written == "sked":
			await _shot("51-word-small-" + ("capitals" if capitals else "mixed"))
		await _tap_node("Home")
		await _wait(0.3)
	Settings.capitals = false


func _test_numbers() -> void:
	var game := await _open_writing("Siffror")
	_check_picker(game)
	await _shot("60-numbers")
	await _tap_node("Pick_4")
	await _wait(2.2)
	var pad := _find("Pad") as WritingPad
	_check(pad._hand.visible and game._things.count == 4, "the hand shows how, beside four things")
	await _shot("61-number-help")
	for i in 3:
		await _follow_letter(pad)
		_check(_was_done(pad), "the digit is done, time %d" % (i + 1))
		await _wait(0.7 if i < 2 else 0.3)
	await _shot("62-number-done")
	await _wait(1.9)
	await _tap_node("Next")
	await _wait(0.3)
	_check(game.item == "5", "5 is next")
	_check(WritingProgress.is_finished("numbers", "4", true), "it's remembered")
	_check(Sounds.tune == "numbers", "it has its own tune")
	for digit in LetterShapes.DIGITS:
		game.start(digit)
		await _wait(0.1)
		_check(pad._left > 5.0 and pad._left + 3 * LetterShapes.width(digit) + 56.0 < pad.paper_width() - 5.0, digit + " fits three times")
		await _follow_letter(pad)
		_check(_was_done(pad), digit + " with help")
	game.start("9")
	await _wait(0.1)
	await _shot("63-number-nine")


func _test_numbers_own(level: bool) -> void:
	var game := await _open_writing("Siffror")
	var pad := _find("Pad") as WritingPad
	# Other people's digits, small and low on the paper, without following the guide.
	game.guided = level
	for digit: String in People.DIGITS:
		for shape: String in People.DIGITS[digit]:
			game.start(digit)
			await _wait(0.1)
			var last := -1
			var strokes: Array[PackedVector2Array] = []
			for part in LetterShapes._read(shape):
				if part.stroke != last:
					strokes.append(PackedVector2Array())
				last = part.stroke
				strokes[-1].append_array(part.points)
			for stroke in strokes:
				await _pen(pad, Transform2D(0.0, Vector2.ONE * 0.6, 0.0, Vector2(pad._left + 25, 55)) * stroke)
			if digit == "5" and shape == People.DIGITS["5"][1]:
				await _shot("63-number-own-%s" % ("guided" if level else "alone"))
			await _wait_for(pad)
			_check(_was_done(pad) and _misses == 0, "%s written as %s, %s" % [digit, shape, "with help" if level else "on her own"])


## Digits that end too early: each is either right or goes away by itself, and never just stays there.
## An A the way many children make it: an upside down V in one go, and then the bar, wherever it lands.
func _test_letters_bar() -> void:
	var game := await _open_writing("Bokstäver")
	var pad := _find("Pad") as WritingPad
	for guided in [false, true]:
		game.guided = guided
		var how := "with help" if guided else "on her own"
		for y: float in [38.0, 50.0, 62.0, 74.0, 86.0]:
			game.start("A")
			await _wait(0.1)
			_misses = 0
			var place := Transform2D(0.0, Vector2(pad._left + 6, 4))
			await _pen(pad, place * PackedVector2Array([Vector2(0, 100), Vector2(36, 0), Vector2(74, 98)]))
			await _wait(2.4)
			_check(pad.strokes().size() == 1 and pad._tries[0].left.size() == 1, "the upside down V stays, %s" % how)
			await _pen(pad, place * PackedVector2Array([Vector2(36 - y * 0.36 - 10, y), Vector2(36 + y * 0.36 + 12, y + 3)]))
			await _wait(1.0)
			_check(_was_done(pad) and _misses == 0, "an A with its bar at %d is done, %s" % [y, how])
	game.guided = false
	game.start("A")
	await _wait(0.1)
	await _pen(pad, Transform2D(0.0, Vector2(pad._left + 6, 4)) * PackedVector2Array([Vector2(0, 100), Vector2(36, 0), Vector2(74, 98)]))
	var zigzag := PackedVector2Array()
	for i in 30:
		zigzag.append(Vector2(pad._left + 90 + (i % 2) * 60, 5 + i * 3))
	for i in 3:
		await _pen(pad, zigzag)
		await _wait(0.6)
	_check(pad.is_helping() and pad.strokes().size() == 1, "when help comes, the upside down V is still there")
	var road := LetterTry._bounds(pad.path())
	_check(road.size.x > 30 and road.size.y < 12, "and it's the bar that's shown")
	await _wait(1.2)
	await _shot("41-letter-bar-help")
	await _pen(pad, pad.path())
	await _wait(1.0)
	_check(_was_done(pad), "with the bar, the A is done")


func _test_half_done() -> void:
	var game := await _open_writing("Siffror")
	var pad := _find("Pad") as WritingPad
	game.guided = false
	for digit in ["6", "0", "2", "3", "5", "8", "9"]:
		var results := ""
		for share: float in [0.45, 0.6, 0.7, 0.8, 0.88, 0.95]:
			game.start(digit)
			await _wait(0.1)
			var line := _freehand(digit, 0, Vector2(pad._left + 4, 2))
			await _pen(pad, line.slice(0, int(line.size() * share)))
			Engine.time_scale = 5.0
			await _wait(3.2)
			Engine.time_scale = 1.0
			var is_gone: bool = pad.mistakes == 1 and pad._ink.get_child_count() == 0 and pad._strokes.is_empty()
			var is_right: bool = game._count == 1 and pad.mistakes == 0
			# The roof of the 5 is another line, so there it may wait.
			var waits: bool = digit == "5" and pad.mistakes == 0 and pad._ink.get_child_count() == 1
			results += " %d%% %s," % [share * 100, "right" if is_right else ("gone" if is_gone else ("waits" if waits else "STUCK"))]
			if share == 0.8:
				await _shot("66-half-" + digit)
		_check(not results.contains("STUCK"), "%s ending early:%s" % [digit, results])


func _test_numbers_alone() -> void:
	var game := await _open_writing("Siffror")
	var pad := _find("Pad") as WritingPad
	await _tap_node("Alone")
	for digit in LetterShapes.DIGITS:
		for way in DigitReader.ways(digit):
			game.start(digit)
			await _wait(0.1)
			await _write_freehand(pad, way, Vector2(pad._left + 4, 2))
			await _wait_for(pad)
			_check(_was_done(pad) and _misses == 0, way + " on her own")
	# One after the other, as fast as she can.
	for digit in ["4", "1", "5", "7", "9"]:
		game.start(digit)
		await _wait(0.1)
		var left: float = pad._left
		for time in 3:
			await _write_freehand(pad, digit, Vector2(left + time * (LetterShapes.width(digit) + 28.0), 2))
			await _wait(0.12)
		await _wait(1.0)
		_check(game._count == 3 and _misses == 0, "%s three times without waiting (%d)" % [digit, game._count])
	# The L of a 4 isn't the beginning of a 3, and the guide always has room on the paper.
	for wrong: Array in [["3", "4", Vector2(0, 0), 1.0], ["3", "4", Vector2(20, -25), 0.6], ["4", "3", Vector2(10, 60), 0.6], ["8", "7", Vector2(0, -20), 0.8], ["4", "1", Vector2(0, -20), 0.6]]:
		game.start(wrong[0])
		await _wait(0.1)
		for i in 6:
			if pad.is_helping():
				break
			var stroke := _freehand(wrong[1], 0, Vector2.ZERO)
			await _pen(pad, Transform2D(0.0, Vector2.ONE * wrong[3], 0.0, Vector2(pad._left, 0) + wrong[2]) * stroke)
			await _wait(0.3)
		if not pad.is_helping():
			pad._idle = 20.0
			await _wait(0.1)
		var road := LetterTry._bounds(pad.path()) if pad.is_helping() else Rect2()
		_check(LetterTry.paper.encloses(road), "%s written as %s: the guide is on the paper (%s, %s)" % [wrong[0], wrong[1], pad.is_helping(), road])
	await _shot("67-guide-on-paper")
	game.start("3")
	await _wait(0.1)
	var line := PackedVector2Array()
	for i in 30:
		line.append(Vector2(90 + (i % 2) * 60, 5 + i * 3))
	for i in 3:
		_check(not pad.is_helping(), "no help after %d mistakes" % i)
		await _pen(pad, line)
		await _wait(0.6)
	_check(pad.mistakes == 3 and pad.is_helping(), "help comes after three")
	await _wait(0.6)
	await _shot("64-number-mistake")


## Until the digit is taken as finished: it waits a moment when there can be more.
func _wait_for(pad: WritingPad) -> void:
	for i in 25:
		if pad.busy or _dones > _dones_seen:
			return
		await _wait(0.1)


## Writes a whole number in the boxes.
func _answer(pad: WritingPad, number: String) -> void:
	for i in number.length():
		if i > 0:
			await _wait(0.6)
		_dones_seen = _dones
		await _write_freehand(pad, number[i], Vector2(pad._left + 3, 2))
		await _wait_for(pad)
		_dones_seen = _dones


func _sum(numbers: Array[int], signs: Array[String], gap: int) -> Sum:
	var sum := Sum.new(numbers, signs)
	sum.gap = gap
	return sum


func _ask_sum(game: WritingGame, sum: Sum) -> void:
	game._sums[game._at] = sum
	game._ask()
	await _wait(0.1)


func _test_sums() -> void:
	var game := await _open_writing("Räkna")
	_check_picker(game)
	await _shot("65-sums")
	await _tap_node("Pick_small")
	await _wait(0.3)
	var pad := _find("Pad") as WritingPad
	var picture := _find("Picture") as SumPicture
	_check(picture.is_visible_in_tree() and game._digits.visible, "there's a picture to count, and the digits")
	_check(game.sum().gap == 2, "the first question has no gap")
	await _ask_sum(game, _sum([3, 4], ["+"], 1))
	_check(game.answer() == "4" and picture.targets.size() == 4, "3 + _ = 7")
	await _shot("66-sum-gap")
	await _answer(pad, "8")
	_check(game._digit == 0 and game._wrong == 1, "8 is wrong")
	await _shot("67-sum-wrong")
	await _wait(1.4)
	_check(picture.is_counting(), "the picture is counted for her")
	await _wait(1.6)
	await _shot("68-sum-counted")
	_check(not pad.busy and not pad.is_helping(), "and she can try again")
	await _answer(pad, "4")
	_check(game._digit == 1 and not game._boxes[0].get_child(0).ink.is_empty(), "4 is right, and in the box")
	await _wait(0.4)
	await _shot("69-sum-right")
	await _wait(1.2)
	_check(game._at == 1, "the next question")
	for i in range(1, Sum.ROUND):
		var number: String = game.answer()
		await _answer(pad, number)
		_check(game._digit == number.length(), "%s: %s" % [game.sum().text(), number])
		if i < Sum.ROUND - 1:
			await _wait(1.6)
	await _wait(2.3)
	_check(_find("Again") != null and _find("Next") != null, "the round is over after five")
	await _shot("70-sums-end")
	_check(WritingProgress.is_finished("sums", "small", true), "it's remembered")
	_heard(["tap", "right", "done", "fanfare", "undo", "pop"])
	_check(Sounds.tune == "sums", "it has its own tune")
	await _tap_node("Next")
	await _wait(0.3)
	_check(game.item == "teens", "the next level")


func _test_sums_alone() -> void:
	var game := await _open_writing("Räkna")
	var pad := _find("Pad") as WritingPad
	var picture := _find("Picture") as SumPicture
	await _tap_node("Alone")
	await _tap_node("Pick_tens")
	await _wait(0.3)
	_check(not picture.is_visible_in_tree() and not game._digits.visible, "no picture and no digits on her own")
	await _ask_sum(game, _sum([52, 27], ["-"], 2))
	await _shot("71-sum-alone")
	await _answer(pad, "3")
	_check(game._wrong == 1, "3 is wrong")
	await _wait(1.3)
	_check(picture.is_visible_in_tree() and not picture.is_counting(), "then the picture comes")
	_check(picture.targets.size() == 2 + 5, "two sticks and five cubes are left")
	await _shot("72-sum-alone-picture")
	await _answer(pad, "2")
	await _wait(0.6)
	_check(game._digit == 1, "2 is right")
	# Nothing that looks like a digit.
	var scribble := PackedVector2Array()
	for i in 40:
		scribble.append(Vector2(60 + i * 2, 50 + 30 * sin(i * 0.9)))
	await _pen(pad, scribble)
	_check(game._unread == 1 and game._wrong == 1 and game._digits.visible, "what can't be read isn't a wrong answer, but shows the digits")
	await _pen(pad, scribble)
	await _pen(pad, scribble)
	await _wait(0.3)
	_check(pad.is_helping() and game._view().letters == "5", "after three she's shown how to write it")
	await _shot("73-sum-shown")
	await _follow_letter(pad)
	_check(game._digit == 2, "and the question is done")
	await _wait(1.6)
	_check(game._at == 1 and not picture.is_visible_in_tree(), "the next one has no picture again")
	await _ask_sum(game, _sum([64, 36], ["+"], 2))
	await _shot("74-sum-hundred")
	await _answer(pad, "100")
	_check(game._digit == 3, "100 has three digits")
	await _wait(1.6)
	await _ask_sum(game, _sum([20, 27], ["+"], 2))
	for digit in "47":
		await _write_freehand(pad, digit, Vector2(40, 2))
		await _wait(0.1)
	await _wait(1.0)
	_check(game._digit == 2 and game._wrong == 0 and game._unread == 0, "47 without waiting (%d)" % game._digit)
	# A 6 that ends too early goes away by itself.
	await _wait(1.6)
	await _ask_sum(game, _sum([3, 3], ["+"], 2))
	var six := _freehand("6", 0, Vector2(pad._left, 0))
	await _pen(pad, six.slice(0, six.size() / 2))
	_check(not pad.busy and pad._ink.get_child_count() == 1, "half a 6 isn't an answer")
	await _wait(3.0)
	_check(game._unread == 1 and pad._ink.get_child_count() == 0, "and doesn't stay")
	# Halfway through a 4, and then nothing.
	await _wait(1.6)
	await _ask_sum(game, _sum([20, 20], ["+"], 2))
	await _pen(pad, _freehand("4", 0, Vector2(pad._left, 0)))
	_check(not pad.busy and pad._reader.begun, "it waits for the rest")
	pad._idle = 20.0
	await _wait(0.1)
	_check(game._unread == 1 and not pad._reader.begun, "but not forever")
	await _tap_node("Home")
	await _wait(1.0)
	_check(_find("Pick_tens") != null, "home goes to the levels")


## The rules for the questions, how they look, and one whole round.
func _test_sum_level(level: String) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var game := await _open_writing("Räkna")
	var pad := _find("Pad") as WritingPad
	var picture := _find("Picture") as SumPicture
	game.start(level)
	await _wait(0.1)
	var right := true
	var fits := true
	var varied := true
	var counted := true
	var seen := {}
	for n in 300:
		var alone := n % 2 == 1
		var sums := Sum.make_round(level, alone, random)
		var gaps := 0
		var signs := {}
		for sum in sums:
			gaps += int(sum.gap < sum.numbers.size())
			for sign in sum.signs:
				signs[sign] = true
			seen[sum.text()] = true
			right = right and _is_right(sum, level, alone)
			picture.show_sum(sum)
			var worth := 0
			for thing in picture.targets:
				worth += thing.worth
			counted = counted and worth == sum.answer()
			for i in picture.things.size():
				fits = fits and Rect2(Vector2.ONE * -2, picture.size + Vector2.ONE * 4).encloses(picture.things[i].place)
		varied = varied and gaps == Sum.GAPS and signs.size() == 2 and sums.size() == Sum.ROUND
	_check(right, "all sums are right, and of the right size")
	_check(varied, "each round has both signs and two gaps")
	_check(counted, "counting the picture gives the answer")
	_check(fits and picture.size.x > 800.0, "everything fits in the picture")
	print("  %d different questions, such as %s" % [seen.size(), ", ".join(seen.keys().slice(0, 12))])
	# The widest ones.
	for sum: Sum in [_sum([64, 36], ["+"], 1), _sum([100, 45], ["-"], 0)] if level == "tens" else [Sum.make_round(level, true, random)[0]]:
		await _ask_sum(game, sum)
		_check(game._line.get_combined_minimum_size().x <= game.WIDE - 2.0 * game.EDGE + 4.0, sum.text() + " fits")
		await _shot("75-sum-%s-%d" % [level, sum.gap])
	game.start(level)
	await _wait(0.1)
	for i in Sum.ROUND:
		var number: String = game.answer()
		if i == 2:
			picture.count()
			await _wait(0.9)
			await _shot("76-sum-%s-count" % level)
		await _answer(pad, number)
		_check(game._digit == number.length() and game._wrong == 0 and game._unread == 0, "%s: %s" % [game.sum().text(), number])
		if i < Sum.ROUND - 1:
			await _wait(1.6)
	await _wait(2.3)
	_check(WritingProgress.is_finished("sums", level, true), "the round is finished")


func _is_right(sum: Sum, level: String, alone: bool) -> bool:
	var a := sum.numbers[0]
	var b := sum.numbers[1]
	var largest := maxi(a, sum.result)
	var works: bool = {"+": a + b == sum.result, "-": a - b == sum.result, "·": a * b == sum.result, "/": b > 0 and a == b * sum.result}[sum.signs[0]]
	var passes := a % 10 + b % 10 >= 10 if sum.signs[0] == "+" else a % 10 < b % 10
	match level:
		"small": return works and largest <= 10 and sum.result >= 0
		"teens": return works and largest > 10 and largest <= 20 and sum.result >= 1 and (alone or not passes)
		"tens": return works and largest > 20 and largest <= 100 and sum.result >= 10 and (alone or not passes)
		"times": return works and b <= 5 and largest <= 25
	var first := a + (b if sum.signs[0] == "+" else -b)
	return first >= 0 and first <= 10 and sum.result >= 0 and sum.result <= 10 \
			and sum.result == first + (sum.numbers[2] if sum.signs[1] == "+" else -sum.numbers[2])


func _menu_page() -> int:
	return roundi(get_tree().current_scene.get("_scroll"))


func _things(kind: MeadowThing.Kind) -> Array[MeadowThing]:
	return Meadow.things.filter(func(thing: MeadowThing) -> bool: return thing.kind == kind)


func _swipe(from: Vector2, to: Vector2, steps := 12, pause := 0.0) -> void:
	_touch(0, from, true)
	for i in range(1, steps + 1):
		_drag(0, from.lerp(to, i / float(steps)))
		await get_tree().process_frame
	if pause:
		await _wait(pause)
	_touch(0, to, false)
	await _wait(0.5)


func _hold_and_move(from: Vector2, to: Vector2, shot_name := "") -> void:
	_touch(0, from, true)
	await _wait(0.4)
	for i in range(1, 16):
		_drag(0, from.lerp(to, i / 15.0))
		await get_tree().process_frame
	await _wait(0.5)
	if shot_name:
		await _shot(shot_name)
	_touch(0, to, false)
	await _wait(0.05)


func _test_drawing() -> void:
	var canvas := await _open_drawing_game(true)
	if canvas == null:
		return

	await _stroke(canvas, func(t: float) -> Vector2: return Vector2(150 + 1100 * t, 300 + 150 * sin(t * 12)))
	_check(_pixel(canvas, 150, 300).is_equal_approx(Color("e5383b")), "red stroke is painted")
	await _tap_node("Color_6")
	await _tap_node("Size_2")
	await _stroke(canvas, func(t: float) -> Vector2: return Vector2(200 + 900 * t, 620))
	_check(_pixel(canvas, 650, 620).is_equal_approx(Color("2356e8")), "thick blue stroke is painted")

	await _tap_node("Undo")
	await _wait(0.2)
	_check(_pixel(canvas, 650, 620).is_equal_approx(Color.WHITE), "undo removes last stroke")
	_check(_pixel(canvas, 150, 300).is_equal_approx(Color("e5383b")), "undo keeps earlier stroke")

	await _tap_node("Tool_eraser")
	await _stroke(canvas, func(t: float) -> Vector2: return Vector2(100 + 100 * t, 300))
	_check(_pixel(canvas, 150, 300).is_equal_approx(Color.WHITE), "eraser works")

	await _tap_node("Tool_stamp")
	for i in 12:
		await _tap_node(["Stamp_heart", "Stamp_star", "Stamp_flower", "Stamp_sun", "Stamp_rainbow",
				"Stamp_butterfly", "Stamp_cat", "Stamp_dog", "Stamp_fish", "Stamp_house",
				"Stamp_car", "Stamp_crown"][i])
		await _tap_node("Size_1")
		await _tap_page(canvas, Vector2(180 + 215 * (i % 6), 640 + 220 * (i / 6)))
	_check(not _pixel(canvas, 180, 660).is_equal_approx(Color.WHITE), "stamp is painted")
	await _shot("2-drawing")

	await _tap_node("NewPage")
	await _tap_node("Tool_brush")
	await _tap_node("Color_3")
	await _shot("3-brush")
	await _two_fingers(canvas)
	_check(_pixel(canvas, 300, 500).is_equal_approx(Color("38b000"))
			and _pixel(canvas, 900, 500).is_equal_approx(Color("38b000")), "two fingers draw at once")
	_heard(["tap", "scribble", "stamp", "undo", "paper"])
	await _wait(0.6)
	_check(not Sounds._loops["scribble"].playing, "the scribbling stops with the finger")


func _test_colors() -> void:
	var canvas := await _open_drawing_game()
	if canvas == null:
		return
	var line := func(y: float) -> Callable:
		return func(t: float) -> Vector2: return Vector2(150 + 1100 * t, y + 60 * sin(t * 9))

	await _tap_node("Tool_glitter")
	await _tap_node("Color_8")
	await _tap_node("Size_2")
	await _stroke(canvas, line.call(180.0))
	var base := 0
	var sparkles := 0
	for x in range(690, 710):
		for y in range(120, 240):
			var c := canvas.image.get_pixel(x, y)
			if c.is_equal_approx(Color("ff70a6")):
				base += 1
			elif not c.is_equal_approx(Color.WHITE) or y in range(170, 190):
				sparkles += 1
	_check(base > 200 and sparkles > 60, "glitter has colour and sparkles (%d / %d)" % [base, sparkles])

	await _tap_node("Tool_neon")
	await _tap_node("Color_6")
	await _stroke(canvas, func(t: float) -> Vector2: return Vector2(150 + 1100 * t, 440))
	_check(_pixel(canvas, 700, 440).get_luminance() > 0.8, "neon has a bright core")
	var glow := _pixel(canvas, 700, 480)
	_check(glow.b > 0.9 and glow.r < 0.75, "neon glows around the core")
	_check(_pixel(canvas, 700, 560).is_equal_approx(Color.WHITE), "the glow fades out")

	await _tap_node("OpenBoard")
	await _wait(0.2)
	await _shot("6-board")
	await _tap(Vector2(60, 540))
	await _wait(0.1)
	_check(_find("ColorBoard") == null, "tapping outside closes the colour board")
	await _tap_node("OpenBoard")
	await _tap_node("Board_45")
	await _wait(0.1)
	_check(_find("ColorBoard") == null and canvas.tool == PaintCanvas.Tool.NEON,
			"picking from the board closes it and keeps the neon brush")
	await _tap_node("Size_1")
	await _stroke(canvas, line.call(650.0))
	await _tap_node("Tool_brush")
	await _tap_node("OpenBoard")
	await _tap_node("Board_24")
	await _wait(0.1)
	await _stroke(canvas, func(t: float) -> Vector2: return Vector2(150 + 1100 * t, 780))
	_check(_pixel(canvas, 700, 780).is_equal_approx(ColorBoard.all_colors()[24]), "board colour is painted")
	await _tap_node("Tool_glitter")
	await _tap_node("Color_7")
	await _stroke(canvas, line.call(890.0))
	await _tap_page(canvas, Vector2(1340, 100))
	var tap_sparkles := 0
	for x in range(1328, 1353):
		for y in range(88, 113):
			if not canvas.image.get_pixel(x, y).is_equal_approx(Color("8338ec")):
				tap_sparkles += 1
	_check(tap_sparkles > 80, "a single tap glitters too (%d)" % tap_sparkles)
	await _tap_node("Tool_neon")
	await _tap_page(canvas, Vector2(1340, 200))
	_check(_pixel(canvas, 1340, 200).get_luminance() > 0.8 and _pixel(canvas, 1340, 218).r < 0.9,
			"a single tap glows too")
	await _shot("7-effects")
	if _shots:
		canvas.image.get_region(Rect2i(1240, 40, 200, 220)).save_png(_shots.path_join("8-taps.png"))
	_check(Meadow.layer < 0, "meadow is behind the game")


func _test_gallery() -> void:
	var canvas := await _open_drawing_game()
	if canvas == null:
		return
	var before := DrawingStore.list().size()
	_check(before == 0 or _part == "all", "starts with an empty test gallery")
	_wipe()

	await _tap_node("Tool_stamp")
	await _tap_page(canvas, Vector2(180, 640))
	await _tap_node("Save")
	await _wait(0.3)
	_check(DrawingStore.list().size() == 1, "save button saves one drawing")
	await _tap_node("Save")
	_check(DrawingStore.list().size() == 1, "saving again doesn't make a copy")
	var saved_pixel := _pixel(canvas, 180, 660)

	await _tap_node("NewPage")
	await _wait(0.2)
	_check(_pixel(canvas, 180, 660).is_equal_approx(Color.WHITE), "new page is empty")
	_check((_find("Undo") as Button).disabled, "nothing to undo on a new page")
	await _tap_node("Tool_brush")
	await _tap_node("Color_3")
	await _two_fingers(canvas)

	await _tap_node("OpenGallery")
	await _wait(0.4)
	await _shot("4-gallery")
	_check(DrawingStore.list().size() == 2, "opening the gallery autosaves")
	var gallery := _find("Gallery") as DrawingGallery
	gallery.picked.emit(DrawingStore.list()[1])
	await _wait(0.3)
	_check(_pixel(canvas, 180, 660).is_equal_approx(saved_pixel), "saved drawing reopens intact")

	# Android sends this when the app goes to the background.
	await _tap_node("Color_0")
	await _stroke(canvas, func(t: float) -> Vector2: return Vector2(200 + 900 * t, 80))
	_check(_pixel(canvas, 180, 660).is_equal_approx(saved_pixel), "drawing on a reopened picture keeps it")
	await _shot("5-reopened")
	get_tree().current_scene.notification(NOTIFICATION_APPLICATION_PAUSED)
	var reread := DrawingStore.load_picture(DrawingStore.list()[1])
	_check(reread.get_pixel(650, 80).is_equal_approx(Color("e5383b")), "pausing the app autosaves")

	await _tap_node("OpenGallery")
	await _wait(0.3)
	var trash := _find_trash()
	var at := trash.get_global_rect().get_center()
	_touch(0, at, true)
	await _wait(0.3)
	_touch(0, at, false)
	await _wait(0.2)
	_check(DrawingStore.list().size() == 2, "short press on trash does nothing")
	_touch(0, at, true)
	await _wait(1.8)
	_touch(0, at, false)
	_check(DrawingStore.list().size() == 1, "long press on trash deletes")
	_heard(["done", "crumple"])

	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.3)
	_check(_find("Gallery") == null, "back closes gallery")
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.4)
	_check(_find("OpenRita") != null, "back returns to menu")


func _two_fingers(canvas: PaintCanvas) -> void:
	_touch(0, _screen(canvas, Vector2(300, 300)), true)
	_touch(1, _screen(canvas, Vector2(900, 300)), true)
	for i in 20:
		_drag(0, _screen(canvas, Vector2(300, 300 + i * 20)))
		_drag(1, _screen(canvas, Vector2(900, 300 + i * 20)))
		await get_tree().process_frame
	_touch(0, _screen(canvas, Vector2(300, 680)), false)
	_touch(1, _screen(canvas, Vector2(900, 680)), false)
	await _wait(0.2)


func _check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "  FAIL  ", what)
	if not ok:
		_failures += 1


func _find(node_name: String) -> Node:
	return get_tree().current_scene.find_child(node_name, true, false)


func _find_trash(from: Node = get_tree().current_scene) -> Control:
	if from.has_meta("id"):
		return from as Control
	for child in from.get_children():
		var hit := _find_trash(child)
		if hit:
			return hit
	return null


## Reads the paper as shown on screen, and checks that the copy used for saving agrees.
func _pixel(canvas: PaintCanvas, x: int, y: int) -> Color:
	var shown := canvas._viewport.get_texture().get_image().get_pixel(x, y)
	var kept := canvas.image.get_pixel(x, y)
	if not shown.is_equal_approx(kept):
		_check(false, "paper shows %s but would save %s" % [shown.to_html(), kept.to_html()])
	return shown


func _screen(canvas: PaintCanvas, page: Vector2) -> Vector2:
	var rect := canvas._page_rect()
	return canvas.global_position + rect.position + page * rect.size / Vector2(PaintCanvas.PAGE_SIZE)


## She can always get away from "again or the next one?".
func _check_end_home(picker: String) -> void:
	_check(_find("Again") != null and _find("Home") != null, "there's a home button at the end")
	await _tap_node("Home")
	await _wait(0.4)
	_check(_find("Again") == null and _find(picker) != null, "it leads to what there is to choose from")


func _tap_node(node_name: String) -> void:
	var control := _find(node_name) as Control
	if control == null:
		_check(false, "find button " + node_name)
		return
	await _tap(control.get_global_rect().get_center())


func _tap_page(canvas: PaintCanvas, page: Vector2) -> void:
	await _tap(_screen(canvas, page))


func _tap(at: Vector2) -> void:
	_touch(0, at, true)
	await _wait(0.05)
	_touch(0, at, false)
	await _wait(0.1)


func _stroke(canvas: PaintCanvas, path: Callable) -> void:
	_touch(0, _screen(canvas, path.call(0.0)), true)
	for i in range(1, 31):
		_drag(0, _screen(canvas, path.call(i / 30.0)))
		await get_tree().process_frame
	_touch(0, _screen(canvas, path.call(1.0)), false)
	await _wait(0.2)


func _touch(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = get_tree().root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)


func _drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = get_tree().root.get_final_transform() * at
	Input.parse_input_event(event)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _shot(shot_name: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(_shots.path_join(shot_name + ".png"))


func _wipe() -> void:
	for id in DrawingStore.list():
		DrawingStore.delete(id)


func _wipe_puzzles() -> void:
	for file in StencilStore.list():
		DirAccess.remove_absolute(StencilStore.path(file))
		DirAccess.remove_absolute(StencilStore.small_path(file))
	DirAccess.remove_absolute(PuzzleStore.save_path)
	PuzzleStore.save_path = PuzzleStore.save_path


# --- Reading ---

func _draw_line(path: Array[Vector2], finger := 0) -> void:
	_touch(finger, path[0], true)
	await _wait(0.03)
	for i in range(1, path.size()):
		for step in 8:
			_drag(finger, path[i - 1].lerp(path[i], (step + 1) / 8.0))
			await get_tree().process_frame
	_touch(finger, path[-1], false)
	await _wait(0.05)


func _card(board: MatchBoard, word: String, is_picture: bool) -> Vector2:
	for card in board.cards:
		if card.word == word and card.is_picture == is_picture:
			return card.get_global_rect().get_center()
	return Vector2.ZERO


## The longest words of all together, in small letters and in capitals.
func _check_long_words(board: MatchBoard) -> void:
	var longest: Dictionary[String, String] = {}
	for word: String in Words.list().slice(-6):
		longest[word] = Words.picture(word)
	for capitals: bool in [false, true]:
		Settings.capitals = capitals
		var apart := true
		var smallest := 999
		for i in 200:
			board.deal(longest, true)
			for card in board.cards:
				if not card.is_picture:
					smallest = mini(smallest, (card.get_child(0) as Label).get_theme_font_size("font_size"))
				for other in board.cards:
					apart = apart and (other == card or not Rect2(other.position, other.size).intersects(Rect2(card.position, card.size)))
		_check(apart and smallest >= 50, "the longest words fit beside each other%s, %d high" % [" in capitals" if capitals else "", smallest])
		await _wait(0.1)
		await _shot("82-reading-longest" + ("-capitals" if capitals else ""))
	Settings.capitals = false


func _test_reading(guided: bool) -> void:
	var script: GDScript = load("res://games/reading/reading.gd")
	for level: String in script.LEVELS:
		for i in 30:
			var some: Array[String] = script.pick(level)
			var letters := {}
			for word in some:
				letters[word[0]] = true
				for other in some:
					if other != word and Words.are_alike(word, other):
						_check(false, "%s and %s aren't on the same board" % [word, other])
			var different := some.duplicate()
			different.sort()
			_failures += 0 if some.size() == script.LEVELS[level][0] and different.all(func(word: String) -> bool: return different.count(word) == 1) else 1
			if level == "short" and letters.size() < some.size():
				_check(false, "short words begin with different letters: " + ", ".join(some))
	var game := await _open_writing("Läsa")
	await _shot("80-reading-levels")
	await _tap_node("Guided" if guided else "Alone")
	for level: String in script.LEVELS:
		await _tap_node("Pick_" + level) if level == "short" else game.start(level)
		for round_number in 3:
			await _wait(0.2)
			var board: MatchBoard = game.board
			var count: int = script.LEVELS[level][0]
			_check(board.cards.size() == count * 2, "%s %d has %d pairs" % [level, round_number + 1, count])
			var screen := get_tree().root.get_visible_rect()
			for card in board.cards:
				if not screen.encloses(card.get_global_rect()):
					_check(false, card.name + " is on the screen")
				for other in board.cards:
					if other != card and other.get_global_rect().intersects(card.get_global_rect()):
						_check(false, "%s isn't on top of %s" % [card.name, other.name])
			_check(board.cards.all(func(card: MatchBoard.Card) -> bool: return not card.is_picture or card.letter.visible == guided),
					"first letters are " + ("shown" if guided else "hidden"))
			var colors := {}
			for card in board.cards:
				colors[card.color] = card.word
			_check(colors.size() == count and board.cards.all(func(card: MatchBoard.Card) -> bool: return colors[card.color] == card.word),
					"every pair has its own colour")
			var on_board: Array[String] = []
			for card in board.cards:
				if card.is_picture:
					on_board.append(card.word)
			if round_number == 0:
				# To the wrong picture, to nothing, and to another word.
				for i in 3:
					await _draw_line([_card(board, on_board[0], false), _card(board, on_board[1], true)])
				_check(board.cards.all(func(card: MatchBoard.Card) -> bool: return card.line == null), "a wrong picture doesn't count")
				for card in board.cards:
					if card.is_picture and card.word == on_board[0]:
						_check(card.letter.visible, "after three mistakes the first letter is shown")
				await _draw_line([_card(board, on_board[0], false), Vector2(1120, 1040)])
				await _draw_line([_card(board, on_board[0], false), _card(board, on_board[1], false)])
				_check(board.cards.all(func(card: MatchBoard.Card) -> bool: return card.line == null) and board._wrong.size() == 1,
						"ending nowhere isn't a mistake")
				await _wait(0.4)
				_check(board._lines.get_child_count() == 0, "and the lines go away")
			for i in on_board.size():
				var from := _card(board, on_board[i], false)
				var to := _card(board, on_board[i], true)
				if i % 2:
					# From the picture to the word, past all the others.
					await _draw_line([to, Vector2(2200, 20), Vector2(1130, 1060), _card(board, on_board[0], true), Vector2(1120, 60), from])
				else:
					await _draw_line([from, Vector2(1100, 1000), Vector2(1150, 80), to])
				if i == 2 and round_number == 0:
					await _shot("81-reading-%s-%s" % [level, "guided" if guided else "alone"])
			_check(board.cards.all(func(card: MatchBoard.Card) -> bool: return card.line != null), "all are matched: " + ", ".join(on_board))
			if round_number < 2:
				await _wait(1.6)
		_check(WritingProgress.is_finished("reading", level, guided), level + " is finished")
		await _wait(2.1)
		_check(_find("Next") != null, "again or the next one")
	if guided:
		game.start("long")
		await _wait(0.3)
		await _check_long_words(game.board)
	_heard(["right", "undo", "done", "fanfare", "scribble"])


# --- Colouring ---

func _open_stencil(id: String) -> StencilCanvas:
	Nav.home()
	await _wait(0.4)
	await _tap_node("OpenFärglägg")
	await _wait(0.5)
	await _tap_node("Stencil_" + id)
	await _wait(0.4)
	return _find("Canvas") as StencilCanvas


## Along a line on the page.
func _color_line(canvas: PaintCanvas, from: Vector2, to: Vector2, steps := 16) -> void:
	_touch(0, _screen(canvas, from), true)
	await get_tree().process_frame
	for i in steps:
		_drag(0, _screen(canvas, from.lerp(to, (i + 1.0) / steps)))
		if i % 2:
			await get_tree().process_frame
	_touch(0, _screen(canvas, to), false)
	await _wait(0.15)


func _test_coloring() -> void:
	_check(StencilData.ALL.size() == 20, "there are 20 stencils")
	for stencil in StencilData.ALL:
		var areas := StencilStore.art(stencil["id"], "areas").get_image()
		var good: bool = areas.get_size() == PaintCanvas.PAGE_SIZE and stencil["colors"].size() <= 12
		var seen := {}
		for number: Array in stencil["numbers"]:
			var area := areas.get_pixel(number[0], number[1]).r8
			good = good and area > 0 and area < stencil["depths"].size() and number[2] <= stencil["colors"].size()
			good = good and seen.get(area, number[2]) == number[2]
			seen[area] = number[2]
		_check(good and seen.size() == stencil["depths"].size() - 1, "%s: every area has a number" % stencil["id"])

	Nav.home()
	await _wait(0.4)
	await _shot("82-menu")
	await _tap_node("OpenFärglägg")
	await _wait(0.5)
	await _shot("83-stencils")
	var screen := get_tree().root.get_visible_rect()
	_check(StencilData.ALL.all(func(stencil: Dictionary) -> bool:
		return screen.encloses((_find("Stencil_" + stencil["id"]) as Control).get_global_rect())), "all stencils can be seen")

	var canvas := await _open_stencil("castle")
	_check(canvas != null, "a stencil opens")
	await _shot("84-stencil")
	# The white tower to the left: x 304-480, y 420-848. The sky is to the left of it.
	var tower := canvas.area_at(Vector2(330, 700))
	var sky := canvas.area_at(Vector2(200, 500))
	_check(tower != sky, "the tower and the sky are different areas")
	# The rays of the sun can be coloured, apart from the round part and the sky.
	for sun: Array in [["firedog", 38, 40, 17], ["helicat", 316, 40, 18], ["dragon", 318, 40, 18], ["castle", 38, 40, 17]]:
		var areas := StencilStore.art(sun[0], "areas").get_image()
		var middle := Vector2(sun[1], sun[2]) * 4.0
		var behind := areas.get_pixelv(Vector2i(middle + Vector2.from_angle(PI * 0.625) * sun[3] * 4.0 * 1.6)).r8
		var round_part := areas.get_pixelv(Vector2i(middle)).r8
		var rays := {}
		for ray in 8:
			rays[areas.get_pixelv(Vector2i(middle + Vector2.from_angle(TAU * ray / 8.0) * sun[3] * 4.0 * 1.4)).r8] = true
		_check(rays.size() == 1 and not rays.has(behind) and not rays.has(round_part) and behind != round_part, "the sun's rays are an area of their own: " + sun[0])
	await _tap_node("Color_9")
	var red := Color(StencilStore.data("castle")["colors"][8])
	await _color_line(canvas, Vector2(335, 480), Vector2(285, 560), 8)
	_check(_alike(_pixel(canvas, 325, 490), red), "any colour can be used in any area")
	_check(_pixel(canvas, 285, 556).is_equal_approx(Color.WHITE), "slipping over the edge doesn't colour the sky")
	await _color_line(canvas, Vector2(320, 600), Vector2(294, 800), 20)
	_check(_pixel(canvas, 290, 790).is_equal_approx(Color.WHITE), "not along the edge either")
	_check(_alike(_pixel(canvas, 312, 780), red), "but the tower is coloured right up to it")
	await _color_line(canvas, Vector2(335, 520), Vector2(120, 520))
	_check(_alike(_pixel(canvas, 150, 520), red), "clearly going into the sky colours the sky")
	_check(_pixel(canvas, 150, 420).is_equal_approx(Color.WHITE), "but only under the finger")
	_check(_pixel(canvas, 640, 560).is_equal_approx(Color.WHITE), "and nothing is filled in by itself")
	# Fast, all over the page, like in the games where that's enough.
	await _color_line(canvas, Vector2(60, 60), Vector2(1380, 940), 10)
	var colored := 0
	for number: Array in StencilStore.data("castle")["numbers"]:
		if not _pixel(canvas, number[0], number[1]).is_equal_approx(Color.WHITE):
			colored += 1
	_check(colored < 14, "swiping over the page doesn't colour everything (%d of %d)" % [colored, StencilStore.data("castle")["numbers"].size()])
	await _shot("85-stencil-colored")

	# All of an area can be reached.
	await _tap_node("Back")
	await _wait(0.3)
	canvas = await _open_stencil("dragon")
	await _tap_node("Size_2")
	await _tap_node("Color_9")
	for y in range(200, 560, 50):
		await _color_line(canvas, Vector2(560, y), Vector2(900, y), 10)
	await _shot("86-stencil-dragon")
	# Saved when she leaves.
	await _tap_node("Back")
	await _wait(0.4)
	_check(StencilStore.has("dragon") and StencilStore.has("castle"), "both are saved")
	await _shot("87-stencils-begun")
	canvas = await _open_stencil("castle")
	_check(_alike(_pixel(canvas, 325, 490), red), "and she can go on with it")
	_heard(["scribble"])


func _test_coloring_tools() -> void:
	var canvas := await _open_stencil("rocket")
	_check((_find("Undo") as Button).disabled and (_find("Restart") as Button).disabled, "nothing to undo or start over yet")
	await _tap_node("Back")
	await _wait(0.3)
	_check(not StencilStore.has("rocket"), "just looking doesn't save anything")
	canvas = await _open_stencil("rocket")
	await _tap_node("Color_1")
	var night := Color(StencilStore.data("rocket")["colors"][0])
	await _color_line(canvas, Vector2(400, 480), Vector2(400, 700))
	_check(_alike(_pixel(canvas, 400, 600), night), "the night is coloured")
	await _tap_node("Eraser")
	await _color_line(canvas, Vector2(400, 480), Vector2(400, 560))
	_check(_pixel(canvas, 400, 520).is_equal_approx(Color.WHITE) and _alike(_pixel(canvas, 400, 660), night), "the eraser erases")
	await _tap_node("Undo")
	await _wait(0.2)
	_check(_alike(_pixel(canvas, 400, 520), night), "and that can be undone")
	# White is a colour too, and hides the number.
	await _tap_node("Color_6")
	await _color_line(canvas, Vector2(700, 560), Vector2(760, 570))
	_check(_pixel(canvas, 730, 565).r8 == 250, "white paint isn't bare paper")
	await _shot("88-stencil-tools")

	# Two fingers in different areas.
	await _tap_node("Color_4")
	_touch(0, _screen(canvas, Vector2(180, 380)), true)
	_touch(1, _screen(canvas, Vector2(1240, 200)), true)
	for i in 8:
		_drag(0, _screen(canvas, Vector2(180 + i * 8, 380 + i * 5)))
		_drag(1, _screen(canvas, Vector2(1240 - i * 8, 200 - i * 4)))
		await get_tree().process_frame
	_touch(0, _screen(canvas, Vector2(236, 415)), false)
	_touch(1, _screen(canvas, Vector2(1184, 172)), false)
	await _wait(0.2)
	var red := Color(StencilStore.data("rocket")["colors"][3])
	_check(_alike(_pixel(canvas, 210, 400), red) and _alike(_pixel(canvas, 1210, 185), red), "two fingers can colour at once")

	# Starting over keeps the old one.
	await _tap_node("Restart")
	await _wait(0.2)
	_check(_pixel(canvas, 400, 600).is_equal_approx(Color.WHITE), "starting over gives clean paper")
	_check(StencilStore.list().size() == 1 and not StencilStore.has("rocket"), "the old one is put aside")
	await _tap_node("Undo")
	await _wait(0.2)
	_check(_alike(_pixel(canvas, 400, 600), night) and StencilStore.has("rocket") and StencilStore.list().size() == 1, "undo brings it back")
	await _tap_node("Restart")
	await _wait(0.2)
	await _tap_node("Color_4")
	await _color_line(canvas, Vector2(400, 480), Vector2(400, 700))
	get_tree().current_scene.notification(NOTIFICATION_APPLICATION_PAUSED)
	_check(StencilStore.list().size() == 2, "pausing the app saves the new one, and the old one is still there")
	await _tap_node("Done")
	await _wait(0.4)
	await _shot("89-stencil-done")
	await _wait(1.9)
	_check(_find("Stencil_rocket") != null, "when it's done she can choose another one")
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.4)
	_check(_find("OpenFärglägg") != null, "back leads home")
	_heard(["fanfare", "paper", "undo"])


# --- Puzzles ---

func _open_puzzle(picture: String, count: int) -> PuzzleBoard:
	Nav.home()
	await _wait(0.4)
	await _tap_node("OpenPussel")
	await _wait(0.4)
	await _tap_node("Pieces_%d" % count)
	await _wait(0.1)
	get_tree().current_scene._grid_box.ensure_control_visible(_find("Puzzle_" + picture.validate_node_name()))
	await _wait(0.1)
	await _tap_node("Puzzle_" + picture.validate_node_name())
	await _wait(0.4)
	return _find("Board") as PuzzleBoard


## Where a piece can be taken: on the piece, and not under another one.
func _grip(board: PuzzleBoard, piece: PuzzleGroup.PuzzlePiece, group: PuzzleGroup) -> Vector2:
	var middle := board.corner + group.position + piece.home
	for reach: float in [0.0, 0.2, 0.35, 0.45]:
		for i in 12:
			var at := middle + Vector2.from_angle(TAU * i / 12.0) * board.cell * reach
			if board.group_at(at) == group and group.piece_at(at - board.corner):
				return at
	return Vector2.INF


## Drags a group so that it ends up this far from its right place.
func _place_group(board: PuzzleBoard, group: PuzzleGroup, to: Vector2) -> bool:
	var grip := Vector2.INF
	for piece in group.pieces:
		grip = _grip(board, piece, group)
		if grip != Vector2.INF:
			break
	if grip == Vector2.INF:
		# Hidden under others: as if she had moved those away.
		board._table.move_child(group, -1)
		grip = _grip(board, group.pieces[0], group)
	if grip == Vector2.INF:
		return false
	var from := board.global_position + grip
	var move := to - group.position
	_touch(0, from, true)
	await get_tree().process_frame
	for i in 3:
		_drag(0, from + move * (i + 1) / 3.0)
		await get_tree().process_frame
	_touch(0, from + move, false)
	await get_tree().process_frame
	await get_tree().process_frame
	return true


## By chance a piece may already lie where one that fits it is going to be put, and then they rightly stick together.
## Scatters them again until that isn't so for these pieces and places.
func _avoid_chance(board: PuzzleBoard, pieces: Array[Vector2i], places: Array[Vector2]) -> void:
	for tries in 500:
		var is_clear := true
		for piece in pieces:
			for way in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var group := _group_of(board, piece.x + way.x, piece.y + way.y)
				if group and places.any(func(place: Vector2) -> bool: return group.position.distance_to(place) < 90.0):
					is_clear = false
		if is_clear:
			return
		board._scatter()
	_check(false, "find a layout without coincidences")


func _group_of(board: PuzzleBoard, column: int, row: int) -> PuzzleGroup:
	for group in board.groups:
		for piece in group.pieces:
			if piece.column == column and piece.row == row:
				return group
	return null


func _test_puzzle(level: Vector2i) -> void:
	var count := level.x * level.y
	# The pieces cover the picture exactly, and are never the same.
	var cell := Vector2(200, 180)
	for i in 40:
		var area := 0.0
		for outline in PuzzleCut.cut(level.x, level.y, cell, i):
			var sum := 0.0
			for n in outline.size():
				sum += outline[n].cross(outline[(n + 1) % outline.size()])
			area += absf(sum) / 2.0
			if Geometry2D.triangulate_polygon(outline).is_empty():
				_check(false, "every piece can be drawn (seed %d)" % i)
		if absf(area - cell.x * cell.y * count) > 1.0:
			_check(false, "no gaps between the pieces (seed %d)" % i)
	_check(PuzzleCut.cut(level.x, level.y, cell, 1) != PuzzleCut.cut(level.x, level.y, cell, 2), "the pieces are cut in new ways")

	var picture: String = {12: "art:dragon", 24: "art:gran", 40: "art:trio"}[count]
	var board := await _open_puzzle(picture, count)
	_check(board != null and board.groups.size() == count, "%d pieces" % count)
	await _shot("90-puzzle-%d" % count)
	var inside := Rect2(Vector2.ZERO, board.size)
	_check(board.groups.all(func(group: PuzzleGroup) -> bool: return inside.has_point(board.corner + group.position + group.pieces[0].home)),
			"all pieces are on the table")
	_check(board.groups.all(func(group: PuzzleGroup) -> bool: return _grip(board, group.pieces[0], group) != Vector2.INF),
			"and can be taken")
	print("  a piece is %.1f x %.1f mm" % [board.cell.x / 16.1, board.cell.y / 16.1])

	var aside := Vector2(150, 130)
	_avoid_chance(board, [Vector2i(1, 1), Vector2i(2, 0), Vector2i(2, 1)],
			[Vector2(12, 8), Vector2(-board.cell.x, 4), Vector2.ZERO, aside, aside + Vector2(0, 120)])
	# A piece from the middle doesn't say that it's right.
	var middle := _group_of(board, 1, 1)
	await _place_group(board, middle, Vector2(12, 8))
	_check(not middle.is_fixed and middle.position.distance_to(Vector2(12, 8)) < 3.0, "a middle piece alone doesn't stick")
	# A piece from the edge in the wrong place, then in the right one.
	var edge := _group_of(board, 2, 0)
	await _place_group(board, edge, Vector2(-board.cell.x, 4))
	_check(not edge.is_fixed and edge.position != Vector2.ZERO, "an edge piece doesn't stick in the wrong place")
	await _place_group(board, edge, Vector2(18, -14))
	_check(edge.is_fixed and edge.position == Vector2.ZERO, "but it does in the right one")
	_check(board.group_at(board.corner + edge.pieces[0].home) != edge, "and then it stays there")
	# Two that belong together, away from their place.
	var other := _group_of(board, 2, 1)
	await _place_group(board, middle, aside)
	await _place_group(board, other, aside + Vector2(-20, 15))
	var both := _group_of(board, 1, 1)
	_check(both.pieces.size() == 2 and both.position.distance_to(aside) < 3.0 and not both.is_fixed,
			"two that belong together stick to each other (%d pieces at %s, wanted %s; the other at %s)" % [both.pieces.size(), both.position, aside, _group_of(board, 2, 1).position])
	await _place_group(board, both, aside + Vector2(0, 120))
	_check(both.pieces.size() == 2 and both.position.distance_to(aside + Vector2(0, 120)) < 3.0, "and are moved together")
	await _shot("91-puzzle-%d-begun" % count)

	# Leaving and coming back.
	var before := board.groups.size()
	var seed_before := board.seed_number
	await _tap_node("Lid")
	await _wait(0.2)
	await _shot("92-puzzle-lid")
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.2)
	_check(_find("Look") == null and _find("Board") != null, "back puts the lid away")
	await _tap_node("Back")
	await _wait(0.4)
	await _shot("93-puzzle-picker")
	board = await _open_puzzle(picture, count)
	_check(board.groups.size() == before and board.seed_number == seed_before, "it goes on where she was")
	_check(_group_of(board, 2, 0).is_fixed and _group_of(board, 1, 1).pieces.size() == 2, "with what was stuck together")

	# The rest, each a little beside its place.
	for tries in 4:
		for row in level.y:
			for column in level.x:
				var group := _group_of(board, column, row)
				if not group.is_fixed and not board.is_solved():
					await _place_group(board, group, Vector2(randf_range(-20, 20), randf_range(-16, 16)))
		if board.is_solved():
			break
	_check(board.is_solved() and board.groups.size() == 1, "it can be finished (%d left)" % board.groups.size())
	await _wait(0.9)
	await _shot("94-puzzle-%d-done" % count)
	_check(PuzzleStore.is_finished(picture, count) and PuzzleStore.unfinished(picture, count).is_empty(), "that's remembered")
	await _wait(2.2)
	await _shot("95-puzzle-end")
	await _check_end_home("Puzzle_" + picture.validate_node_name())
	(get_tree().current_scene as Control)._show_end()
	await _wait(0.2)
	await _tap_node("Again")
	await _wait(0.4)
	board = _find("Board") as PuzzleBoard
	_check(board.groups.size() == count and board.seed_number != seed_before, "again gives new pieces")
	_heard(["pop", "drop", "click", "fanfare"])


func _test_puzzle_own() -> void:
	Nav.home()
	await _wait(0.4)
	await _tap_node("OpenPussel")
	await _wait(0.4)
	await _tap_node("Source_stencil")
	await _wait(0.2)
	await _shot("96-puzzle-none")
	await _tap_node("MakeOne")
	await _wait(0.5)
	_check(_find("Stencil_castle") != null, "without coloured pictures it leads to the colouring")
	var canvas := await _open_stencil("castle")
	await _tap_node("Color_10")
	await _color_line(canvas, Vector2(720, 200), Vector2(720, 280))
	await _tap_node("Restart")
	await _wait(0.2)
	await _tap_node("Color_6")
	await _color_line(canvas, Vector2(720, 200), Vector2(720, 280))
	await _tap_node("Back")
	await _wait(0.3)
	var paper := await _open_drawing_game()
	await _tap_node("Tool_stamp")
	await _tap_page(paper, Vector2(700, 500))
	await _tap_node("Home")
	await _wait(0.5)

	await _tap_node("OpenPussel")
	await _wait(0.4)
	_check(PuzzleStore.pictures("stencil").size() == 2, "both coloured pictures can be chosen")
	await _shot("97-puzzle-stencils")
	var picture := StencilStore.load_picture("castle")
	_check(_alike(picture.get_pixel(720, 240), Color(StencilStore.data("castle")["colors"][5])), "with her colours")
	_check(picture.get_pixel(304, 700).get_luminance() < 0.4, "and the outlines")
	_check(picture.get_pixel(StencilStore.data("castle")["numbers"][0][0], StencilStore.data("castle")["numbers"][0][1]).is_equal_approx(Color.WHITE), "but not the numbers")
	for source: String in ["stencil", "drawing"]:
		await _tap_node("Source_" + source)
		await _wait(0.2)
		var name_of := PuzzleStore.pictures(source)[0]
		await _tap_node("Puzzle_" + name_of.validate_node_name())
		await _wait(0.4)
		var board := _find("Board") as PuzzleBoard
		_check(board != null and board.groups.size() == 12, "a puzzle of her own: " + source)
		await _shot("98-puzzle-own-" + source)
		await _tap_node("Back")
		await _wait(0.3)
	_check(PuzzleStore.chosen("source", "") == "drawing", "what she chose is remembered")


# --- The city: fire engine and police car ---

func _open_city(title: String, level: String) -> CityGame:
	Nav.home()
	await _wait(0.4)
	await _tap_node("Open" + title)
	await _wait(0.5)
	if level == "small":
		await _shot("100-city-levels-" + title.to_lower().validate_filename())
	await _tap_node("Pick_" + level)
	await _wait(0.4)
	return get_tree().current_scene as CityGame


func _city(game: CityGame, square: Vector2) -> Vector2:
	return game.board.global_position + game.map.position + (square + Vector2.ONE * 0.5) * game.map.cell


## Without lifting the finger, a square at a time.
func _city_line(game: CityGame, squares: Array, lift := true, wobble := 0.0) -> void:
	_touch(0, _city(game, Vector2(squares[0])), true)
	await get_tree().process_frame
	for square in squares:
		var off := Vector2(randf_range(-wobble, wobble), randf_range(-wobble, wobble))
		_drag(0, _city(game, Vector2(square) + off))
		await get_tree().process_frame
	if lift:
		_touch(0, _city(game, Vector2(squares[-1])), false)
		await get_tree().process_frame


func _test_fire(level: String) -> void:
	# A maze where everything can be reached in one way only.
	for i in 60:
		var map := CityMap.create(CityGame.LEVELS[level], false)
		var streets := 0
		for at in map.streets:
			streets += map.neighbours(at).size()
		if streets != (map.streets.size() - 1) * 2 or map.distances(map.streets.keys()[0]).size() != map.streets.size():
			_check(false, "there's exactly one way to everything")
		map.free()
	var maker: CityGame = load("res://games/city/fire.gd").new()
	maker.level = level
	var began := Time.get_ticks_msec()
	var shortest := 1000
	var longest := 0
	var fewest := 1000
	for i in 60:
		var map: CityMap = maker.make_map()
		var way: Array[Vector2i] = map.way(maker._start, maker.goal)
		shortest = mini(shortest, way.size())
		longest = maxi(longest, way.size())
		fewest = mini(fewest, maker.side_streets(map, way))
		map.free()
	print("  %.1f ms to make a city" % ((Time.get_ticks_msec() - began) / 60.0))
	_check(shortest >= maker.FAR[level] - 8 and longest <= maker.FAR[level] + 8 and fewest >= 2,
			"60 cities: the way is %d-%d squares, with at least %d side streets" % [shortest, longest, fewest])
	maker.free()
	var game := await _open_city("Brandkår", level)
	var kinds := {}
	for mission in CityGame.MISSIONS:
		await _wait(0.3)
		kinds[game.target_kind] = true
		var map := game.map
		var way := map.way(game._start, game.goal)
		print("  %d x %d mm a square, %d squares to the %s" % [map.cell / 16.1, map.cell / 16.1, way.size(), game.target_kind])
		_check(way.size() >= game.FAR[level] - 8 and way.size() <= game.FAR[level] + 8, "the target is a good way off")
		_check(get_tree().root.get_visible_rect().encloses(Rect2(game.board.global_position + map.position, Vector2(map.squares) * map.cell)), "all of the city is in view")
		if mission == 0:
			await _shot("101-fire-" + level)
			# Straight across the houses.
			await _city_line(game, [Vector2(game._start), Vector2(game._start).lerp(Vector2(game.target_at), 0.5), game.target_at])
			_check(game.route[-1] != game.goal, "straight across the houses doesn't lead there")
			var honest := true
			for i in range(1, game.route.size()):
				honest = honest and map.neighbours(game.route[i - 1]).has(game.route[i])
			_check(honest, "the route only follows the streets")
			# From somewhere else.
			var before: int = game.route.size()
			await _city_line(game, way.slice(-3))
			_check(game.route.size() == before and game._is_on, "and it can't be begun at the wrong end")
			# Back to the engine.
			await _city_line(game, map.way(game.route[-1], game._start))
			_check(game.route.size() == 1, "drawing back takes the route away")
			# Halfway, lift, and into a side street.
			await _city_line(game, way.slice(0, way.size() / 2))
			_check(game.route == way.slice(0, way.size() / 2), "the route follows her finger")
			var side := Vector2i(-1, -1)
			var corner := 0
			for i in range(1, way.size() / 2 - 1):
				for next in map.neighbours(way[i]):
					if next not in way:
						side = next
						corner = i
			if side.x >= 0:
				await _city_line(game, [way[corner], side])
				_check(game.route.size() == corner + 2 and game.route[-1] == side, "she can go on from anywhere on it")
				await _shot("102-fire-side-" + level)
				await _city_line(game, [side, way[corner]])
			var size_before: int = game.route.size()
			await _city_line(game, way.slice(size_before - 1), true, 0.25)
		else:
			# All in one go, a little sloppily.
			await _city_line(game, way, true, 0.3)
		_check(game.route == way, "the whole route: " + game.target_kind)
		await _wait(0.5)
		_check(game.car.position.distance_to(map.center(game._start)) > map.cell, "the engine drives by itself")
		await _shot("103-fire-drives-" + level)
		for i in 300:
			if not game._is_driving:
				break
			await _wait(0.05)
		_check(game.car.position.distance_to(map.center(game.goal)) < 2.0, "all the way there")
		await _wait(1.3)
		await _shot("104-fire-helps-%s-%s" % [level, game.target_kind])
		for i in 100:
			if game._done > mission:
				break
			await _wait(0.05)
		_check(game._done == mission + 1, "a star")
		await _shot("105-fire-helped-%s-%s" % [level, game.target_kind])
		await _wait(1.8)
	_check(kinds.size() == 2, "both a fire and a cat")
	await _wait(0.8)
	_check(_find("Again") != null and WritingProgress.is_finished("fire", level, false), "three missions, and it's done")
	await _shot("106-city-end-" + level)
	await _check_end_home("Pick_small")
	game.start(level)
	await _wait(0.4)
	game._show_end()
	await _wait(0.2)
	# Leaving while the engine drives.
	await _tap_node("Again")
	await _wait(0.4)
	await _city_line(game, game.map.way(game._start, game.goal))
	await _wait(0.2)
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.5)
	_check(_find("Pick_small") != null, "back leads to the choice of cities")
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.4)
	_check(_find("OpenBrandkår") != null, "and then home")
	_heard(["horn", "tick", "siren", "pour", "hiss", "meow", "done", "fanfare"])


func _test_police(level: String) -> void:
	var loops := 0
	for i in 60:
		var map := CityMap.create(CityGame.LEVELS[level], true, 0.25)
		if map.distances(map.streets.keys()[0]).size() != map.streets.size():
			_check(false, "everything can be reached")
		for at in map.streets:
			if map.neighbours(at).size() < 2:
				_check(false, "no dead ends")
			loops += map.neighbours(at).size() - 2
		map.free()
	_check(loops > 60 * 6, "an open city, with %d ways to turn" % (loops / 60))
	var game := await _open_city("Polis", level)
	var kinds := {}
	for mission in CityGame.MISSIONS:
		await _wait(0.3)
		kinds[game.target_kind] = true
		var map := game.map
		var car := game.car
		_check(game.runner.position.distance_to(car.position) > map.cell * 4, "the %s starts far away" % game.target_kind)
		if mission == 0:
			await _shot("110-police-" + level)
			var stood := car.position
			await _wait(1.2)
			_check(car.position == stood and game.runner.position != map.center(game.runner.chosen_from), "the car waits for her")
			_check(game._is_on, "but the thief moves")
			# Along a way she draws, faster than the car.
			var goal := car.to
			for at in map.streets:
				if map.distances(car.to)[at] == 6 and (at - game.runner.to).length() > 5.0:
					goal = at
			var way := map.way(car.to, goal)
			await _city_line(game, way, false)
			_check(car.rest()[-1] == goal, "the car is on its way to her finger")
			var from := car.position
			await _wait(0.2)
			var moved := car.position.distance_to(from)
			_check(moved < 540.0 * 0.32, "at its own speed (%d pixels in 0.2 s)" % moved)
			await _shot("111-police-drives-" + level)
			# Back again: it turns around at once.
			if game._is_on and car.from != car.to:
				var heading := car.to
				var back := car.from
				_drag(0, _city(game, Vector2(way[0])))
				_touch(0, _city(game, Vector2(way[0])), false)
				await get_tree().process_frame
				await get_tree().process_frame
				_check(car.rest()[-1] == way[0], "and turns around when she does (from %s to %s)" % [heading, back])
		# Now after the thief, with the finger on it all the time.
		var time := Time.get_ticks_msec()
		_touch(0, _city(game, Vector2(car.to)), true)
		var on_street := true
		while game._is_on and Time.get_ticks_msec() - time < 25000:
			_drag(0, game.board.global_position + map.position + game.runner.position)
			await get_tree().process_frame
			on_street = on_street and map.streets.has(map.square_at(car.position)) and map.streets.has(map.square_at(game.runner.position))
		_touch(0, Vector2(1200, 500), false)
		_check(on_street, "both stay on the streets")
		_check(not game._is_on, "the %s is caught after %.1f s" % [game.target_kind, (Time.get_ticks_msec() - time) / 1000.0])
		await _wait(0.55)
		await _shot("112-police-caught-%s-%s" % [level, game.target_kind])
		await _wait(0.6)
		_check(game._done == mission + 1, "a star")
		await _wait(1.7)
	_check(kinds.size() == 2, "both a robber and a racer")
	await _wait(0.8)
	_check(_find("Again") != null and WritingProgress.is_finished("police", level, false), "three missions, and it's done")
	_check((_find("Next") != null) == (level != "large"), "a larger city, if there is one")
	await _check_end_home("Pick_small")
	await _tap_node("Home")
	await _wait(0.4)
	_check(_find("OpenPolis") != null, "and then home")
	_heard(["siren", "right", "done", "fanfare"])


func _drag_thing(care: CareView, thing: String, to: Vector2) -> void:
	var from := care.global_position + care.home_of(thing)
	_touch(0, from, true)
	for i in 8:
		_drag(0, from.lerp(to, (i + 1.0) / 8.0))
		await get_tree().process_frame
	_touch(0, to, false)
	await get_tree().process_frame


## Holds the finger on the target until the car is there.
func _drive_to_target(game: CityGame) -> void:
	var time := Time.get_ticks_msec()
	_touch(0, _city(game, Vector2(game.car.to)), true)
	await get_tree().process_frame
	var on_street := true
	while game._is_on and Time.get_ticks_msec() - time < 12000:
		_drag(0, _city(game, Vector2(game.target_at)))
		await get_tree().process_frame
		on_street = on_street and game.map.streets.has(game.map.square_at(game.car.position))
	_check(on_street and not game._is_on, "there after %.1f s, along the streets" % ((Time.get_ticks_msec() - time) / 1000.0))
	_touch(0, _city(game, Vector2(game.target_at)), false)


## Waits until it's true, but no longer than this.
func _until(what: Callable, seconds: float) -> void:
	var time := Time.get_ticks_msec()
	while not what.call() and Time.get_ticks_msec() - time < seconds * 1000.0:
		await _wait(0.05)


## From wherever the ambulance can stop at the person, there must be a drive to the hospital.
func _check_hospital_far(level: String) -> void:
	var maker: CityGame = load("res://games/city/ambulance.gd").new()
	maker.level = level
	var near := 0
	var shortest := 99
	for i in 300:
		var map: CityMap = maker.make_map()
		for stop: Vector2i in map.neighbours(maker.person_at):
			var far := map.distances(stop)
			for beside: Vector2i in map.neighbours(maker.hospital_at):
				shortest = mini(shortest, far[beside])
				near += int(far[beside] < 3)
		map.free()
	maker.free()
	_check(near == 0, "the hospital is never next door (%d of 300 cities, at least %d squares)" % [near, shortest])


func _test_ambulance(level: String, first: int, last: int) -> void:
	_check_hospital_far(level)
	var game := await _open_city("Ambulans", level)
	var people := {}
	var helped := {}
	game._done = first
	for mission in range(first, last):
		await _wait(0.1)
		var map := game.map
		people[game._who] = true
		for at: Vector2i in [game.person_at, game.hospital_at]:
			_check(not map.streets.has(at) and not map.neighbours(at).is_empty(), "beside a street")
		_check(game.person_at != game.hospital_at and game.car.position.distance_to(map.center(game.person_at)) > map.cell * 2.0, "somebody needs help, a bit away")
		_check(game.sores.size() == game.SORES[level], "with %s" % ", ".join(game.sores))
		if mission == first:
			await _shot("120-ambulance-" + level)
			# Along a way she draws.
			var way := map.way(game.car.to, map.neighbours(game.person_at)[0])
			await _city_line(game, way.slice(0, 5))
			await _wait(0.1)
			_check(game.car.position != map.center(way[0]), "it drives after her finger")
			await _shot("121-ambulance-drives-" + level)
		await _drive_to_target(game)
		await _until(func() -> bool: return game.care != null, 2.0)
		await _wait(0.1)
		var care: CareView = game.care
		_check(care != null, "there's a closer look")
		if care == null:
			return
		var chest := care.global_position + care._body.position + Vector2(64, 90) * care.unit()
		if mission == first:
			await _shot("122-ambulance-care-" + level)
			_check(care.get_global_rect().encloses(care._cards[-1].get_global_rect()) and care.get_global_rect().encloses(care._cards[0].get_global_rect()), "the whole bag is on the screen")
			var right: Array = care.left.map(func(sore: String) -> String: return CareView.SORES[sore]["thing"])
			for thing: String in care._things:
				if not thing in right:
					await _drag_thing(care, thing, chest)
					break
			_check(care.left.size() == game.sores.size() and not care._busy, "the wrong thing doesn't help")
			await _drag_thing(care, right[0], care.global_position + Vector2(60, 900))
			_check(care.left.size() == game.sores.size(), "nor does the right one beside them")
			if level == "small":
				await _wait(CareView.HINT_AFTER + 1.0)
				_check(care._hand.visible, "a hand shows how")
				await _shot("123-ambulance-hint")
		for sore: String in game.sores:
			# The thought grows from small.
			await _until(func() -> bool: return care._wish.scale.x * care._wish.texture.get_width() > 100.0, 1.0)
			_check(care.left[0] == sore and care._wish.texture == care._things[CareView.SORES[sore]["thing"]].texture
					and care._wish.is_visible_in_tree() and care._wish.scale.x * care._wish.texture.get_width() > 60.0, "they think of what helps against: " + sore)
			_check(not game.map.visible, "the city is out of the way")
			await _drag_thing(care, CareView.SORES[sore]["thing"], care.global_position + care.place_of(sore) + Vector2(25, -20))
			_check(not sore in care.left, "and it helps")
			helped[sore] = true
			await _until(func() -> bool: return not care._busy or care._person.texture.resource_path.contains("happy"), 2.0)
		await _wait(0.25)
		await _shot("124-ambulance-better-%s-%d" % [level, mission])
		await _until(func() -> bool: return game._is_on, 4.0)
		_check(game.care == null and game._is_on and game.target_at == game.hospital_at, "on to the hospital")
		if mission == first:
			await _shot("125-ambulance-hospital-" + level)
		await _drive_to_target(game)
		await _wait(0.9)
		await _shot("126-ambulance-there-%s-%d" % [level, mission])
		await _until(func() -> bool: return game._done > mission, 2.0)
		_check(game._done == mission + 1, "a star")
		await _until(func() -> bool: return game._is_on or _find("Again") != null, 4.0)
	_check(people.size() == last - first, "different people")
	_check(helped.size() == mini((last - first) * game.SORES[level], 4), "who needed different things")
	if last < CityGame.MISSIONS:
		return
	await _wait(0.2)
	_check(_find("Again") != null and WritingProgress.is_finished("ambulance", level, false), "three missions, and it's done")
	await _check_end_home("Pick_small")
	_heard(["siren", "right", "stamp", "undo", "door", "sparkle", "done", "fanfare"])


## Leaving in the middle of helping.
func _test_ambulance_leave() -> void:
	var game := await _open_city("Ambulans", "large")
	await _drive_to_target(game)
	await _wait(0.8)
	await _tap_node("Back")
	await _wait(0.4)
	_check(_find("Care") == null and _find("Pick_small") != null, "home while helping leads to the cities")
	await _tap_node("Home")
	await _wait(0.4)
	_check(_find("OpenAmbulans") != null, "and then home")


# --- Bedtime ---

func _open_night(who: String) -> NightGame:
	Nav.home()
	await _wait(0.4)
	if _menu_page() == 1:
		await _tap_node("NextPage")
		await _wait(0.5)
	await _tap_node("OpenGodnatt")
	await _wait(0.5)
	await _shot("130-night-animals")
	await _tap_node("Pick_" + who)
	return get_tree().current_scene as NightGame


func _at(game: Control, on_stage: Vector2) -> Vector2:
	return game._board.global_position + game._stage.position + on_stage * game._stage.scale


## From one place on the stage to the others.
func _drag_along(game: Control, places: Array, lift := true) -> void:
	_touch(0, _at(game, places[0]), true)
	await get_tree().process_frame
	for i in range(1, places.size()):
		for k in 6:
			_drag(0, _at(game, (places[i - 1] as Vector2).lerp(places[i], (k + 1.0) / 6.0)))
			await get_tree().process_frame
	if lift:
		_touch(0, _at(game, places[-1]), false)
	await get_tree().process_frame


func _night_ready(game: NightGame, number: int) -> void:
	await _until(func() -> bool: return game.index == number and game.step != null and not game._changing and not game.step.busy, 8.0)
	_check(game.index == number and not game._changing, "step %d" % (number + 1))


## Does what the helping hand shows.
func _follow_hint(game: NightGame) -> void:
	await _until(func() -> bool: return game.step == null or not game.step.hint().is_empty(), 8.0)
	if game.step == null:
		return
	var way := Array(game.step.hint())
	if way.is_empty():
		_check(false, "there's something to do")
		return
	var frame := Rect2(-60, -20, 2040, 1120)
	_check(way.all(func(at: Vector2) -> bool: return frame.has_point(at)), "the hand stays on the screen")
	if way.size() == 1:
		await _tap(_at(game, way[0]))
	else:
		await _drag_along(game, way)


func _test_night_bath() -> void:
	var game := await _open_night("bear")
	await _night_ready(game, 0)
	await _wait(0.2)
	await _shot("131-night-teeth")
	var teeth := game.step
	var thing := teeth._things[0]
	await _drag_along(game, [thing.at(), Vector2(1500, 1000), Vector2(250, 200)])
	await _wait(0.5)
	_check(teeth._things.size() == 1 and thing.node.position.distance_to(thing.home) < 2.0, "dropped beside, the toothpaste goes back")
	await _wait(NightGame.HINT_AFTER)
	_check(game._hand.visible, "a hand shows how")
	await _follow_hint(game)
	await _until(func() -> bool: return teeth._tool != null, 3.0)
	_check(teeth._paste.visible, "there's toothpaste on the brush")
	await _wait(0.4)
	await _shot("132-night-paste")
	_check(teeth.dirt.size() == 8, "eight teeth to clean")
	await _drag_along(game, [teeth._tool.position, teeth.on_face(Vector2(100, 40))])
	_check(teeth.foam.is_empty() and teeth.dirt.size() == 8, "brushing the forehead does nothing")
	while teeth._tool != null and teeth.dirt.size() > 3:
		await _follow_hint(game)
	await _shot("133-night-brushing")
	while teeth._tool != null:
		await _follow_hint(game)
	_check(not teeth.foam.is_empty(), "there's foam")
	await _wait(0.4)
	await _follow_hint(game)
	await _wait(0.9)
	await _shot("134-night-rinse")
	await _wait(1.2)
	await _shot("135-night-clean")

	await _night_ready(game, 1)
	await _wait(0.2)
	await _shot("136-night-toilet")
	var toilet := game.step
	await _drag_along(game, [toilet.pal.position, Vector2(1000, 500)])
	_check(not toilet.busy and toilet.pal.position == toilet.PAL_AT, "the lid comes first")
	await _check_duck(game, Vector2(1700, 900))
	await _follow_hint(game)
	await _wait(0.2)
	await _follow_hint(game)
	await _wait(1.3)
	await _shot("137-night-sitting")
	await _until(func() -> bool: return not toilet.busy, 5.0)
	await _shot("138-night-paper")
	await _follow_hint(game)
	await _until(func() -> bool: return not toilet.busy, 3.0)
	_check(toilet.pal.trousers.visible, "trousers on again")
	await _follow_hint(game)
	await _wait(0.6)
	await _shot("139-night-flush")

	await _night_ready(game, 2)
	await _wait(0.2)
	await _shot("140-night-hands")
	var hands := game.step
	_check(hands.germs.size() == 6, "germs to wash away")
	await _check_duck(game, Vector2(1370, 560))
	_check(hands._tool.position == hands._tool_home, "and the soap stays where it is")
	while hands._tool != null:
		await _follow_hint(game)
		if hands.germs.size() in [2, 3, 4]:
			await _shot("141-night-soap")
	await _wait(0.3)
	await _follow_hint(game)
	await _wait(0.6)
	await _shot("142-night-water")
	await _until(func() -> bool: return not hands.busy, 4.0)
	var hangs_at: Vector2 = hands._towel.position
	hands.press(hangs_at)
	hands.drag(hangs_at + Vector2(330, 120))
	await _wait(0.1)
	_check(hands._towel.position.distance_to(hangs_at) > 300.0 and hands._rack.position == hangs_at, "the towel comes along, and the rack stays on the wall")
	await _shot("143-night-rack")
	hands.drag(hangs_at)
	hands.release(hangs_at)
	await _wait(0.5)
	_check(hands._towel.position.distance_to(hangs_at) < 2.0, "let go, it hangs there again")
	await _follow_hint(game)
	await _wait(0.5)
	await _shot("143-night-towel")
	await _until(func() -> bool: return game.index == 3, 5.0)
	_check(game.index == 3, "and then to the bedroom")
	_heard(["squeeze", "brush", "slurp", "bubble", "sparkle", "door", "cloth", "pour", "plop", "paper", "flush", "right", "done"])


func _check_duck(game: Node, at: Vector2) -> void:
	Sounds.count.erase("quack")
	Sounds.count.erase("pop")
	await _tap(_at(game, at))
	_check(Sounds.count.get("quack", 0) == 1 and Sounds.count.get("pop", 0) == 0, "the duck says quack, and nothing else")


func _test_night_bed() -> void:
	var game := await _open_night("cat")
	await _night_ready(game, 0)
	# Straight to the bedroom.
	game.index = 2
	game._next_step()
	await _night_ready(game, 3)
	await _wait(0.2)
	await _shot("144-night-clothes")
	var clothes := game.step
	await _follow_hint(game)
	await _wait(0.2)
	await _shot("145-night-basket")
	_check(clothes._things.size() == 1, "one piece in the basket")
	await _follow_hint(game)
	await _until(func() -> bool: return not clothes.busy and clothes._things.size() == 3, 4.0)
	await _wait(0.5)
	await _shot("146-night-pyjamas")
	for n in [2, 3]:
		await _drag_along(game, [clothes._choices[n].at(), clothes.pal.position + Vector2(60, 90)])
		await _wait(0.5)
		_check(clothes.chosen == n and not clothes._hanging[n - 1].visible, "pyjamas %d are on" % n)
	_check(clothes._hanging[1].visible and clothes._things.size() == 3, "she can change her mind, and the first ones hang there again")
	await _shot("147-night-cap")
	await _follow_hint(game)
	await _wait(0.4)
	_check(clothes.pal.has_cap() and game._look["pyjamas"] == 3, "with a cap")
	await _shot("148-night-dressed")

	await _night_ready(game, 4)
	await _wait(0.2)
	await _shot("149-night-bed")
	var bed := game.step
	_check(bed.pal.has_cap(), "still in pyjamas")
	await _follow_hint(game)
	await _until(func() -> bool: return bed._may_pull and not bed.busy, 3.0)
	await _wait(0.2)
	await _shot("150-night-in-bed")
	var from: Vector2 = bed.hint()[0]
	await _drag_along(game, [from, from - Vector2(0, 90)])
	var half: float = bed.blanket_up
	_check(half > bed.FOLDED and half < 0.9 and bed._may_pull, "the blanket stays where she lets go")
	await _follow_hint(game)
	await _until(func() -> bool: return bed._things.size() == 3 and not bed.busy, 3.0)
	await _wait(0.4)
	await _shot("151-night-toys")
	await _drag_along(game, [bed._things[2].at(), Vector2(1000, 600)])
	await _wait(1.0)
	await _shot("152-night-yawn")
	await _until(func() -> bool: return not bed.busy, 4.0)
	await _follow_hint(game)
	await _wait(2.2)
	_check(bed.is_asleep and game._dark.color.a > 0.5, "good night")
	await _shot("153-night-asleep")
	await _wait(NightGame.HINT_AFTER)
	_check(bed.hint().is_empty() and not game._hand.visible, "nothing more she has to do")
	Sounds.count.erase("sparkle")
	await _tap(_at(game, bed.STARS[3]))
	_check(Sounds.count.get("sparkle", 0) == 1, "the stars can be touched")
	for on: bool in [true, false, true]:
		await _tap(_at(game, bed.LAMP_AT))
		await _wait(0.7)
		_check(bed.is_lamp_on == on and bed._lamp.texture.resource_path.ends_with("lamp_on.svg" if on else "lamp_off.svg"), "the lamp can be turned %s" % ("on" if on else "off"))
		_check((game._dark.color.a < 0.45 and bed._glow.modulate.a > 0.9) if on else (game._dark.color.a > 0.55 and bed._glow.modulate.a < 0.1), "and it's %s" % ("lighter" if on else "dark again"))
		if on:
			await _shot("153-night-lamp")
	_check(bed.pal.mood == "sleep", "nobody wakes up")
	# Longer than the night would have been without touching anything.
	await _wait(3.0)
	_check(game.step == bed and not bed.is_done and _find("Again") == null, "the night waits while she plays")
	await _until(func() -> bool: return _find("Again") != null, 9.0)
	await _wait(0.3)
	await _shot("154-night-end")
	_check(WritingProgress.is_finished("night", "cat", false) and game._dark.color.a == 0.0, "it's done, and light again")
	await _check_end_home("Pick_bear")
	await _shot("155-night-star")
	_heard(["cloth", "drop", "whoosh", "right", "stamp", "yawn", "click", "done"])


## All of it with the rabbit, only by doing what the hand shows.
func _test_night_all() -> void:
	var game := await _open_night("rabbit")
	Engine.time_scale = 2.5
	var time := Time.get_ticks_msec()
	while _find("Again") == null and Time.get_ticks_msec() - time < 40000:
		if game.step and not game._changing and not game.step.hint().is_empty():
			await _follow_hint(game)
		else:
			await _wait(0.1)
	Engine.time_scale = 1.0
	_check(_find("Again") != null and WritingProgress.is_finished("night", "rabbit", false), "the hand leads all the way to the end")
	await _tap_node("Next")
	await _wait(0.8)
	_check(game.who == "cat" and game.index == 0, "then it's somebody else's bedtime")


## Fingers everywhere, and leaving in the middle of things.
func _test_night_leave() -> void:
	var game := await _open_night("cat")
	seed(4)
	for number in NightGame.STEPS.size():
		if number:
			game.index = number - 1
			game._next_step()
		await _night_ready(game, number)
		for i in 7:
			if game.step == null or game.index != number:
				break
			var from := Vector2(randf_range(0, 1920), randf_range(0, 1080))
			await _drag_along(game, [from, Vector2(randf_range(0, 1920), randf_range(0, 1080))])
			await _tap(_at(game, Vector2(randf_range(0, 1920), randf_range(0, 1080))))
		# Two things she could do, and then home while something is still happening.
		for i in 2:
			if game.step and game.index == number and not game._changing and not game.step.hint().is_empty():
				await _follow_hint(game)
				await _wait(0.1)
		await _tap_node("Back")
		await _wait(0.3)
		_check(_find("Pick_cat") != null and game.step == null and game._dark.color.a == 0.0, "home in the middle of step %d" % (number + 1))
		await _tap_node("Pick_cat")
		await _wait(0.7)
	# The phone rings while she holds something.
	var thing := game.step._things[0]
	await _drag_along(game, [thing.at(), Vector2(900, 500)], false)
	game.notification(NOTIFICATION_APPLICATION_PAUSED)
	await _wait(0.5)
	_check(game._finger == -1 and thing.node.position.distance_to(thing.home) < 2.0, "what she held goes back when the phone does something else")
	_touch(0, Vector2(900, 500), false)
	await _tap_node("Back")
	await _wait(0.3)
	await _tap_node("Home")
	await _wait(0.4)
	_check(_find("OpenGodnatt") != null and _menu_page() == 2, "and home to the page she came from")


# --- The shops ---

func _test_shop_orders() -> void:
	for shop: String in ShopGame.SHOPS:
		for number in ShopGame.CUSTOMERS:
			var low := 999
			var high := 0
			var wrong := 0
			var used := {}
			for i in 400:
				var order := ShopOrders.make(shop, number)
				var paid: Array[int] = []
				paid.assign(order["paid"])
				var due: int = Money.sum(paid) - order["total"]
				low = mini(low, order["total"])
				high = maxi(high, order["total"])
				wrong += int(due <= 0 or Money.sum(paid) > ShopOrders.MOST[number] or Money.sum(Money.fewest(due)) != due)
				for one in paid:
					# Nothing that isn't needed.
					wrong += int(one <= due)
				for one in Money.fewest(due):
					used[one] = true
			_check(wrong == 0, "%s, customer %d: %d to %d kr, always paid with a little too much. Change needs %s" % [shop, number + 1, low, high, used.keys()])


func _open_shop(shop: String, guided := true) -> ShopGame:
	Nav.home()
	await _wait(0.4)
	if _menu_page() == 1:
		await _tap_node("NextPage")
		await _wait(0.5)
	await _tap_node("OpenAffär")
	await _wait(0.5)
	await _tap_node("Guided" if guided else "Alone")
	await _wait(0.2)
	if shop == "ice":
		await _shot("160-shops")
	await _tap_node("Pick_" + shop)
	return get_tree().current_scene as ShopGame


func _shop_ready(game: ShopGame) -> void:
	await _until(func() -> bool: return game.step != null and not game._changing and not game.step.busy, 6.0)
	_check(not game._changing and not game.step.busy, "the customer is there")


## Does what the hand shows, until this step is finished.
func _follow_shop(game: ShopGame, shots := "") -> void:
	var step := game.step
	var frame := Rect2(0, 0, 1920, 1080)
	for i in 60:
		await _until(func() -> bool: return game.step != step or step.is_done or not step.hint().is_empty(), 6.0)
		if game.step != step or step.is_done:
			return
		var way := Array(step.hint())
		if way.is_empty() or not way.all(func(at: Vector2) -> bool: return frame.has_point(at)):
			_check(false, "the hand shows something on the screen")
			return
		if way.size() == 1:
			await _tap(_at(game, way[0]))
		else:
			await _drag_along(game, way)
		if shots and i < 6:
			await _wait(0.45)
			await _shot("%s-%d" % [shots, i + 1])
	_check(false, "it comes to an end")


func _test_shop(shop: String) -> void:
	var game := await _open_shop(shop)
	var people := {}
	for number in ShopGame.CUSTOMERS:
		await _shop_ready(game)
		people[game.customer.who] = true
		var order := game._order
		await _wait(0.4)
		await _shot("161-%s-%d" % [shop, number + 1])
		if number == 0:
			await _check_wrong_goods(game, shop)
			await _wait(ShopGame.HINT_AFTER + 0.6)
			_check(game._hand.visible, "a hand shows how")
		await _follow_shop(game, "162-%s-%d" % [shop, number + 1] if number != 1 else "")
		_check(game.till.sum == order["total"], "the till has added it up: %d kr" % order["total"])
		await _until(func() -> bool: return game.step.get_script() == ShopGame.CHANGE, 4.0)
		await _shop_ready(game)
		await _wait(0.8)
		_check(game.till._label.text == "%d kr" % order["total"], "and shows it")
		var change := game.step
		_check(change.due > 0 and change.due + order["total"] == Money.sum(order["paid"]), "%d kr back" % change.due)
		await _shot("163-%s-pay-%d" % [shop, number + 1])
		await _follow_shop(game, "164-%s-change-%d" % [shop, number + 1] if number == 2 else "")
		_check(Money.sum(change.given) == change.due, "the change is right")
		await _until(func() -> bool: return game.served == number + 1, 3.0)
		_check(game.served == number + 1, "a star")
	_check(people.size() == ShopGame.CUSTOMERS, "different people")
	await _until(func() -> bool: return _find("Again") != null, 5.0)
	await _wait(0.3)
	await _shot("165-shop-end-" + shop)
	_check((_find("Earned") as Label).text == "%d kr" % game.earned and game.earned > 0, "she sees what's in the till")
	_check(WritingProgress.is_finished("shop", shop, true) and not WritingProgress.is_finished("shop", shop, false), "done, with help")
	await _check_end_home("Pick_ice")
	_heard(["tick", "undo", "coin", "register", "done", "fanfare"] + {"ice": ["plop"], "vegetables": ["plop"], "grocery": ["beep", "right", "paper"]}[shop])


## Nothing that's wrong is ever sold.
func _check_wrong_goods(game: ShopGame, shop: String) -> void:
	var step := game.step
	match shop:
		"ice":
			var wrong: String = ShopOrders.FLAVOURS.keys().filter(func(one: String) -> bool: return not one in step.flavours)[0]
			await _drag_along(game, [step.shelf_of(wrong).at, step.TIP + Vector2(0, -200)])
			_check(step.cone.flavours.is_empty() and game.till.sum == 0, "the wrong flavour goes back")
			await _drag_along(game, [step.shelf_of(step.toppings[0]).at, step.TIP + Vector2(0, -200)])
			_check(step.cone.toppings.is_empty(), "nothing to put on before there's a scoop")
			await _drag_along(game, [step.shelf_of(step.flavours[0]).at, Vector2(700, 640)])
			_check(step.cone.flavours.is_empty(), "dropped beside, it goes back")
		"vegetables":
			var asked: String = step.order["counts"].keys()[0]
			for i in step.order["counts"][asked] + 1:
				# A tap is enough.
				await _tap(_at(game, step.shelf_of(asked).at))
			_check(step.counts[asked] == step.order["counts"][asked] + 1, "she can take too many")
			await _wait(1.6)
			_check(game.till._shown == game.till.sum and game.till.sum > 0, "the till has kept up")
			await _shot("161-vegetables-too-many")
			await _tap(_at(game, step.ok.position))
			_check(not step.busy, "but then it isn't right")
			await _wait(0.4)
			await _tap(_at(game, step.in_basket[-1].position))
			_check(step.counts[asked] == step.order["counts"][asked] and game.till.sum == ShopOrders.VEGETABLES[asked][1] * step.counts[asked], "one goes back, and its price too")
		"grocery":
			await _until(func() -> bool: return step.goods[0].node.position.distance_to(step.place_of(step.goods[0])) < 2.0, 2.0)
			await _wait(0.3)
			await _shot("161-grocery-belt")
			var count: int = step.goods.size()
			for one: Variant in step.goods.duplicate():
				await _drag_along(game, [step.place_of(one), step.SCANNER] if one.kilos else [step.place_of(one), Vector2(1000, 560), step.ON_SCALE])
				await _wait(0.5)
			_check(step.goods.size() == count and step.weighed == null and game.till.sum == 0, "fruit has no stripes, and milk isn't weighed")
			_check(step.goods.all(func(one: Variant) -> bool: return one.node.position.distance_to(step.place_of(one)) < 2.0), "all are on the belt again")
			var package: Variant = step.goods.filter(func(one: Variant) -> bool: return one.kilos == 0)[0]
			await _drag_along(game, [step.place_of(package) + Vector2(-85, 0), step.SCANNER + Vector2(30, 0)])
			_check(not package in step.goods and game.till.sum == ShopOrders.price_of(package.item, 0), "held by the edge it's scanned too")


## Without help: nothing is said about the change until it has been wrong twice.
func _test_shop_alone() -> void:
	var game := await _open_shop("ice", false)
	await _shop_ready(game)
	await _follow_shop(game)
	await _until(func() -> bool: return game.step.get_script() == ShopGame.CHANGE, 4.0)
	await _shop_ready(game)
	await _wait(0.8)
	var change := game.step
	_check(change._question.text.ends_with("= ?") and change.hint().is_empty(), "she has to work it out herself")
	await _shot("166-alone")
	await _tap(_at(game, change.ok.position))
	_check(not change.busy, "nothing isn't enough")
	# With ones only. There's room for them all.
	for i in change.due + 1:
		await _drag_along(game, [change.shelf_of("1").at, change.TRAY])
	await _wait(0.4)
	_check(change.pieces.size() == change.due + 1, "one too many")
	await _shot("167-alone-ones")
	await _tap(_at(game, change.ok.position))
	await _wait(0.3)
	_check(not change.busy and change._question.text.ends_with("= %d" % change.due), "after two mistakes there's help")
	await _shot("168-alone-helped")
	await _tap(_at(game, change.pieces[-1].position))
	_check(change.pieces.size() == change.due, "one goes back")
	for value: String in ["20", "50", "20", "100", "20"]:
		await _tap(_at(game, change.shelf_of(value).at))
	await _wait(0.4)
	await _shot("168-many-notes")
	for i in 5:
		await _tap(_at(game, change.pieces[-1].position))
		await _wait(0.3)
	_check(change.pieces.size() == change.due, "all the notes go back too")
	await _wait(0.3)
	await _tap(_at(game, change.ok.position))
	_check(change.busy, "and any coins will do")
	await _until(func() -> bool: return game.served == 1, 4.0)
	_check(game.served == 1, "a star")

	# Counting vegetables on her own.
	await _tap_node("Back")
	await _wait(0.4)
	await _tap_node("Pick_vegetables")
	await _shop_ready(game)
	var stand := game.step
	_check(not stand.is_helping(), "no dots to count with")
	var unasked: String = ShopOrders.VEGETABLES.keys().filter(func(one: String) -> bool: return not one in stand.order["counts"])[0]
	await _tap(_at(game, stand.shelf_of(unasked).at))
	await _wait(0.4)
	for i in 2:
		await _tap(_at(game, stand.ok.position))
		await _wait(0.4)
	_check(stand.is_helping() and stand.hint().size() == 1, "after two mistakes there are, and the hand shows what to put back")
	await _shot("169-vegetables-helped")
	for i in 20:
		await _tap(_at(game, stand.shelf_of(unasked).at))
	_check(stand.in_basket.size() == stand.MOST, "the basket gets full")
	await _wait(0.4)
	await _shot("169-vegetables-full")


func _test_shop_leave() -> void:
	for shop: String in ShopGame.SHOPS:
		var game := await _open_shop(shop)
		# While the customer is on the way, in the middle of serving, and holding something.
		await _tap_node("Back")
		await _wait(0.3)
		_check(_find("Pick_ice") != null, "home leads to the shops")
		await _tap_node("Pick_" + shop)
		await _shop_ready(game)
		_touch(0, _at(game, game.step.hint()[0]), true)
		await _wait(0.1)
		game._notification(NOTIFICATION_APPLICATION_PAUSED)
		await _wait(0.5)
		_check(game.step._held == null and game.till.sum == 0, "what she holds goes back when the phone rings")
		_touch(0, _at(game, Vector2(900, 300)), false)
		await _drag_along(game, Array(game.step.hint()))
		await _tap_node("Back")
		await _wait(1.6)
		_check(_find("Pick_ice") != null and game.step == null, "and nothing happens afterwards")
	await _tap_node("Home")
	await _wait(0.4)
	_check(_find("OpenAffär") != null, "and then home")
