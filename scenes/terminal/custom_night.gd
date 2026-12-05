class_name CustomNight
extends NightFive

signal custom_personal_due(entry: Dictionary)

var shift_number := 6
var _sent_personal: Array[int] = []
var _custom_outage_done := false
var _custom_basement_done := false
var _custom_stalker_done := false


func _data() -> Dictionary:
	return StoryData.night_data(shift_number)


func _events() -> Dictionary:
	var raw: Variant = _data().get("events", {})
	return raw if raw is Dictionary else {}


func briefing() -> Array:
	return StoryData.briefing_for(shift_number)


func has_boss_debrief() -> bool:
	var debrief: Variant = _events().get("debrief", {})
	return debrief is Dictionary and bool(debrief.get("enabled", false))


func first_case_minute() -> int:
	var list := StoryData.incidents_for(shift_number)
	if list.is_empty():
		return 24
	return int(list[0].get("minute", 24))


func incidents() -> Array:
	return StoryData.incidents_for(shift_number) + carried_cases


func resident_questions(source_id: String) -> Array:
	var qs := StoryData.questions_for(shift_number)
	if qs.has(source_id):
		return qs[source_id]
	return super.resident_questions(source_id)


func checkpoints() -> Dictionary:
	var marks: Dictionary = {}
	var ev := _events()
	var outage_cfg: Variant = ev.get("outage", {})
	if outage_cfg is Dictionary and bool(outage_cfg.get("enabled", false)):
		marks[int(outage_cfg.get("minute", 190))] = L10n.t("Сбой питания")
	var couriers: Array = _false_courier_list()
	for idx in range(couriers.size()):
		marks[int(couriers[idx])] = L10n.t("Первый ложный курьер") if idx == 0 else L10n.t("Второй ложный курьер")
	var b_cfg: Variant = ev.get("basement_sleeper", {})
	if b_cfg is Dictionary and bool(b_cfg.get("enabled", false)):
		marks[int(b_cfg.get("minute", 178))] = L10n.t("Бездомный в подвале")
	var s_cfg: Variant = ev.get("stalker", {})
	if s_cfg is Dictionary and bool(s_cfg.get("enabled", false)):
		marks[int(s_cfg.get("minute", 292))] = L10n.t("Незваный гость на лестнице")
	return marks


func _false_courier_list() -> Array:
	var raw: Variant = _events().get("false_couriers", [])
	if not (raw is Array):
		return []
	var out: Array = []
	for m in raw:
		out.append(int(m))
	out.sort()
	return out


func courier_minute() -> int:
	var list := _false_courier_list()
	if _false_courier_count < list.size():
		return int(list[_false_courier_count])
	return 999


func knock_minute() -> int:
	var cfg: Variant = _events().get("silhouette_knock", {})
	if cfg is Dictionary and bool(cfg.get("enabled", false)):
		return int(cfg.get("minute", 272))
	return 999


func can_start_false_delivery(now: int) -> bool:
	var list := _false_courier_list()
	if _false_courier_count >= list.size():
		return false
	var target_minute: int = int(list[_false_courier_count])
	if now < target_minute or now > target_minute + 16:
		return false
	return not courier_at_door() and not intruder_in_corridor() and stalker_stage == 0 \
		and (shop.entrance_order().is_empty() or now >= target_minute + ENTRANCE_GRACE_MINUTES)


func snapshot() -> Dictionary:
	var data := super.snapshot()
	data.merge({
		"shift_number": shift_number,
		"sent_personal": _sent_personal.duplicate(),
		"custom_outage_done": _custom_outage_done,
		"custom_basement_done": _custom_basement_done,
		"custom_stalker_done": _custom_stalker_done,
	})
	return data


func restore(data: Dictionary) -> void:
	shift_number = int(data.get("shift_number", shift_number))
	super.restore(data)
	_sent_personal.clear()
	for idx in data.get("sent_personal", []):
		_sent_personal.append(int(idx))
	_custom_outage_done = bool(data.get("custom_outage_done", false))
	_custom_basement_done = bool(data.get("custom_basement_done", false))
	_custom_stalker_done = bool(data.get("custom_stalker_done", false))


func begin() -> void:
	if not scene_events.has("generator_reset_at"):
		scene_events.generator_reset_at = -999
	super.begin()


func _scenario_tick(now: int) -> void:
	# Run NightThree base tick (couriers, lock heat, power recovery, silhouette knock, siege)
	# without NightFive's hardcoded Miles/Rodeo/BlueCat timers.
	_tick_night_three(now)
	var ev := _events()
	# Custom scheduled outage
	var outage_cfg: Variant = ev.get("outage", {})
	if automatic_story and outage_cfg is Dictionary and bool(outage_cfg.get("enabled", false)):
		var outage_at := int(outage_cfg.get("minute", 194))
		if not _custom_outage_done and now >= outage_at and not outage:
			_custom_outage_done = true
			_start_outage("generator")
	# Custom camera faults
	var faults := StoryData.camera_faults_for(shift_number)
	for minute in faults:
		if _last_minute < int(minute) and now >= int(minute):
			surveillance.set_online(int(faults[minute]), false)
	# Custom basement sleeper
	var b_cfg: Variant = ev.get("basement_sleeper", {})
	if automatic_story and b_cfg is Dictionary and bool(b_cfg.get("enabled", false)):
		var b_at := int(b_cfg.get("minute", 178))
		var b_dur := maxi(10, int(b_cfg.get("duration", 34)))
		if not _custom_basement_done and now >= b_at and not outage:
			_custom_basement_done = true
			basement_sleeper_until = now + b_dur
			scene_events.basement_sleeper = true
			surveillance.set_online(2, true)
			visitor_changed.emit(2, true)
			session.notice.emit("Cameras", "channel/2", L10n.t("Посторонний в подвале"),
				L10n.t("На камере 03 кто-то у генератора. Вызови патруль, пока не повредил оборудование."))
	if basement_police_at != -1 and now >= basement_police_at:
		basement_police_at = -1
		if basement_sleeper_until != -1:
			_clear_basement_sleeper(true)
			session.add_police_message("Police Desk",
				L10n.t("Патруль вывел бездомного из подвала. Генератор цел, на лестнице чисто."))
	if basement_sleeper_until != -1 and now >= basement_sleeper_until:
		_clear_basement_sleeper(false)
		if not outage:
			_start_outage("generator")
			session.notice.emit("Cameras", "channel/2", L10n.t("Выбило генератор"),
				L10n.t("В подвале дёрнули рубильник. Спустись и перезапусти генератор."))
	# Custom stalker (Camera 03 -> Corridor -> Office Door siege)
	var s_cfg: Variant = ev.get("stalker", {})
	if automatic_story and s_cfg is Dictionary and bool(s_cfg.get("enabled", false)):
		var s_at := int(s_cfg.get("minute", 292))
		var s_stairs := maxi(4, int(s_cfg.get("stairs_minutes", 10)))
		if not _custom_stalker_done and now >= s_at and stalker_stage == 0 \
				and not intruder_in_corridor() and not courier_at_door():
			_custom_stalker_done = true
			stalker_stage = 1
			stalker_advance_at = now + s_stairs
			scene_events.stalker = true
			surveillance.set_online(2, true)
			visitor_changed.emit(2, true)
			session.notice.emit("Cameras", "channel/2", L10n.t("Движение на лестнице"),
				L10n.t("На камере 03 кто-то поднимается из подвала. Приготовься к двери диспетчерской."))
	if stalker_stage == 1 and stalker_advance_at != -1 and now >= stalker_advance_at:
		stalker_stage = 2
		stalker_advance_at = -1
		visitor_changed.emit(2, false)
		attacker_outfit = "stranger"
		_enter_corridor()
	if stalker_stage == 2 and not intruder_in_corridor() and not siege_active:
		stalker_stage = 3
	# Custom personal messages
	var p_msgs := StoryData.personal_messages_for(shift_number)
	for i in range(p_msgs.size()):
		if i in _sent_personal:
			continue
		var entry: Dictionary = p_msgs[i]
		if automatic_story and now >= int(entry.get("minute", 120)):
			_sent_personal.append(i)
			custom_personal_due.emit(entry)
