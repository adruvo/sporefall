class_name GameConfig
extends RefCounted
## The one place for store, platform and product ids. See docs/release.md.

## Used for file names and logs. Lower snake case.
const GAME_ID: String = "sporefall"

## Steam app id of the full game. 480 is Valve's public test app (Spacewar).
const STEAM_APP_ID: int = 480
## Valve's public test app. Its stats, achievements and scores belong to Spacewar.
const STEAM_TEST_APP_ID: int = 480

## Steam DLC app ids by the id used in game code.
const DLC_APP_IDS: Dictionary[String, int] = {
	"supporter_pack": 0,
}

## Mobile: the single non-consumable product that unlocks the full game.
const FULL_UNLOCK_PRODUCT: String = "full_game_unlock"

## Store items sold through the IapBackend. Value is the Steam Inventory item definition id.
## Every item has fixed, known content. No paid random rewards.
const STORE_ITEMS: Dictionary[String, int] = {
	"cosmetic_pack_1": 100,
}

## Leaderboard names exactly as created in Steamworks.
const LEADERBOARD_DAILY: String = "daily_seed"

## Achievement and stat api names exactly as created in Steamworks.
const ACHIEVEMENT_FIRST_DISH: String = "ACH_FIRST_DISH"
const STAT_BIOMASS: String = "stat_biomass"
const STAT_RUNS: String = "stat_runs"

## Store page opened by the demo's wishlist button. Empty until the page exists.
const STORE_URL: String = ""

const SUPPORTED_LOCALES: PackedStringArray = ["en", "sk"]


## False while the game runs under the Spacewar test app id: then it must not write stats,
## achievements or scores, they would land on the player's Spacewar record.
static func platform_writes_allowed(app_id: int = STEAM_APP_ID) -> bool:
	return app_id != STEAM_TEST_APP_ID
