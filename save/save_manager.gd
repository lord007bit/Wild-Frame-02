class_name SaveManager
extends RefCounted
## Atomic versioned save/load persistence (`res://save/`, PLAN.md §11.2, §13 Stage 5, §23).
## Writes `slot.json.tmp` -> rotates previous `slot.json` to `slot.json.bak` -> renames
## `.tmp` into place, embeds SHA-256 payload checksum, and auto-recovers from `.bak`
## if primary JSON or checksum is corrupted.

var save_dir: String = "user://saves"


func configure(p_save_dir: String = "user://saves") -> void:
	save_dir = p_save_dir
	var abs_dir: String = ProjectSettings.globalize_path(save_dir)
	DirAccess.make_dir_recursive_absolute(abs_dir)


func get_slot_path(slot_id: StringName = &"slot_01") -> String:
	return save_dir.path_join("%s.json" % String(slot_id))


func get_backup_path(slot_id: StringName = &"slot_01") -> String:
	return save_dir.path_join("%s.json.bak" % String(slot_id))


func has_save(slot_id: StringName = &"slot_01") -> bool:
	return FileAccess.file_exists(get_slot_path(slot_id)) or FileAccess.file_exists(get_backup_path(slot_id))


func save_payload_atomic(payload: Dictionary, slot_id: StringName = &"slot_01") -> bool:
	configure(save_dir)
	var migrated: Dictionary = SaveSchemaMigrator.migrate_to_latest(payload)
	migrated["saved_at_iso"] = Time.get_datetime_string_from_system(true)

	var raw_json: String = JSON.stringify(migrated, "\t", true)
	var norm_parser := JSON.new()
	if norm_parser.parse(raw_json) != OK or not (norm_parser.data is Dictionary):
		return false
	var norm_payload: Dictionary = norm_parser.data as Dictionary
	var canonical_json: String = JSON.stringify(norm_payload, "\t", true)
	var envelope: Dictionary = {
		"envelope_version": 1,
		"sha256": canonical_json.sha256_text(),
		"payload": norm_payload,
	}
	var final_text: String = JSON.stringify(envelope, "\t", true)

	var target_path: String = get_slot_path(slot_id)
	var tmp_path: String = target_path + ".tmp"
	var bak_path: String = get_backup_path(slot_id)

	var wf: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if wf == null:
		return false
	wf.store_string(final_text)
	wf.flush()
	wf = null

	var abs_target: String = ProjectSettings.globalize_path(target_path)
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_bak: String = ProjectSettings.globalize_path(bak_path)

	if FileAccess.file_exists(target_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(abs_bak)
		DirAccess.rename_absolute(abs_target, abs_bak)

	if FileAccess.file_exists(target_path):
		DirAccess.remove_absolute(abs_target)
	var err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK:
		return false

	Signals.save_completed.emit(slot_id, SaveSchemaMigrator.CURRENT_VERSION)
	return true


func load_payload(slot_id: StringName = &"slot_01") -> Dictionary:
	var primary_path: String = get_slot_path(slot_id)
	var bak_path: String = get_backup_path(slot_id)

	var primary_res: Dictionary = _try_parse_and_verify_file(primary_path)
	if bool(primary_res["ok"]):
		var migrated: Dictionary = SaveSchemaMigrator.migrate_to_latest(primary_res["payload"] as Dictionary)
		Signals.load_completed.emit(slot_id, int(migrated["schema_version"]))
		return {
			"ok": true,
			"recovered_from_backup": false,
			"payload": migrated,
		}

	var bak_res: Dictionary = _try_parse_and_verify_file(bak_path)
	if bool(bak_res["ok"]):
		var migrated_bak: Dictionary = SaveSchemaMigrator.migrate_to_latest(bak_res["payload"] as Dictionary)
		Signals.load_completed.emit(slot_id, int(migrated_bak["schema_version"]))
		return {
			"ok": true,
			"recovered_from_backup": true,
			"payload": migrated_bak,
		}

	return {
		"ok": false,
		"recovered_from_backup": false,
		"payload": SaveSchemaMigrator.create_default_v1_payload(),
	}


## Verified, migrated payload for menu summaries — same recovery as `load_payload` but
## emits no `load_completed` (the game must not react to the front-end browsing slots).
func peek_payload(slot_id: StringName = &"slot_01") -> Dictionary:
	for path: String in [get_slot_path(slot_id), get_backup_path(slot_id)]:
		var res: Dictionary = _try_parse_and_verify_file(path)
		if bool(res["ok"]):
			return {"ok": true, "payload": SaveSchemaMigrator.migrate_to_latest(res["payload"] as Dictionary)}
	return {"ok": false, "payload": {}}


func delete_slot(slot_id: StringName = &"slot_01") -> void:
	for p: String in [get_slot_path(slot_id), get_backup_path(slot_id), get_slot_path(slot_id) + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _try_parse_and_verify_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "payload": {}}
	var text: String = FileAccess.get_file_as_string(path)
	if text.strip_edges().is_empty():
		return {"ok": false, "payload": {}}

	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {"ok": false, "payload": {}}

	var root_d: Dictionary = json.data as Dictionary
	if root_d.has("envelope_version") and root_d.has("payload"):
		if not (root_d["payload"] is Dictionary):
			return {"ok": false, "payload": {}}
		var pay: Dictionary = root_d["payload"] as Dictionary
		var expected_sha: String = str(root_d.get("sha256", ""))
		if not expected_sha.is_empty():
			var recomputed: String = JSON.stringify(pay, "\t", true).sha256_text()
			if recomputed != expected_sha:
				return {"ok": false, "payload": {}}
		return {"ok": true, "payload": pay}

	# Raw unwrapped JSON (e.g. legacy v0 save file)
	return {"ok": true, "payload": root_d}
