class_name StencilStore
## Her coloured pictures, in the app's private storage: only the colours, without the outlines.
## Each stencil has one that she's working on. When she starts it over, the old one is kept beside it.

static var folder := "user://stencils"

const SMALL := Vector2i(480, 333)


static func data(id: String) -> Dictionary:
	for stencil in StencilData.ALL:
		if stencil["id"] == id:
			return stencil
	return {}


static func art(id: String, kind: String) -> Texture2D:
	return load("res://games/coloring/art/%s_%s.png" % [id, kind])


static func path(file: String) -> String:
	return folder.path_join(file + ".png")


static func small_path(file: String) -> String:
	return folder.path_join("small").path_join(file + ".png")


static func has(id: String) -> bool:
	return FileAccess.file_exists(path(id))


static func save(colors: Image, id: String) -> bool:
	DirAccess.make_dir_recursive_absolute(folder.path_join("small"))
	var small := with_lines(colors, id)
	small.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_BILINEAR)
	return DrawingStore._write(colors, path(id)) and DrawingStore._write(small, small_path(id))


static func load_colors(id: String) -> Image:
	return DrawingStore._read(path(id))


static func load_small(file: String) -> Image:
	return DrawingStore._read(small_path(file))


## The finished picture, outlines and all.
static func load_picture(file: String) -> Image:
	var colors := DrawingStore._read(path(file))
	return with_lines(colors, stencil_of(file)) if colors else null


static func with_lines(colors: Image, id: String) -> Image:
	var picture := colors.duplicate() as Image
	var lines := art(id, "lines").get_image()
	lines.convert(Image.FORMAT_RGBA8)
	picture.blend_rect(lines, Rect2i(Vector2i.ZERO, lines.get_size()), Vector2i.ZERO)
	return picture


## All of them, newest first.
static func list() -> Array[String]:
	var files: Array[String] = []
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".png") and not file.ends_with(".tmp.png"):
				files.append(file.get_basename())
	files.sort_custom(func(a: String, b: String) -> bool:
		return FileAccess.get_modified_time(path(a)) > FileAccess.get_modified_time(path(b)))
	return files


static func stencil_of(file: String) -> String:
	return file.get_slice("@", 0)


## Puts the one she's working on aside. Returns what it's called then.
static func put_aside(id: String) -> String:
	var file := id + "@" + DrawingStore.new_id()
	_rename(id, file)
	return file


static func take_back(file: String) -> void:
	_rename(file, stencil_of(file))


static func _rename(from: String, to: String) -> void:
	DirAccess.rename_absolute(path(from), path(to))
	DirAccess.rename_absolute(small_path(from), small_path(to))
