# Lekstugan

One Android app with a menu of mini-games for a five-year-old, in Swedish. No ads, no purchases, no internet.
Made with Godot 4.7.2 (GDScript only, `gl_compatibility`), landscape, 2240x1080.

## Who it's for

- A child who can't read yet, or only a little: large picture buttons, nothing important only in text.
- Everything on screen is in Swedish. Code, comments and file names are in English.
- Nothing can be lost by accident, nothing has a time limit, and mistakes are met kindly.
- The phone it's made for is a Huawei P20 Pro: 2240x1080 with a notch, Android 8.1-10. Use `SafeArea` for everything on the screen.

## Where things are

- `core/games.gd` lists the games in the menu. A new game is a folder in `games/` and a line there.
- `core/`: autoloads `Settings`, `Sounds`, `Nav` and `Meadow` (the living background), and shared parts such as `IconButton`.
- `core/writing/`: handwriting, shared by Bokstäver, Ord, Siffror and Räkna.
- `tools/`: makes all art and sound. `tests/`: not part of the app.

## Rules

- Words the child sees are made with `GameLabel.create`, so that they follow the setting for capitals only.
- Pictures come from `uv run tools/make_art.py` and sounds from `uv run tools/make_sounds.py`. Don't edit the finished files.
- No faces on food that is cracked, chopped or eaten on screen. Packages, tools and bowls may have them.
- Settings are for grown-ups, behind a multiplication or division that's asked every time.
- Draw things once and move the nodes. Drawing many shapes again in every frame is slow on a phone.
- Python is always run with `uv`.

## Handwriting

- `letter_shapes.gd` has the shapes: handwritten ones as taught in school, not those of a font.
  `OTHER_WAYS` has ways to write a digit that are just as right.
- `letter_try.gd` fits the whole shape to everything she has written. Only the shape counts: not size, place,
  order, direction or where the finger is lifted. It was stricter once, and that was no fun.
- "Med hjälp" shows a guide, but following it is optional. On "Själv" the guide comes after three mistakes, from the beginning.
- What's left half done goes away by itself after 2 seconds. Strokes made before the next letter is ready are kept for that one.
- After any change here, run all four `tests/judge*.gd`. `tests/people.gd` has digits the way different people write them:
  when somebody's digit isn't accepted, add its shape there first.

## Testing

`tests/run.sh <Godot console exe> [folder for screenshots]` runs everything, twelve parts at a time, in about two minutes.
Set `parts="menu soup"` to run only some. Look at the screenshots too: they have shown faults that the checks missed.

## Building

    <Godot console exe> --headless --path . --export-debug Android build/lekstugan.apk

- Needs the export templates, JDK 17 and the Android SDK, set in Godot's editor settings.
- Raise `version/code` and `version/name` in `export_presets.cfg` for each build that goes to a phone.
- An update only installs over the old app if it's signed with the same key: Godot's `debug.keystore`, which isn't in the repository.
  Uninstalling the app deletes the drawings.
- An Android emulator has to be started with `-feature GLESDynamicVersion -gpu host`, or the app crashes at start.
