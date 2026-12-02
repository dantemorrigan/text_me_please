class_name JournalView
extends RefCounted
## Shift Log formatting: colour per entry type, accents for times, case numbers, addresses and
## crews, and clickable links in the entry details. Links carry meta strings handled by
## DispatchApps: "case:<id>", "address:<address id>", "crew:<crew id>", "log:<journal index>".

const KIND_TAGS := {"Calls": "Звонок", "Messages": "Сообщение", "Dispatches": "Выезд"}
const CASE_ID := "\\b[A-Z]{2}-\\d{3}\\b"
const TIME := "\\b\\d{1,2}:\\d{2} [AP]M\\b"
## A call transcript line: "1:06 AM  Resident: text".
const SPEAKER := "(?m)^(\\d{1,2}:\\d{2} [AP]M)  ([^:\\n]{1,32}):"


static func kind_color(kind: String) -> Color:
	match kind:
		"Calls":
			return TerminalUI.AMBER
		"Messages":
			return TerminalUI.BLUE
		"Dispatches":
			return TerminalUI.GREEN
	return TerminalUI.SOFT


static func kind_tag(kind: String) -> String:
	return L10n.t(KIND_TAGS.get(kind, kind))


## Title colour: the entry's tone (case opened, closed, missed call…) or else its type colour.
static func title_color(entry: Dictionary) -> Color:
	var tone: String = entry.get("tone", "")
	return kind_color(entry.kind) if tone.is_empty() else TerminalUI.status_color(tone)


static func escape(text: String) -> String:
	return text.replace("[", "[lb]")


static func hex(color: Color) -> String:
	return "#" + color.to_html(false)


static func paint(text: String, color: Color, bold: bool = false) -> String:
	var body := "[b]%s[/b]" % text if bold else text
	return "[color=%s]%s[/color]" % [hex(color), body]


static func link(meta: String, text: String, color: Color) -> String:
	return "[url=%s]%s[/url]" % [meta, paint(text, color, true)]


static func stamp(time: String) -> String:
	return "[code]%s[/code]" % paint(escape(time), TerminalUI.SOFT)


static func rich(parent: Node, size: int, interactive: bool = true) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.add_theme_font_override("normal_font", TerminalUI.SANS)
	label.add_theme_font_override("bold_font", TerminalUI.BOLD)
	label.add_theme_font_override("italics_font", TerminalUI.ITALIC)
	label.add_theme_font_override("mono_font", TerminalUI.MONO)
	for slot in ["normal_font_size", "bold_font_size", "italics_font_size", "mono_font_size"]:
		label.add_theme_font_size_override(slot, GameSettings.font(size))
	label.add_theme_color_override("default_color", TerminalUI.INK)
	label.add_theme_constant_override("line_separation", 2)
	if interactive:
		label.meta_hover_started.connect(func(_meta: Variant) -> void:
			label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND)
		label.meta_hover_ended.connect(func(_meta: Variant) -> void:
			label.mouse_default_cursor_shape = Control.CURSOR_ARROW)
	parent.add_child(label)
	return label


## Crew named in an entry: the id it was recorded with, or (older saves) a crew name in the title.
static func entry_crew(session: DispatchSession, entry: Dictionary) -> String:
	var crew: String = entry.get("crew", "")
	if not crew.is_empty():
		return crew
	var title := L10n.t(entry.title)
	for candidate in session.crews:
		if title.contains(TranslationServer.translate(candidate.id)):
			return candidate.id
	return ""


static func entry_address(session: DispatchSession, entry: Dictionary) -> String:
	var record := session.case_by_id(str(entry.case_id))
	return record.get("address_id", "")


## One list row: time, coloured type, case number; the title; a short preview of the text.
static func row_text(session: DispatchSession, entry: Dictionary) -> String:
	var head := "%s   %s" % [stamp(entry.time), paint(kind_tag(entry.kind).to_upper(), kind_color(entry.kind), true)]
	if not str(entry.case_id).is_empty():
		head += "   " + paint(escape(entry.case_id), TerminalUI.AMBER, true)
	var text := head + "\n" + paint(escape(L10n.t(entry.title)), title_color(entry), true)
	var preview := str(entry.detail).strip_edges().get_slice("\n", 0)
	if not preview.is_empty():
		preview = RegEx.create_from_string("^" + TIME + "  ").sub(preview, "")
		if preview.length() > 36:
			preview = preview.substr(0, 35).strip_edges() + "…"
		text += "\n[i]%s[/i]" % paint(escape(preview), TerminalUI.SOFT)
	return text


## The detail pane's meta line: time · type · case · address · crew, the last three as links.
static func meta_line(session: DispatchSession, entry: Dictionary) -> String:
	var parts := PackedStringArray([stamp(entry.time), paint(kind_tag(entry.kind), kind_color(entry.kind), true)])
	if not str(entry.case_id).is_empty():
		parts.append(link("case:" + entry.case_id, escape(entry.case_id), TerminalUI.AMBER))
	var address := entry_address(session, entry)
	if not address.is_empty():
		parts.append(link("address:" + address, escape(session.directory.address(address)), TerminalUI.AMBER))
	var crew := entry_crew(session, entry)
	if not crew.is_empty():
		parts.append(link("crew:" + crew, escape(TranslationServer.translate(crew)), TerminalUI.BLUE))
	return "  ·  ".join(parts)


## The entry text with accents: the case address and crew names as links, other case numbers
## as links, times in mono, and speakers of a call transcript in bold.
static func detail_text(session: DispatchSession, entry: Dictionary) -> String:
	var value := str(entry.detail).strip_edges()
	var spans: Array[Dictionary] = []
	var address := entry_address(session, entry)
	if not address.is_empty():
		var at := TerminalUI.address_span(value, session.directory.address(address))
		if at.y > 0:
			spans.append({"at": at.x, "size": at.y, "meta": "address:" + address, "color": TerminalUI.AMBER})
	for crew in session.crews:
		var name := TranslationServer.translate(crew.id)
		var from := value.find(name)
		while from >= 0:
			spans.append({"at": from, "size": name.length(), "meta": "crew:" + crew.id, "color": TerminalUI.BLUE})
			from = value.find(name, from + name.length())
	for found in RegEx.create_from_string(CASE_ID).search_all(value):
		spans.append({"at": found.get_start(), "size": found.get_end() - found.get_start(),
			"meta": "case:" + found.get_string(), "color": TerminalUI.AMBER})
	var dispatcher := TranslationServer.translate("Dispatcher")
	for found in RegEx.create_from_string(SPEAKER).search_all(value):
		var speaker := found.get_string(2)
		spans.append({"at": found.get_start(1), "size": found.get_string(1).length(), "time": true})
		spans.append({"at": found.get_start(2), "size": speaker.length(),
			"color": TerminalUI.GREEN if speaker == dispatcher else TerminalUI.BLUE})
	spans.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	var text := ""
	var cursor := 0
	for span in spans:
		if span.at < cursor:
			continue
		text += escape(value.substr(cursor, span.at - cursor))
		var piece := escape(value.substr(span.at, span.size))
		if span.has("time"):
			text += stamp(value.substr(span.at, span.size))
		elif span.has("meta"):
			text += link(span.meta, piece, span.color)
		else:
			text += paint(piece, span.color, true)
		cursor = span.at + span.size
	return text + escape(value.substr(cursor))


## Every journal entry of one case, oldest first, as (index, entry) pairs.
static func case_history(session: DispatchSession, case_id: String) -> Array[Array]:
	var result: Array[Array] = []
	if case_id.is_empty():
		return result
	for index in range(session.journal.size() - 1, -1, -1):
		if session.journal[index].case_id == case_id:
			result.append([index, session.journal[index]])
	return result


static func history_line(index: int, entry: Dictionary, current: bool) -> String:
	var title := escape(L10n.t(entry.title))
	var mark := paint("●", kind_color(entry.kind))
	if current:
		return "%s  %s  %s" % [stamp(entry.time), paint("▸", TerminalUI.INK, true), paint(title, TerminalUI.INK, true)]
	return "%s  %s  [url=log:%d]%s[/url]" % [stamp(entry.time), mark, index, paint(title, title_color(entry))]
