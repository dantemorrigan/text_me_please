extends RefCounted


static func is_expanded(window: Window) -> bool:
	return window.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND


static func safe_rect(canvas_size: Vector2, window: Window) -> Rect2:
	if not OS.has_feature("mobile") or not is_expanded(window):
		return Rect2(Vector2.ZERO, canvas_size)
	var window_rect := Rect2i(DisplayServer.window_get_position(), window.size)
	return to_canvas_rect(canvas_size, window_rect, DisplayServer.get_display_safe_area())


static func to_canvas_rect(canvas_size: Vector2, window_rect: Rect2i, display_safe_rect: Rect2i) -> Rect2:
	if not window_rect.has_area():
		return Rect2(Vector2.ZERO, canvas_size)
	var usable := window_rect.intersection(display_safe_rect)
	if not usable.has_area():
		return Rect2(Vector2.ZERO, canvas_size)
	var scale := canvas_size / Vector2(window_rect.size)
	return Rect2(Vector2(usable.position - window_rect.position) * scale, Vector2(usable.size) * scale)
