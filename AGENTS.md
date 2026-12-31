# Lekstugan

Instructions for anyone who works on this project, people as well as AI agents. This is the only copy:
`CLAUDE.md` just points here. Change this file when a rule changes.

One Android app with a menu of mini-games for a five-year-old, in Swedish. No ads, no purchases, no internet.
Made with Godot 4.7.2 (GDScript only, `gl_compatibility`), landscape, 2240x1080.

## Who it's for

- "She", here and in the code, is the child who plays.
- A child who can't read yet, or only a little: large picture buttons, nothing important only in text.
- Everything on screen is in Swedish. Code, comments and file names are in English.
- Nothing can be lost by accident, nothing has a time limit, and mistakes are met kindly.
- A helping hand shows what to do next. Extras that are only for fun get no hand: she can discover them herself.
- The phone it's made for is a Huawei P20 Pro: 2240x1080 with a notch, Android 8.1-10. Use `SafeArea` for everything on the screen.

## Where things are

- `core/games.gd` lists the games in the menu. A new game is a folder in `games/` and a line there.
- `core/`: autoloads `Settings`, `Sounds`, `Nav` and `Meadow` (the living background), and shared parts such as `IconButton`.
- `core/words.gd`: all words with a picture, for Ord and Läsa.
- `core/writing/`: handwriting, shared by Bokstäver, Ord, Siffror and Räkna.
- `tools/`: makes all art and sound. `tests/`: not part of the app.

## Rules

- Every page has a home button, also "again or the next one?": she can't be expected to know the phone's back gesture.
- Words the child sees are made with `GameLabel.create`, so that they follow the setting for capitals only.
- Pictures come from `uv run tools/make_art.py`, those for colouring and puzzles from `uv run tools/make_scenes.py`, and sounds from `uv run tools/make_sounds.py`. Don't edit the finished files.
- The project is under the PolyForm Noncommercial License (`LICENSE.md`). Anything added from elsewhere must allow being shared that way, and keeps its own license beside it.
- All characters are our own. Don't draw anyone from films, series or games, also not something that is easily taken for them.
- No faces on food that is cracked, chopped or eaten on screen. Packages, tools and bowls may have them.
- Settings are for grown-ups, behind a multiplication or division that's asked every time.
- Draw things once and move the nodes. Drawing many shapes again in every frame is slow on a phone.
- Python is always run with `uv`.
- A script that has its own `_ready` and inherits from another one with a `_ready` must call `super()`.
- A new sound is made in `make_sounds.py` and also listed in `core/sounds.gd`.

## Working on it

- Commit small, finished steps. Ask the owner before pushing to the main repository.
- The repository is public: no names, email addresses, family details, keys or paths from somebody's computer in files or commits.
- A new game or feature gets a part of its own in `tests/smoke_test.gd`, and that part is listed in `tests/run.sh`.
- Say what has been tested and what hasn't: passing tests on a computer isn't the same as having tried it on a phone.

## Handwriting

- `letter_shapes.gd` has the shapes: handwritten ones as taught in school, not those of a font.
  `OTHER_WAYS` has ways to write a digit that are just as right.
- `letter_try.gd` fits the whole shape to everything she has written. Only the shape counts: not size, place,
  order, direction or where the finger is lifted. It was stricter once, and that was no fun.
- "Med hjälp" shows a guide, but following it is optional. On "Själv" the guide comes after three mistakes.
- What's left half done goes away by itself after 2 seconds. Strokes made before the next letter is ready are kept for that one.
- After any change here, run all `tests/judge*.gd`. `tests/people.gd` has digits the way different people write them:
  when somebody's digit isn't accepted, add its shape there first.
- The bar of A, Å, Ä, H, E, F, f and t may be high or low and stick out (`BARS` in `letter_try.gd`): what counts is that it joins or crosses the right lines. Measure with `tests/judge_bars.gd`.
- When help comes and most of the letter is there, it stays, and only what's missing is shown. Otherwise it's from the beginning.

## Words

- A new word is one line in `core/words.gd`: the word and a picture, any picture in the project. Every game about words gets it from there,
  and makes pages and levels by length. Nothing else needs to change. The test `words` checks the whole list.
- When a new game brings pictures of things she has a word for, add them to the list.
- Two pictures that are easily mixed up go in `ALIKE` there, so that Läsa never shows them together.
- If the picture only exists inside a puzzle scene, lift it out with `FIGURES` in `make_scenes.py`.
- A game about words uses `Words.list()` and `Words.picture()`, never a list of its own.

## Colouring and puzzles

- A scene in `make_scenes.py` is written once and gives the outlines, a map of the areas, where the numbers are, and the picture in colour for the puzzle.
- The numbers are only a suggestion: any colour may be used anywhere, and nothing is ever filled in by itself.
  A stroke stays in the area where it began until the finger has clearly gone into another one (`stencil_canvas.gd`).
- Bare paper is exactly white. White paint is `#fafafa`, so that the two can be told apart and paint hides the numbers.
- When a stencil is started over, the old picture is put aside and can still be a puzzle.
- Puzzle pieces are cut from a seed, new every time. A piece only sticks to a piece that belongs beside it,
  or, if it's from the edge, to its place at the edge. A middle piece that lies right alone must not say so.
- 40 pieces are about 10 x 11 mm on the phone. Smaller than that is too small for a finger.
- Puzzles are made from our pictures, coloured stencils and the drawings from Rita. No gallery permission.

## The city (Brandkår, Polis and Ambulans)

- `CityMap` makes the streets: a maze with exactly one way to everything for the fire engine, an open city without dead ends for the police and the ambulance.
- The finger leads along the streets only (`follow`), so slipping across a house never gets anybody to the other side.
- Fire: she plans, then the engine drives. The way should be a good bit, but not the longest there is: that one leaves no wrong streets to choose.
- Police: the car always drives at the same speed, along the way she draws. Whoever it's after keeps moving, but is always slower. Nobody gets away.
- `CityDrive` is the driving that the police and the ambulance share.
- Ambulance: nothing worse than a scratch, a bump or tears, and no blood. The wrong thing from the bag just goes back.
  Its sign is a heart: the red cross is protected by law and mustn't be used.
- The thief is a friendly one and is caught without any violence.

## Bedtime (Godnatt)

- The order is hers: teeth, toilet, (hands,) pyjamas, bed. A step is a `NightStep` (`games/night/steps/`), with one thing to do at a time.
- `hint()` always shows what comes next: the test `night-all` plays the whole game by only doing what the hand shows.
- The animals share one body, so all clothes fit all of them. They are animals on purpose: they change clothes and sit on the toilet.
- The end is calm: dark, stars to touch and a lullaby, no fanfare. The lamp can be turned on again: not everybody likes the dark.
- Close-up faces must be friendly: a smile with white teeth, not a dark, wide open mouth. That was scary.

## The shops (Affär)

- It's about money: every price is whole kronor, the till adds up while she works, and every customer pays too much, so there's always change to give.
  Three customers, with at most 20, 50 and 100 kronor. Prices and orders are in `shop_orders.gd`: keep them so that all coins are needed.
- What to sell is a `ShopStep` (`games/shop/steps/`), and `change.gd` comes after each of them. A tap does the same as dragging.
- Any coins and notes are right as long as the sum is. With help a bar shows how much each of them fills.
  On her own she sees no answer until she has been wrong twice.
- The money has the colours and sizes of Swedish coins and notes, but our own pictures. Never copy the real ones.

## Testing

`tests/run.sh <Godot console exe> [folder for screenshots]` runs everything, twelve parts at a time, in a bit more than two minutes.
Set `parts="menu soup"` to run only some. On Windows it runs in Git Bash. Look at the screenshots too: they have shown faults that the checks missed.

## Building

    <Godot console exe> --headless --path . --export-debug Android build/lekstugan.apk

- Needs the export templates, JDK 17 and the Android SDK, set in Godot's editor settings.
- An update only installs over the old app if it's signed with the same key: Godot's `debug.keystore`, which isn't in the repository.
  Uninstalling the app deletes the drawings.
- An Android emulator has to be started with `-feature GLESDynamicVersion -gpu host`, or the app crashes at start.

The version in `export_presets.cfg` (code and name) is raised once for each push to GitHub, just before it, and not for every change:
everything since the last push goes into the same version. Builds in between keep the number, and can still be installed over each other.
A push with only small bug fixes keeps the number too.
Code and name go together: 0.10 has code 10, 0.11 gets 11. The code must never be lower than on a phone that has the app: then the update doesn't install.
