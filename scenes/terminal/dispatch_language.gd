class_name DispatchLanguage
extends RefCounted

## Keyword lists match word prefixes in both languages. In the English lists an entry starting
## with "=" must match the whole word (short stems would otherwise hit unrelated words).
const ANIMAL := ["кота", "коту", "котик", "котен", "котом", "кошк", "кошеч", "плюш", "питом", "животн", "собак",
	"=cat", "=cats", "kitt", "=pet", "=pets", "animal", "=dog", "puppy", "feline", "button"]
const UTILITY := ["сантех", "электр", "вод", "труб", "розет", "автомат", "фонар", "свет",
	"plumb", "electr", "water", "pipe", "outlet", "socket", "breaker", "fuse", "flashlight", "light", "power", "leak", "faucet", "=tap"]
const DANGER := ["напад", "убив", "убил", "угрож", "ограб", "взлом", "оруж", "нож", "кров", "насил", "драк", "удар", "бьет", "избив", "душ", "пистол", "стрел", "украл",
	"attack", "kill", "murder", "threat", "robb", "burglar", "weapon", "knife", "blood", "violen", "assault", "fight", "punch",
	"beat", "stab", "strangl", "choke", "=gun", "gunshot", "pistol", "shoot", "stole", "steal", "=hurt", "bleed", "=hit"]
const GREETING := ["здрав", "алло", "привет", "добр", "hello", "=hi", "hey", "good", "greetings"]
const THANKS := ["спасиб", "благодар", "thank", "thx", "appreciate", "cheers"]
const LOCATION := ["где", "адрес", "подъезд", "квартир", "этаж", "where", "address", "entrance", "apartment", "floor", "location", "street"]
const ETA := ["когда", "скоро", "минут", "долго", "прибыл", "приехал", "доехал", "мест", "when", "soon", "minute", "long", "arriv", "=eta", "reach", "=late", "=time"]
const LOOKS := ["выгляд", "примет", "кличк", "зовут", "окрас", "цвет", "пород", "пятн", "look", "descri", "name", "=called", "colo", "breed", "spot", "patch", "marking"]
const STAY := ["остань", "остава", "подожд", "дожд", "ждите", "встреть", "встрет", "двер", "stay", "wait", "remain", "meet", "door", "hold"]
const WAIT := ["жд", "подожд", "остава", "остань", "встрет", "wait", "stay", "remain", "meet"]
const POLICE_STATUS := ["статус", "рапорт", "отмен", "status", "report", "cancel"]
const WHERE_PATROL := ["где патруль", "where is the patrol", "where is my patrol", "where's the patrol", "where s the patrol"]
const CAT_OWNER := ["лена", "лены", "лене", "лену", "леной", "lena"]
const NEGATION_BEFORE := ["нет", "без", "не", "никакой", "no", "not", "without", "nobody", "none", "never"]
const NEGATION_AFTER := ["нет", "было", "no", "none"]


static func normalize(text: String) -> String:
	var normalized := ""
	for letter in text.to_lower().replace("ё", "е"):
		normalized += letter if letter.to_lower() != letter.to_upper() or letter.is_valid_int() else " "
	return " ".join(normalized.split(" ", false))


static func has(normalized: String, prefixes: Array) -> bool:
	for word in normalized.split(" ", false):
		for prefix: String in prefixes:
			if prefix.begins_with("="):
				if word == prefix.substr(1):
					return true
			elif word.begins_with(prefix):
				return true
	return false


static func danger(normalized: String) -> bool:
	var words := normalized.split(" ", false)
	for index in range(words.size()):
		if not has(words[index], DANGER):
			continue
		var before := words[index - 1] if index > 0 else ""
		var after := words[index + 1] if index + 1 < words.size() else ""
		if before not in NEGATION_BEFORE and after not in NEGATION_AFTER:
			return true
	return false


static func police_refusal(text: String, source_id: String = "", police_case: bool = false) -> String:
	if police_case or source_id in ["n2-pizza", "n2-substation", "n3-red-leak", "n3-party", "n3-burning", "n4-ditch"]:
		return ""
	if source_id in ["n2-roof", "n2-false", "n2-sparks", "n2-substation-check"]:
		return L10n.t("Оснований для выезда патруля нет. Проверьте назначение заявки.")
	var line := normalize(text)
	if danger(line):
		return ""
	if source_id == "n1-cat" or "кот" in line.split(" ", false) or has(line, ANIMAL):
		return L10n.t("Кошка под лестницей — не повод вызывать патруль. Разберитесь своими силами. Не занимайте линию такими вызовами.")
	if source_id in ["n1-light", "n1-leak", "n1-entrance", "n1-water", "n1-breaker"] or has(line, UTILITY):
		return L10n.t("Это коммунальная заявка. Направьте дежурную бригаду. Патруль не высылаю.")
	return ""


static func cat_questions(line: String) -> Array[String]:
	var keys: Array[String] = []
	if has(line, LOOKS) or line.contains("какая кош") or line.contains("какой кот") or line.contains("what does she look") \
			or line.contains("what does the cat") or line.contains("what does it look") or line.contains("which cat"):
		keys.append("looks")
	if has(line, STAY) or line.contains("не уход") or line.contains("на месте") and line.contains("будет") \
			or line.contains("don t leave") or line.contains("do not leave") or line.contains("stay put") or line.contains("stay there"):
		keys.append("stay")
	return keys
