class_name PlatformFactory
extends RefCounted
## Picks the platform backend at boot. Steam is used only when the GodotSteam extension is
## loaded and Steam initializes; everything else gets the local NullBackend.

const STEAM_CLASS: StringName = &"Steam"


static func steam_available() -> bool:
	return ClassDB.class_exists(STEAM_CLASS) and Engine.has_singleton(STEAM_CLASS)


static func create(app_id: int, null_storage_path: String) -> PlatformBackend:
	var steam: Object = Engine.get_singleton(STEAM_CLASS) if steam_available() else null
	return select(steam, app_id, null_storage_path)


## Testable core of create(): steam is the singleton or null.
static func select(steam: Object, app_id: int, null_storage_path: String) -> PlatformBackend:
	if steam != null:
		var steam_backend: SteamBackend = SteamBackend.new(steam, app_id)
		if steam_backend.initialize():
			return steam_backend
	var fallback: NullBackend = NullBackend.new(null_storage_path)
	fallback.initialize()
	return fallback
