class_name TouchScroll
extends Node
## Finger scrolling for every list on touch screens (TouchUI.active()). A ScrollContainer only
## sees the drag when it reaches it: buttons, panels and labels with mouse_filter STOP inside the
## list swallow the touch, so a swipe that starts on a row (the developer menu, the wallpaper
## list, settings) did nothing. Here every such control inside a list passes the pointer on: taps
## still reach it first, the drag bubbles up to the list, and once the finger moves past the
## dead zone the list scrolls and the pressed row lets go (BaseButton cancels on SCROLL_BEGIN).
## Controls that need the drag themselves (sliders, scrollbars, text fields) keep it. A list inside
## a list passes too: it takes the drag only when it actually scrolls.
## main_menu adds one node next to TouchTips; the PC build never creates it.

## Finger travel (canvas px) before a press turns into a scroll, so a tap with a shaky finger
## still presses the row.
const DEADZONE := 14


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().root.find_children("*", "Control", true, false):
		adopt(node as Control)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


func _on_node_added(node: Node) -> void:
	var control := node as Control
	if control != null:
		# Builders set mouse_filter right after add_child: look once they are done.
		adopt.call_deferred(control)


## Makes `control` let a finger drag through to the list it sits in.
static func adopt(control: Control) -> void:
	if not is_instance_valid(control) or not control.is_inside_tree():
		return
	if control is ScrollContainer:
		var scroll := control as ScrollContainer
		if scroll.scroll_deadzone < DEADZONE:
			scroll.scroll_deadzone = DEADZONE
	if control.mouse_filter != Control.MOUSE_FILTER_STOP or keeps_drag(control):
		return
	if list_of(control) != null:
		control.mouse_filter = Control.MOUSE_FILTER_PASS


## The nearest ScrollContainer that scrolls `control`, or null (popups and other windows aside).
static func list_of(control: Control) -> ScrollContainer:
	var node := control.get_parent()
	while node != null and not node is Window:
		if node is ScrollContainer:
			return node
		node = node.get_parent()
	return null


static func keeps_drag(control: Control) -> bool:
	if control is ProgressBar or control is TextureProgressBar:
		return false
	return control is Range or control is LineEdit or control is TextEdit or control is GraphEdit \
		or control.has_meta("touch_keeps_drag")
