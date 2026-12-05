class_name StoryData
extends RefCounted

const NIGHTS_DIR := "res://data/story/nights"
const CHARACTERS_PATH := "res://data/story/characters.json"

static var _cache: Dictionary = {}


static func reload() -> void:
	_cache.clear()


static func night_path(shift: int) -> String:
	return "%s/night_%d.json" % [NIGHTS_DIR, shift]


static func night_data(shift: int) -> Dictionary:
	if _cache.has(shift):
		return _cache[shift]
	var path := night_path(shift)
	if not FileAccess.file_exists(path):
		_cache[shift] = {}
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		_cache[shift] = parsed
		return parsed
	_cache[shift] = {}
	return {}


static func has_override(shift: int) -> bool:
	var data := night_data(shift)
	if data.is_empty():
		return false
	if shift > ShopAccount.LAST_CAMPAIGN_SHIFT:
		return data.get("enabled", true)
	return bool(data.get("override", false))


static func max_shift() -> int:
	var highest := ShopAccount.LAST_CAMPAIGN_SHIFT
	var dir := DirAccess.open(NIGHTS_DIR)
	if dir == null:
		return highest
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if not dir.current_is_dir() and name.begins_with("night_") and name.ends_with(".json"):
			var num_str := name.trim_prefix("night_").trim_suffix(".json")
			if num_str.is_valid_int():
				var num := num_str.to_int()
				if num > highest:
					var data := night_data(num)
					if not data.is_empty() and data.get("enabled", true):
						highest = num
		name = dir.get_next()
	dir.list_dir_end()
	return highest


static func incidents_for(shift: int) -> Array:
	var data := night_data(shift)
	var raw: Variant = data.get("cases", [])
	if not (raw is Array):
		return []
	var result: Array = []
	for item in raw:
		if not (item is Dictionary):
			continue
		var entry: Dictionary = {
			"id": str(item.get("id", "custom-%d" % result.size())),
			"minute": int(item.get("minute", 30)),
			"name": str(item.get("name", "")),
			"avatar": str(item.get("avatar", "masculine")),
			"address": str(item.get("address", "")),
			"street": str(item.get("street", "")),
			"unit": str(item.get("unit", "")),
			"issue": str(item.get("issue", "")),
			"text": str(item.get("text", "")),
		}
		if bool(item.get("phone", false)):
			entry["phone"] = true
			var voice := str(item.get("voice", ""))
			if not voice.is_empty():
				entry["voice"] = voice
		var crew := str(item.get("crew", ""))
		if crew == "any":
			entry["any_crew"] = true
		elif not crew.is_empty():
			entry["crew"] = crew
		if bool(item.get("any_crew", false)):
			entry["any_crew"] = true
		if bool(item.get("police", false)):
			entry["police"] = true
		if bool(item.get("no_crew", false)):
			entry["no_crew"] = true
		var priority := str(item.get("priority", ""))
		if priority in ["urgent", "routine"]:
			entry["priority"] = priority
		var window := int(item.get("window", 0))
		if window > 0:
			entry["window"] = window
		var done := str(item.get("done", ""))
		if not done.is_empty():
			entry["done"] = done
		var expiry := str(item.get("expiry", ""))
		if not expiry.is_empty():
			entry["expiry"] = expiry
		var resolution := str(item.get("success_resolution", ""))
		if not resolution.is_empty():
			entry["success_resolution"] = resolution
		result.append(entry)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.minute) < int(b.minute))
	return result if L10n.is_source_locale() else L10n.walk(result)


static func questions_for(shift: int) -> Dictionary:
	var data := night_data(shift)
	var raw: Variant = data.get("cases", [])
	if not (raw is Array):
		return {}
	var output: Dictionary = {}
	for item in raw:
		if not (item is Dictionary):
			continue
		var case_id := str(item.get("id", ""))
		var qs: Variant = item.get("questions", [])
		if case_id.is_empty():
			continue
		var list: Array = []
		if qs is Array:
			for q in qs:
				if q is Dictionary:
					var prompt := str(q.get("prompt", "")).strip_edges()
					var answer := str(q.get("answer", "")).strip_edges()
					if prompt.is_empty() or answer.is_empty():
						continue
					var row: Array = [prompt, answer]
					var fwd_label := str(q.get("forward_label", "")).strip_edges()
					var fwd_text := str(q.get("forward_text", "")).strip_edges()
					if not fwd_label.is_empty() and not fwd_text.is_empty():
						row.append(fwd_label)
						row.append(fwd_text)
						if bool(q.get("reveals_specialty", false)):
							row.append(true)
					list.append(row)
				elif q is Array and q.size() >= 2:
					list.append(q)
		output[case_id] = list
	return output if L10n.is_source_locale() else L10n.walk(output)


static func briefing_for(shift: int) -> Array:
	var data := night_data(shift)
	var raw: Variant = data.get("briefing", [])
	if not (raw is Array):
		return []
	var out: Array = []
	for item in raw:
		if not (item is Dictionary):
			continue
		var line := str(item.get("line", "")).strip_edges()
		if line.is_empty():
			continue
		out.append({
			"line": line,
			"app": str(item.get("app", "Dispatch")),
			"label": str(item.get("label", "")),
			"steps": item.get("steps", []),
		})
	return out if L10n.is_source_locale() else L10n.walk(out)


static func personal_messages_for(shift: int, chronological: bool = false) -> Array:
	var data := night_data(shift)
	var raw: Variant = data.get("personal_messages", [])
	if not (raw is Array):
		return []
	var out: Array = []
	for item in raw:
		if item is Dictionary and not str(item.get("text", "")).strip_edges().is_empty():
			out.append(item)
	if chronological:
		# Keep the editor's order when several messages share a minute.
		for index in range(1, out.size()):
			var entry: Dictionary = out[index]
			var position := index
			while position > 0 and int(out[position - 1].get("minute", 120)) > int(entry.get("minute", 120)):
				out[position] = out[position - 1]
				position -= 1
			out[position] = entry
	return out if L10n.is_source_locale() else L10n.walk(out)


static func camera_faults_for(shift: int) -> Dictionary:
	var data := night_data(shift)
	var events: Dictionary = data.get("events", {}) if data.get("events") is Dictionary else {}
	var raw: Variant = events.get("camera_faults", [])
	var out: Dictionary = {}
	if raw is Array:
		for item in raw:
			if item is Dictionary:
				out[int(item.get("minute", 160))] = clampi(int(item.get("camera", 1)), 0, 2)
	return out
