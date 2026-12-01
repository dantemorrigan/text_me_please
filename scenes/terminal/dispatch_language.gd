class_name DispatchLanguage
extends RefCounted

const ANIMAL := ["кота", "коту", "котик", "котен", "котом", "кошк", "кошеч", "плюш", "питом", "животн", "собак"]
const UTILITY := ["сантех", "электр", "вод", "труб", "розет", "автомат", "фонар", "свет"]
const DANGER := ["напад", "убив", "убил", "угрож", "ограб", "взлом", "оруж", "нож", "кров", "насил", "драк", "удар", "бьет", "избив", "душ", "пистол", "стрел", "украл"]
const GREETING := ["здрав", "алло", "привет", "добр"]
const THANKS := ["спасиб", "благодар"]
const LOCATION := ["где", "адрес", "подъезд", "квартир", "этаж"]
const ETA := ["когда", "скоро", "минут", "долго", "прибыл", "приехал", "доехал", "мест"]
const LOOKS := ["выгляд", "примет", "кличк", "зовут", "окрас", "цвет", "пород", "пятн"]
const STAY := ["остань", "остава", "подожд", "дожд", "ждите", "встреть", "встрет", "двер"]


static func normalize(text: String) -> String:
	var normalized := ""
	for letter in text.to_lower().replace("ё", "е"):
		normalized += letter if letter.to_lower() != letter.to_upper() or letter.is_valid_int() else " "
	return " ".join(normalized.split(" ", false))


static func has(normalized: String, prefixes: Array) -> bool:
	for word in normalized.split(" ", false):
		for prefix in prefixes:
			if word.begins_with(prefix):
				return true
	return false


static func danger(normalized: String) -> bool:
	var words := normalized.split(" ", false)
	for index in range(words.size()):
		if not has(words[index], DANGER):
			continue
		var before := words[index - 1] if index > 0 else ""
		var after := words[index + 1] if index + 1 < words.size() else ""
		if before not in ["нет", "без", "не", "никакой"] and after not in ["нет", "было"]:
			return true
	return false


static func police_refusal(text: String, source_id: String = "") -> String:
	if source_id in ["n2-pizza", "n2-substation", "n3-red-leak", "n3-party", "n3-burning"]:
		return ""
	if source_id in ["n2-roof", "n2-false", "n2-sparks", "n2-substation-check"]:
		return "Оснований для выезда патруля нет. Проверьте назначение заявки."
	var line := normalize(text)
	if danger(line):
		return ""
	if source_id == "n1-cat" or "кот" in line.split(" ", false) or has(line, ANIMAL):
		return "Кошка под лестницей — не повод вызывать патруль. Разберитесь своими силами. Не занимайте линию такими вызовами."
	if source_id in ["n1-light", "n1-leak", "n1-entrance", "n1-water", "n1-breaker"] or has(line, UTILITY):
		return "Это коммунальная заявка. Направьте дежурную бригаду. Патруль не высылаю."
	return ""


static func cat_questions(line: String) -> Array[String]:
	var keys: Array[String] = []
	if has(line, LOOKS) or line.contains("какая кош") or line.contains("какой кот"):
		keys.append("looks")
	if has(line, STAY) or line.contains("не уход") or line.contains("на месте") and line.contains("будет"):
		keys.append("stay")
	return keys
