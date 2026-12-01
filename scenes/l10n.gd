class_name L10n
extends RefCounted
## Runtime text helpers. Story/UI source strings are Russian msgids; translations/terminal.en.po
## maps them to English. `t()` works anywhere (also in static funcs); `data()` translates the
## string values of const story data (Cyrillic dictionary keys too; other values are left alone).

static var _cache := {}
static var _cache_locale := ""


static func t(text: String) -> String:
	return TranslationServer.translate(text)


static func is_source_locale() -> bool:
	return GameLocale.current() == GameLocale.DEFAULT


## Returns `source` with every string value translated; memoised per locale under `key`.
static func data(key: StringName, source: Variant) -> Variant:
	if is_source_locale():
		return source
	var locale := GameLocale.current()
	if _cache_locale != locale:
		_cache.clear()
		_cache_locale = locale
	if not _cache.has(key):
		_cache[key] = walk(source)
	return _cache[key]


static func walk(value: Variant) -> Variant:
	match typeof(value):
		TYPE_STRING:
			return TranslationServer.translate(value) if _has_cyrillic(value) else value
		TYPE_ARRAY:
			var list: Array = value.duplicate()
			for index in range(list.size()):
				list[index] = walk(list[index])
			return list
		TYPE_DICTIONARY:
			var map: Dictionary = value.duplicate()
			map.clear()
			for key in value:
				map[walk(key)] = walk(value[key])
			return map
	return value


static func _has_cyrillic(text: String) -> bool:
	for index in range(text.length()):
		var code := text.unicode_at(index)
		if code >= 0x400 and code <= 0x4FF:
			return true
	return false
