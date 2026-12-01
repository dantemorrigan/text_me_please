class_name GameLocale
extends RefCounted
## Game language: the list of shipped locales, the saved choice and switching at runtime.
## Source strings in code are English msgids (gettext style); translations/*.po hold the rest.
## See docs/LOCALIZATION.md for the key rules and the migration plan.

const SECTION := "general"
const KEY := "language"
const DEFAULT := "ru"
const LANGUAGES: Array[Dictionary] = [
	{"code": "ru", "name": "Русский", "flag": preload("res://assets/menu/flags/flag_ru.png")},
	{"code": "en", "name": "English", "flag": preload("res://assets/menu/flags/flag_en.png")},
]


static func codes() -> Array[String]:
	var result: Array[String] = []
	for language in LANGUAGES:
		result.append(language.code)
	return result


static func info(code: String) -> Dictionary:
	for language in LANGUAGES:
		if language.code == code:
			return language
	return LANGUAGES[0]


## Reads the saved language (falls back to DEFAULT) and makes it current.
static func load_from(settings: ConfigFile) -> String:
	var code := str(settings.get_value(SECTION, KEY, DEFAULT))
	var forced := OS.get_environment("GAME_LOCALE")  # QA: GAME_LOCALE=en godot --script tests/...
	if not forced.is_empty():
		code = forced
	if code not in codes():
		code = DEFAULT
	apply(code)
	return code


static func apply(code: String) -> void:
	L10n._cache.clear()
	TranslationServer.set_locale(code if code in codes() else DEFAULT)


static func current() -> String:
	var locale := TranslationServer.get_locale().get_slice("_", 0)
	return locale if locale in codes() else DEFAULT


## The next language in the list, wrapping around; step -1 goes back.
static func cycle(code: String, step: int = 1) -> String:
	var list := codes()
	var index := maxi(0, list.find(code))
	return list[posmod(index + step, list.size())]
