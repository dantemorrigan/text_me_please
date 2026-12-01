class_name GameLinks
extends RefCounted
## External addresses of the game in one place. Replace STORE_URL once the store page is live:
## the "Game page / wishlist" button on the demo end screen turns on by itself.

const FEEDBACK_EMAIL := "kukispuki1209@gmail.com"
const STORE_URL := ""


static func has_store_page() -> bool:
	return not STORE_URL.is_empty()


static func open_store_page() -> Error:
	if not has_store_page():
		return ERR_UNAVAILABLE
	return OS.shell_open(STORE_URL)
