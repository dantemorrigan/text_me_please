extends SceneTree
## Smoke for night logic fixes: overtime hold, ditch police routing, uncollected deliveries.


func _init() -> void:
	var failures := PackedStringArray()
	# Overtime: an emergency keeps the shift open, then it ends once resolved.
	var session := DispatchSession.new()
	var emergency := [true]
	session.shift_end_hold = func() -> Dictionary:
		return {"app": "Dispatch", "target": "generator", "title": "t", "detail": "d"} if emergency[0] else {}
	session.minute = DispatchSession.SHIFT_END - 1
	session.advance_minutes(3)
	if session.is_ended() or session.minute != DispatchSession.SHIFT_END + 2:
		failures.append("shift should run into overtime during an emergency")
	emergency[0] = false
	session.advance_minutes(5)
	if not session.is_ended() or session.minute != DispatchSession.SHIFT_END + 3:
		failures.append("shift should end the minute the emergency is over")
	var stuck := DispatchSession.new()
	stuck.shift_end_hold = func() -> Dictionary: return {"app": "Dispatch", "target": "g", "title": "t", "detail": "d"}
	stuck.minute = DispatchSession.SHIFT_END - 1
	stuck.advance_minutes(500)
	if not stuck.is_ended() or stuck.minute != DispatchSession.SHIFT_END + DispatchSession.OVERTIME_LIMIT:
		failures.append("overtime must be capped")
	# Police: a story police case is never refused for utility words.
	if not DispatchLanguage.police_refusal("Из кювета светят фары", "n4-ditch").is_empty():
		failures.append("ditch report refused by keyword")
	if not DispatchLanguage.police_refusal("Фонарь не горит", "x", true).is_empty():
		failures.append("police case refused by keyword")
	if DispatchLanguage.police_refusal("Фонарь не горит", "n1-light").is_empty():
		failures.append("utility case should still be refused")
	# Uncollected supplies are refunded at the next shift start.
	var shop := ShopAccount.new()
	shop.start_shift()
	shop.start_shift()
	shop.add("coffee", 1)
	var before := shop.balance
	var lines: Array[Dictionary] = [{"id": "coffee", "quantity": 1, "target": ""}]
	var order := shop._place_order("supplies", lines, 150, 100)
	shop.balance -= 150
	shop.update_deliveries(200)
	shop.start_shift()
	if order.status != "returned" or shop.balance != before or not shop.entrance_order().is_empty():
		failures.append("uncollected order should be returned and refunded")
	if shop.unclaimed_notice().is_empty() or not shop.unclaimed_notice().is_empty():
		failures.append("refund notice should show exactly once")
	if failures.is_empty():
		print("NIGHT LOGIC SMOKE OK")
	else:
		for failure in failures:
			push_error(failure)
		print("NIGHT LOGIC SMOKE FAILED")
	quit(0 if failures.is_empty() else 1)
