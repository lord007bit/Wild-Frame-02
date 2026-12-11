class_name PhotoGalleryStore
extends RefCounted
## Atomic disk + JSON gallery index store for captured `PhotoRecord` items
## (`res://photography/storage/`, PLAN.md §5.3, §11, §21.2).

var base_dir: String = "user://gallery"
var records: Array[PhotoRecord] = []


func configure(storage_dir: String = "user://gallery") -> void:
	base_dir = storage_dir
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base_dir))
	load_index()


func save_photo(record: PhotoRecord) -> bool:
	if record == null:
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base_dir))

	var has_full: bool = record.full_image != null and not record.full_image.is_empty()
	if has_full:
		# Full-resolution photo as a high-quality JPEG; the 320 px proxy stays in memory
		# for scoring and the histogram (#15).
		var jpg_rel: String = base_dir.path_join("%s.jpg" % String(record.photo_id))
		var thumb_full_rel: String = base_dir.path_join("%s_thumb.png" % String(record.photo_id))
		record.full_image.save_jpg(jpg_rel, 0.92)
		var thumb_full: Image = record.full_image.duplicate() as Image
		thumb_full.resize(320, 180, Image.INTERPOLATE_LANCZOS)
		thumb_full.save_png(thumb_full_rel)
		record.thumbnail_image = thumb_full
		record.image_path = jpg_rel
		record.thumb_path = thumb_full_rel
		record.full_image = null
	elif record.captured_image != null and not record.captured_image.is_empty():
		var img_rel: String = base_dir.path_join("%s.png" % String(record.photo_id))
		var thumb_rel: String = base_dir.path_join("%s_thumb.png" % String(record.photo_id))
		record.captured_image.save_png(img_rel)
		var thumb: Image = record.captured_image.duplicate() as Image
		thumb.resize(160, 90, Image.INTERPOLATE_BILINEAR)
		thumb.save_png(thumb_rel)
		record.thumbnail_image = thumb
		record.image_path = img_rel
		record.thumb_path = thumb_rel

	records.push_front(record)
	return _write_index_atomic()


func toggle_favorite(photo_id: StringName) -> bool:
	for rec: PhotoRecord in records:
		if rec.photo_id == photo_id:
			rec.is_favorite = not rec.is_favorite
			_write_index_atomic()
			return rec.is_favorite
	return false


func delete_photo(photo_id: StringName) -> bool:
	for i: int in range(records.size()):
		if records[i].photo_id == photo_id:
			var rec: PhotoRecord = records[i]
			if rec.image_path != "" and FileAccess.file_exists(rec.image_path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(rec.image_path))
			if rec.thumb_path != "" and FileAccess.file_exists(rec.thumb_path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(rec.thumb_path))
			records.remove_at(i)
			_write_index_atomic()
			return true
	return false


func clear_all() -> void:
	for rec: PhotoRecord in records.duplicate():
		delete_photo(rec.photo_id)
	records.clear()
	_write_index_atomic()


func load_index() -> void:
	records.clear()
	var idx_path: String = base_dir.path_join("gallery_index.json")
	if not FileAccess.file_exists(idx_path):
		return
	var f: FileAccess = FileAccess.open(idx_path, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var items: Array = (parsed as Dictionary).get("photos", []) as Array
	for item_v: Variant in items:
		if item_v is Dictionary:
			var rec: PhotoRecord = PhotoRecord.from_metadata_dict(item_v as Dictionary)
			if rec.thumb_path != "" and FileAccess.file_exists(rec.thumb_path):
				rec.thumbnail_image = Image.load_from_file(rec.thumb_path)
			records.append(rec)


func _write_index_atomic() -> bool:
	var payload: Array[Dictionary] = []
	for rec: PhotoRecord in records:
		payload.append(rec.to_metadata_dict())
	var doc: Dictionary = {
		"schema": "wild_frame.gallery.v1",
		"count": payload.size(),
		"photos": payload,
	}
	var tmp_path: String = base_dir.path_join("gallery_index.json.tmp")
	var final_path: String = base_dir.path_join("gallery_index.json")
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(doc, "\t"))
	f.close()
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_final: String = ProjectSettings.globalize_path(final_path)
	var err: Error = DirAccess.rename_absolute(abs_tmp, abs_final)
	return err == OK
