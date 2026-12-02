class_name TouchButton
extends Button
## A button whose tap area reaches past its frame to TouchUI.TARGET_HIT, so small chrome (window
## buttons, tray icons, steppers) is easy to hit with a finger. TerminalUI.button makes these only
## on touch screens (TouchUI.active()); the PC build keeps plain Buttons.

const MAX_REACH := 10.0


func _has_point(point: Vector2) -> bool:
	return hit_rect(size).has_point(point)


static func hit_rect(button_size: Vector2) -> Rect2:
	var grow := ((Vector2.ONE * TouchUI.TARGET_HIT - button_size) * 0.5).clamp(Vector2.ZERO, Vector2.ONE * MAX_REACH)
	return Rect2(-grow, button_size + grow * 2.0)
