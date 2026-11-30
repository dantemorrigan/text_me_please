class_name ShiftSaves
extends RefCounted

const AUTO := "auto"
const MANUAL := "manual"
const VERSION := 1
const MAGIC := 0x544D5053
const HEADER_SIZE := 40
const MAX_PAYLOAD := 16 * 1024 * 1024


static func _path(slot: String) -> String:
	return "user://shift_%s.save" % slot


static func exists(slot: String) -> bool:
	return FileAccess.file_exists(_path(slot))


static func read(slot: String) -> Dictionary:
	var file := FileAccess.open(_path(slot), FileAccess.READ)
	if file == null or file.get_length() < HEADER_SIZE or file.get_32() != MAGIC:
		return {}
	var length := file.get_32()
	if length <= 0 or length > MAX_PAYLOAD or file.get_length() != HEADER_SIZE + length:
		return {}
	var checksum := file.get_buffer(32)
	var payload := file.get_buffer(length)
	if checksum != _digest(payload):
		return {}
	var data: Variant = bytes_to_var(payload)
	if not data is Dictionary or data.get("version") != VERSION:
		return {}
	for key in ["session", "shop", "night", "personal", "replies", "cameras", "desktop"]:
		if not data.get(key) is Dictionary:
			return {}
	return data


static func write(slot: String, data: Dictionary) -> Error:
	var directory_error := DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	if directory_error != OK:
		return directory_error
	data["version"] = VERSION
	var payload := var_to_bytes(data)
	if payload.size() > MAX_PAYLOAD:
		return ERR_OUT_OF_MEMORY
	var path := _path(slot)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_32(MAGIC)
	file.store_32(payload.size())
	file.store_buffer(_digest(payload))
	file.store_buffer(payload)
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(temporary, path)
	if error != OK:
		DirAccess.remove_absolute(temporary)
	return error


static func remove(slot: String) -> Error:
	return DirAccess.remove_absolute(_path(slot)) if exists(slot) else OK


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(bytes)
	return hash.finish()
