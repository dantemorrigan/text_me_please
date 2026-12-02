class_name TouchUI
extends RefCounted
## Touch screens (Android, iOS): no keyboard and no mouse hover. Screens ask `active()` to drop key
## hints ("[E]", "Enter: continue"), use tap wording, hide the Keys tab, show the on-screen pause
## button and make small targets bigger. The PC build never changes: `active()` is false there.
## Tests set `forced` to check the touch layout on a desktop machine.

## Smallest comfortable finger target on the 630 px tall canvas (a phone's height is ~65–70 mm,
## so 44 px is ~4.7 mm visual with the hit area grown to TARGET_HIT around it).
const TARGET := 44.0
const TARGET_HIT := 52.0

## -1: follow the platform; 0 / 1: tests force mouse-and-keyboard or touch.
static var forced := -1


static func active() -> bool:
	if forced >= 0:
		return forced == 1
	return OS.has_feature("mobile")


## `desktop` with keyboard and mouse, `touch` on a phone; both already translated by the caller.
static func pick(desktop: String, touch: String) -> String:
	return touch if active() else desktop
