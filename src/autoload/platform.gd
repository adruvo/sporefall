extends Node
## Owns the platform backend, the store backend and Entitlements for the whole run.
## Game code uses Platform.backend / Platform.iap / Platform.entitlements only.

const NULL_STORAGE_PATH: String = "user://platform_local.json"
## What Google Play said the player owns, so the full game also works offline.
const OWNED_PATH: String = "user://purchases.cfg"

var backend: PlatformBackend
var iap: IapBackend
var entitlements: Entitlements


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	backend = PlatformFactory.create(GameConfig.STEAM_APP_ID, NULL_STORAGE_PATH)
	iap = _create_iap()
	entitlements = Entitlements.new(
		backend,
		iap,
		Entitlements.detect_model(),
		Entitlements.detect_demo(),
		GameConfig.DLC_APP_IDS,
		GameConfig.FULL_UNLOCK_PRODUCT
	)
	entitlements.changed.connect(Events.entitlements_changed.emit)
	print(
		(
			"Platform: %s, store: %s, demo: %s"
			% [backend.backend_name(), iap.backend_name(), entitlements.is_demo()]
		)
	)


func _process(_delta: float) -> void:
	backend.tick()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and iap != null:
		iap.refresh()
	if what == NOTIFICATION_WM_CLOSE_REQUEST and backend != null:
		backend.shutdown()


## Also covers get_tree().quit(), which sends no close request. shutdown() may run twice.
func _exit_tree() -> void:
	if backend != null:
		backend.shutdown()


## Steam builds sell items through the Steam Inventory Service, Android builds through
## Google Play. Everything else gets the local stand-in, where nothing can be bought in a
## release build. --fake-store picks the stand-in in a debug build on a phone.
func _create_iap() -> IapBackend:
	if backend is SteamBackend:
		return PlatformInventoryIap.new(backend, GameConfig.STORE_ITEMS)
	var fake: bool = DevTools.user_arguments().has("--fake-store") and OS.is_debug_build()
	if PlayBillingIap.available() and not fake:
		var products: PackedStringArray = [GameConfig.FULL_UNLOCK_PRODUCT]
		var play: PlayBillingIap = PlayBillingIap.new(
			Engine.get_singleton(PlayBillingIap.SINGLETON), products, OWNED_PATH
		)
		play.start()
		return play
	return NullIap.new()
