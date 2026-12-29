class_name DrawingStore
## Saves drawings as PNG files in the app's private storage.

static var folder := "user://drawings"

const THUMB_WIDTH := 480


static func save(image: Image, id: String) -> bool:
	DirAccess.make_dir_recursive_absolute(folder.path_join("thumbs"))
	var thumb := image.duplicate() as Image
	thumb.resize(THUMB_WIDTH, roundi(float(THUMB_WIDTH) * image.get_height() / image.get_width()),
			Image.INTERPOLATE_BILINEAR)
	return _write(image, picture_path(id)) and _write(thumb, thumb_path(id))


## Newest first.
static func list() -> Array[String]:
	var ids: Array[String] = []
	if not DirAccess.dir_exists_absolute(folder):
		return ids
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".png") and not file.ends_with(".tmp.png"):
			ids.append(file.get_basename())
	ids.sort()
	ids.reverse()
	return ids


static func load_picture(id: String) -> Image:
	return _read(picture_path(id))


static func load_thumb(id: String) -> Image:
	var thumb := _read(thumb_path(id))
	return thumb if thumb else _read(picture_path(id))


static func delete(id: String) -> void:
	DirAccess.remove_absolute(picture_path(id))
	DirAccess.remove_absolute(thumb_path(id))


static func new_id() -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	return "%s-%03d" % [stamp, Time.get_ticks_msec() % 1000]


static func picture_path(id: String) -> String:
	return folder.path_join(id + ".png")


static func thumb_path(id: String) -> String:
	return folder.path_join("thumbs").path_join(id + ".png")


# Writes to a temporary file first, so a crash can't ruin an existing drawing.
static func _write(image: Image, path: String) -> bool:
	var temp := path.get_basename() + ".tmp.png"
	if image.save_png(temp) != OK:
		return false
	return DirAccess.rename_absolute(temp, path) == OK


static func _read(path: String) -> Image:
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image
