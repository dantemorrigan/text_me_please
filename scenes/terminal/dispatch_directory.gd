class_name DispatchDirectory
extends RefCounted

var entries: Dictionary[String, String] = {}


func learn(id: String, label: String) -> bool:
	if id.is_empty():
		return label.is_empty()
	if label.is_empty():
		return entries.has(id)
	if entries.has(id):
		return entries[id] == label
	entries[id] = label
	return true

func address(id: String) -> String:
	return entries.get(id, "")


func search(query: String) -> Array[String]:
	var needle := _normalize(query)
	var matches: Array[String] = []
	var scores: Dictionary[String, int] = {}
	for id in entries:
		var label := entries[id]
		var candidate := _normalize(label)
		var street := _normalize(label.get_slice(",", 0))
		var score := 0
		if not needle.is_empty() and not candidate.contains(needle):
			score = mini(_distance(needle, candidate), _distance(needle, street))
			if needle.length() < 4 or score > (1 if needle.length() < 7 else 2):
				continue
		scores[id] = score
		matches.append(id)
	matches.sort_custom(func(a: String, b: String) -> bool:
		if scores[a] != scores[b]:
			return scores[a] < scores[b]
		return entries[a].naturalnocasecmp_to(entries[b]) < 0
	)
	return matches


func _normalize(value: String) -> String:
	var output := ""
	for character in value.to_lower().replace("ё", "е"):
		if character.is_valid_int() or character.to_lower() != character.to_upper():
			output += character
	return output


func _distance(a: String, b: String) -> int:
	var previous: Array[int] = []
	for j in range(b.length() + 1):
		previous.append(j)
	var before_previous: Array[int] = []
	for i in range(1, a.length() + 1):
		var row: Array[int] = [i]
		for j in range(1, b.length() + 1):
			var cost := 0 if a[i - 1] == b[j - 1] else 1
			var best := mini(previous[j] + 1, mini(row[j - 1] + 1, previous[j - 1] + cost))
			if i > 1 and j > 1 and a[i - 1] == b[j - 2] and a[i - 2] == b[j - 1]:
				best = mini(best, before_previous[j - 2] + 1)
			row.append(best)
		before_previous = previous
		previous = row
	return previous.back()
