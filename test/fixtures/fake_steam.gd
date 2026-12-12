# gdlint: disable=function-name,max-public-methods
class_name FakeSteam
extends RefCounted
## Stand-in for the GodotSteam singleton with the same method and signal names (camelCase
## as in GodotSteam). Lets SteamBackend be tested without Steam. Answers at once.

signal leaderboard_find_result(handle: int, found: int)
signal leaderboard_score_uploaded(success: int, handle: int, score: Dictionary)
signal leaderboard_scores_downloaded(message: String, handle: int, result: Array)
signal inventory_result_ready(result: int, handle: int)
signal inventory_full_update(handle: int)
signal inventory_start_purchase_result(result: int, order_id: int, transaction_id: int)
signal inventory_request_prices_result(result: int, currency: String)

const STEAM_ID: int = 76561190000000001

var init_status: int = 0
var callbacks_run: int = 0
var calls: PackedStringArray = PackedStringArray()
var achievements: Dictionary[String, bool] = {}
var stats: Dictionary[String, float] = {}
var dlc: Array[int] = []
var boards: Dictionary[String, int] = {"daily_seed": 11}
var rows: Array[Dictionary] = []
var items: Dictionary[int, int] = {}
var prices: Dictionary[int, int] = {100: 499, 999: 100}
var purchase_starts: bool = true
var purchase_completes: bool = true
var destroyed: Array[int] = []

var _next_handle: int = 1
var _last_board: String = ""


func steamInitEx(_app_id: int, _embed_callbacks: bool) -> Dictionary:
	calls.append("steamInitEx")
	return {"status": init_status, "verbal": "fake"}


func getSteamID() -> int:
	return STEAM_ID


func getPersonaName() -> String:
	return "Fake Player"


func getFriendPersonaName(steam_id: int) -> String:
	return "Fake Player" if steam_id == STEAM_ID else "Rival %d" % steam_id


func run_callbacks() -> void:
	callbacks_run += 1


func setAchievement(id: String) -> bool:
	achievements[id] = true
	return true


func getAchievement(id: String) -> Dictionary:
	return {"ret": true, "achieved": achievements.get(id, false)}


func setStatInt(id: String, value: int) -> bool:
	stats[id] = float(value)
	return true


func getStatInt(id: String) -> int:
	var value: float = stats.get(id, 0.0)
	return int(value)


func setStatFloat(id: String, value: float) -> bool:
	stats[id] = value
	return true


func getStatFloat(id: String) -> float:
	return stats.get(id, 0.0)


func storeStats() -> bool:
	calls.append("storeStats")
	return true


func isDLCInstalled(app_id: int) -> bool:
	return dlc.has(app_id)


func findLeaderboard(board: String) -> void:
	calls.append("findLeaderboard:" + board)
	_last_board = board
	if boards.has(board):
		leaderboard_find_result.emit(boards[board], 1)
	else:
		leaderboard_find_result.emit(0, 0)


func uploadLeaderboardScore(
	score: int, _keep_best: bool, details: PackedInt32Array, handle: int
) -> void:
	calls.append("upload:%d" % score)
	rows.append({"score": score, "steam_id": STEAM_ID, "global_rank": 1, "details": details})
	leaderboard_score_uploaded.emit(1, handle, {"score": score, "global_rank_new": 1})


func downloadLeaderboardEntries(start: int, end: int, type: int, handle: int) -> void:
	calls.append("download:%d:%d:%d" % [start, end, type])
	leaderboard_scores_downloaded.emit("", handle, rows)


func loadItemDefinitions() -> bool:
	calls.append("loadItemDefinitions")
	return true


func getAllItems() -> int:
	var handle: int = _next_handle
	_next_handle += 1
	inventory_result_ready.emit(1, handle)
	return handle


func getResultItems(_handle: int) -> Array:
	var result: Array = []
	for def_id: int in items:
		result.append(
			{"item_id": def_id * 10, "item_definition": def_id, "quantity": items[def_id]}
		)
	return result


func destroyResult(handle: int) -> bool:
	destroyed.append(handle)
	return true


func startPurchase(item_defs: PackedInt64Array, quantities: PackedInt32Array) -> void:
	calls.append("startPurchase:%d" % item_defs[0])
	if not purchase_starts:
		inventory_start_purchase_result.emit(2, 0, 0)
		return
	inventory_start_purchase_result.emit(1, 5, 6)
	if purchase_completes:
		var owned: int = items.get(item_defs[0], 0)
		items[item_defs[0]] = owned + quantities[0]
		var handle: int = _next_handle
		_next_handle += 1
		inventory_full_update.emit(handle)


func requestPrices() -> void:
	inventory_request_prices_result.emit(1, "EUR")


func getItemsWithPrices() -> Array:
	var result: Array = []
	for def_id: int in prices:
		result.append({"item": def_id, "price": prices[def_id], "base_price": prices[def_id]})
	return result


func getItemDefinitionProperty(def_id: int, property: String) -> String:
	return "%s of %d" % [property, def_id]
