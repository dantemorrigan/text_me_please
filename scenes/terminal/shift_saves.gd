class_name ShiftSaves
extends RefCounted

const AUTO := "auto"
const MANUAL := "manual"
const VERSION := 1
const MAGIC := 0x544D5053
const HEADER_SIZE := 40
const MAX_PAYLOAD := 16 * 1024 * 1024
const REQUIRED_FIELDS := {
	"session": {
		TYPE_INT: ["minute", "call_serial", "next_call"],
		TYPE_ARRAY: ["cases", "journal", "crews", "dispatch_actions", "police_messages", "police_reports"],
		TYPE_DICTIONARY: ["incoming", "addresses", "crew_return_due", "call"],
	},
	"shop": {TYPE_INT: ["shift", "balance"]},
	"night": {
		TYPE_INT: ["brief_step", "demo_step", "summary_wage", "score", "next_doze"],
		TYPE_BOOL: ["demo_viewed", "summary_ready", "finished_briefing", "debrief_due", "intro_due"],
		TYPE_DICTIONARY: ["stamina", "outcomes", "offered", "cat_asked", "warning_levels"],
		TYPE_FLOAT: ["intro_delay"],
		TYPE_STRING: ["boss_callback"],
	},
	"personal": {
		TYPE_ARRAY: ["messages"], TYPE_BOOL: ["waiting", "typing", "offered", "angry"],
		TYPE_INT: ["shift", "phase"], TYPE_FLOAT: ["reply_delay"],
	},
	"replies": {TYPE_ARRAY: ["asked_police"], TYPE_DICTIONARY: ["police_needs_location", "pending"]},
	"cameras": {TYPE_ARRAY: ["signals"], TYPE_DICTIONARY: ["doors"], TYPE_INT: ["selected"]},
	"desktop": {
		TYPE_ARRAY: ["opened", "visible_apps"],
		TYPE_DICTIONARY: ["unread", "offline_notified", "delivery_notified"],
		TYPE_STRING: ["active_app", "selected_case", "transcript_case", "selected_crew"],
		TYPE_BOOL: ["showing_personal"],
	},
}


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
	return data if _valid_state(data) else {}


static func _valid_state(data: Dictionary) -> bool:
	for key: String in REQUIRED_FIELDS:
		var section: Variant = data.get(key)
		if not section is Dictionary:
			return false
		var required: Dictionary = REQUIRED_FIELDS[key]
		for type: int in required:
			for field: String in required[type]:
				if typeof(section.get(field)) != type:
					return false
	return data.session.minute >= 0 and data.session.minute <= DispatchSession.SHIFT_END + DispatchSession.OVERTIME_LIMIT \
		and data.shop.shift >= 1 and data.shop.balance >= 0 \
		and _valid_cameras(data.cameras.signals) and _valid_stock(data.shop) \
		and _valid_pending_replies(data.replies.pending) and _valid_stamina(data.night.stamina)


static func _valid_stamina(stamina: Dictionary) -> bool:
	for need in ["awake", "thirst", "full"]:
		var value: Variant = stamina.get(need)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value < 0 or value > 100:
			return false
	return true


static func _valid_pending_replies(pending: Dictionary) -> bool:
	for thread in pending:
		var queue: Variant = pending[thread]
		if not thread is String or not queue is Array or queue.is_empty():
			return false
		for reply in queue:
			if (not reply is Dictionary or not reply.get("text") is String
					or not reply.get("role") is String or not reply.get("speaker") is String
					or not reply.get("route") is Dictionary or not reply.get("merge_key") is String):
				return false
	return true


static func _valid_cameras(signals: Array) -> bool:
	if signals.size() != SurveillanceSystem.CHANNELS.size():
		return false
	for state in signals:
		if not state is int or state not in SurveillanceSystem.SignalState.values():
			return false
	return true


static func _valid_stock(shop: Dictionary) -> bool:
	var cart: Variant = shop.get("cart", {})
	var orders: Variant = shop.get("orders", [])
	if not cart is Dictionary or not orders is Array:
		return false
	var loaded: Variant = shop.get("local_loaded", {})
	if not loaded is Dictionary:
		return false
	for id in loaded:
		if not ShopAccount.LOCAL_SUPPLIES.has(id) or not loaded[id] is int or loaded[id] < 0 or loaded[id] > ShopAccount.LOCAL_PORTIONS:
			return false
	for key in cart:
		var line: Variant = cart[key]
		if not _valid_product_line(line):
			return false
		if key != line.id and key != ShopAccount.cart_key(line.id, str(line.get("target", ""))):
			return false
	for order in orders:
		if not order is Dictionary or not order.get("number") is int or not order.get("lines") is Array:
			return false
		for line in order.lines:
			if not _valid_product_line(line):
				return false
	return true


static func _valid_product_line(line: Variant) -> bool:
	return line is Dictionary and ShopAccount.PRODUCTS.has(line.get("id")) \
		and line.get("quantity") is int and line.quantity >= 1 and line.quantity <= ShopAccount.LIMIT \
		and (line.id != "camera" or (line.quantity == 1 and ShopAccount.PRODUCTS.camera.targets.has(line.get("target"))))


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
