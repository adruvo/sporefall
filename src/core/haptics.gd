class_name Haptics
extends RefCounted
## Short vibrations on phones. Off when the player turned them off in the settings; does
## nothing on devices without a vibrator. Call it next to the sound of an event.

enum Kind { TICK, LIGHT, MEDIUM, HEAVY }

const MILLISECONDS: Dictionary[Kind, int] = {
	Kind.TICK: 10,
	Kind.LIGHT: 18,
	Kind.MEDIUM: 35,
	Kind.HEAVY: 80,
}
const STRENGTH: Dictionary[Kind, float] = {
	Kind.TICK: 0.3,
	Kind.LIGHT: 0.45,
	Kind.MEDIUM: 0.7,
	Kind.HEAVY: 1.0,
}
## Two vibrations closer than this feel like a buzz, so the later one is dropped.
const GAP_MSEC: int = 60

## Set by Settings.
static var enabled: bool = true
## How many vibrations were asked from the device (tests, debugging).
static var played: int = 0

static var _last_msec: int = -1000


static func play(kind: Kind) -> void:
	var now: int = Time.get_ticks_msec()
	if not enabled or now - _last_msec < GAP_MSEC:
		return
	_last_msec = now
	played += 1
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(MILLISECONDS[kind], STRENGTH[kind])
