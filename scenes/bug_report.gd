class_name BugReport
extends RefCounted
## "Report a Problem" and "Feedback": a short technical report (game version, OS, language,
## screen, last log lines) sent by mail to GameLinks.FEEDBACK_EMAIL, copied to the clipboard or
## found by hand in the log file. No personal data: home folders and e-mail addresses are masked.

const MAIL_BODY_LIMIT := 1600


static func report_text(log_lines: int = 25) -> String:
	var screen := DisplayServer.screen_get_size()
	var lines := PackedStringArray([
		"Text Me Please %s" % GameLog.version(),
		"OS: %s %s" % [OS.get_name(), OS.get_version()],
		"Device: %s" % OS.get_model_name(),
		"Video: %s" % RenderingServer.get_video_adapter_name(),
		"Language: %s (system %s)" % [GameLocale.current(), OS.get_locale_language()],
		"Screen: %dx%d" % [screen.x, screen.y],
		"Errors this run: %d" % GameLog.error_count(),
		"--- log ---",
	])
	lines.append_array(GameLog.recent(log_lines))
	return scrub("\n".join(lines))


## Masks user names in paths and e-mail addresses so the report carries no personal data.
static func scrub(text: String) -> String:
	var result := text
	for folder in [OS.get_user_data_dir(), OS.get_environment("HOME"), OS.get_environment("USERPROFILE")]:
		if folder.length() > 3:
			result = result.replace(folder, "~")
	var patterns := {
		"(?i)/(Users|home)/[^/\\s]+": "/$1/~",
		"(?i)[A-Z]:\\\\Users\\\\[^\\\\\\s]+": "C:\\Users\\~",
		"[\\w.+-]+@[\\w-]+\\.[\\w.]+": "<email>",
	}
	for pattern: String in patterns:
		var regex := RegEx.create_from_string(pattern)
		result = regex.sub(result, patterns[pattern], true)
	return result


## kind: "bug" for problem reports, "feedback" for the demo feedback button.
static func mail_url(kind: String = "bug") -> String:
	var subject := "Text Me Please %s · %s" % [GameLog.version(),
		"bug report" if kind == "bug" else "feedback"]
	var intro := TranslationServer.translate("Describe what happened:") if kind == "bug" \
		else TranslationServer.translate("Your feedback:")
	var report := report_text(12 if kind == "bug" else 4)
	if report.length() > MAIL_BODY_LIMIT:
		report = report.right(MAIL_BODY_LIMIT)
	var body := "%s\n\n\n\n-----\n%s" % [intro, report]
	return "mailto:%s?subject=%s&body=%s" % [GameLinks.FEEDBACK_EMAIL, subject.uri_encode(), body.uri_encode()]


static func open_mail(kind: String = "bug") -> Error:
	return OS.shell_open(mail_url(kind))


static func copy_report() -> void:
	DisplayServer.clipboard_set(report_text(40))


static func can_open_log_folder() -> bool:
	return not OS.has_feature("mobile") and not OS.has_feature("web")


static func open_log_folder() -> Error:
	return OS.shell_show_in_file_manager(GameLog.log_path())
