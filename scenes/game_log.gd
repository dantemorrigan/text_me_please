class_name GameLog
extends Logger
## Keeps the last lines Godot prints (messages, warnings and errors) in memory for problem
## reports. Godot also writes everything to user://logs/godot.log (file logging is on for every
## platform in project.godot). Logger callbacks may come from any thread, hence the mutex.
## Never print from here: printing goes back through the logger.

const MAX_LINES := 80

static var _instance: GameLog

var _lines: PackedStringArray = []
var _errors := 0
var _mutex := Mutex.new()


## Starts capturing once per run; later calls do nothing.
static func start() -> void:
	if _instance != null:
		return
	_instance = GameLog.new()
	OS.add_logger(_instance)
	print("Text Me Please %s · %s · %s" % [version(), OS.get_name(), OS.get_locale()])


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "dev"))


static func log_path() -> String:
	var path := str(ProjectSettings.get_setting("debug/file_logging/log_path", "user://logs/godot.log"))
	return ProjectSettings.globalize_path(path)


static func recent(count: int = 30) -> PackedStringArray:
	if _instance == null:
		return PackedStringArray()
	return _instance._tail(count)


static func error_count() -> int:
	return 0 if _instance == null else _instance._error_total()


func _log_message(message: String, _error: bool) -> void:
	for line in message.strip_edges().split("\n", false):
		_push(line)


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
	var kinds := ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"]
	var kind: String = kinds[error_type] if error_type >= 0 and error_type < kinds.size() else "ERROR"
	_mutex.lock()
	if error_type != ERROR_TYPE_WARNING:
		_errors += 1
	_mutex.unlock()
	_push("%s: %s (%s:%d %s)" % [kind, rationale if not rationale.is_empty() else code, file.get_file(), line, function])


func _push(line: String) -> void:
	_mutex.lock()
	_lines.append("[%s] %s" % [Time.get_time_string_from_system(), line.left(300)])
	if _lines.size() > MAX_LINES:
		_lines = _lines.slice(_lines.size() - MAX_LINES)
	_mutex.unlock()


func _tail(count: int) -> PackedStringArray:
	_mutex.lock()
	var result := _lines.slice(maxi(0, _lines.size() - count))
	_mutex.unlock()
	return result


func _error_total() -> int:
	_mutex.lock()
	var total := _errors
	_mutex.unlock()
	return total
