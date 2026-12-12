class_name SteamBackend
extends PlatformBackend
## Adapter for the GodotSteam extension (https://godotsteam.com). Binaries are not bundled.
##
## The Steam singleton is passed in as a plain Object and only reached through call(), so
## this file compiles and is unit tested without GodotSteam (see test/unit/fake_steam.gd).
## Uses only services Steam hosts: achievements, stats, DLC ownership, leaderboards and the
## Inventory Service store. Cloud saves are Steam Auto-Cloud (configured in Steamworks, no
## code). ISteamMicroTxn is deliberately not used because it needs an own web server.

const RESULT_OK: int = 1
const REQUEST_GLOBAL: int = 0
const REQUEST_AROUND_USER: int = 1
const INVALID_RESULT: int = -1

var _steam: Object
var _app_id: int
var _ready: bool = false
var _steam_id: int = 0
var _board_handles: Dictionary[String, int] = {}
var _board_ops: Array[Dictionary] = []
var _board_busy: bool = false
var _inventory: Dictionary[int, int] = {}
var _pending_purchases: Array[int] = []
var _inventory_loaded: bool = false


func _init(steam_singleton: Object, app_id: int) -> void:
	_steam = steam_singleton
	_app_id = app_id


func backend_name() -> String:
	return "steam"


func initialize() -> bool:
	if _steam == null:
		return false
	# Second argument false: callbacks are pumped by tick().
	var response: Variant = _steam.call("steamInitEx", _app_id, false)
	if not response is Dictionary:
		return false
	var result: Dictionary = response
	var status: int = result.get("status", -1)
	if status != 0:
		push_warning("Steam init failed: %s" % str(result.get("verbal", "unknown")))
		return false
	_steam_id = _steam.call("getSteamID")
	_connect("leaderboard_find_result", _on_board_found)
	_connect("leaderboard_score_uploaded", _on_score_uploaded)
	_connect("leaderboard_scores_downloaded", _on_scores_downloaded)
	_connect("inventory_result_ready", _on_inventory_result)
	_connect("inventory_full_update", _on_inventory_full_update)
	_connect("inventory_start_purchase_result", _on_start_purchase_result)
	_connect("inventory_request_prices_result", _on_prices_result)
	_ready = true
	_steam.call("loadItemDefinitions")
	refresh_inventory()
	return true


func shutdown() -> void:
	if _ready:
		_steam.call("storeStats")
	_ready = false


func tick() -> void:
	if _ready:
		_steam.call("run_callbacks")


func player_id() -> String:
	return str(_steam_id)


func player_name() -> String:
	if not _ready:
		return ""
	return str(_steam.call("getPersonaName"))


func unlock_achievement(id: String) -> bool:
	if not _ready:
		return false
	var ok: bool = _steam.call("setAchievement", id)
	return ok


func is_achievement_unlocked(id: String) -> bool:
	if not _ready:
		return false
	var response: Variant = _steam.call("getAchievement", id)
	if response is Dictionary:
		var result: Dictionary = response
		var achieved: bool = result.get("achieved", false)
		return achieved
	return false


func set_stat_int(id: String, value: int) -> bool:
	if not _ready:
		return false
	var ok: bool = _steam.call("setStatInt", id, value)
	return ok


func get_stat_int(id: String) -> int:
	if not _ready:
		return 0
	var value: int = _steam.call("getStatInt", id)
	return value


func set_stat_float(id: String, value: float) -> bool:
	if not _ready:
		return false
	var ok: bool = _steam.call("setStatFloat", id, value)
	return ok


func get_stat_float(id: String) -> float:
	if not _ready:
		return 0.0
	var value: float = _steam.call("getStatFloat", id)
	return value


func store_stats() -> bool:
	if not _ready:
		return false
	var ok: bool = _steam.call("storeStats")
	return ok


func owns_dlc(dlc_app_id: int) -> bool:
	if not _ready or dlc_app_id <= 0:
		return false
	var installed: bool = _steam.call("isDLCInstalled", dlc_app_id)
	return installed


func submit_score(
	board: String,
	score: int,
	details: PackedInt32Array = PackedInt32Array(),
	keep_best: bool = true
) -> void:
	_queue_board_op(
		{"kind": "submit", "board": board, "score": score, "details": details, "keep": keep_best}
	)


func fetch_top(board: String, count: int = 10) -> void:
	_queue_board_op({"kind": "top", "board": board, "count": count})


func fetch_around_player(board: String, before: int = 4, after: int = 4) -> void:
	_queue_board_op({"kind": "around", "board": board, "before": before, "after": after})


func has_store() -> bool:
	return _ready


func list_store_items() -> void:
	if not _ready:
		store_items_received.emit([] as Array[StoreItem])
		return
	_steam.call("requestPrices")


func start_purchase(item_def_id: int) -> void:
	if not _ready:
		purchase_finished.emit(item_def_id, false)
		return
	if not _pending_purchases.has(item_def_id):
		_pending_purchases.append(item_def_id)
	# Opens the Steam overlay checkout. The item arrives through an inventory update.
	_steam.call("startPurchase", PackedInt64Array([item_def_id]), PackedInt32Array([1]))


func owned_items() -> Dictionary[int, int]:
	return _inventory.duplicate()


func refresh_inventory() -> void:
	if _ready:
		_steam.call("getAllItems")


func _connect(signal_name: String, target: Callable) -> void:
	if _steam.has_signal(signal_name) and not _steam.is_connected(signal_name, target):
		_steam.connect(signal_name, target)


# Leaderboards: Steam answers without telling which request it was, so requests run one at
# a time through a queue.


func _queue_board_op(op: Dictionary) -> void:
	if not _ready:
		_fail_board_op(op)
		return
	_board_ops.append(op)
	_pump_board_ops()


func _pump_board_ops() -> void:
	if _board_busy or _board_ops.is_empty():
		return
	_board_busy = true
	var op: Dictionary = _board_ops[0]
	var board: String = op["board"]
	if _board_handles.has(board):
		_run_board_op(op)
	else:
		_steam.call("findLeaderboard", board)


func _run_board_op(op: Dictionary) -> void:
	var board: String = op["board"]
	var handle: int = _board_handles[board]
	var kind: String = op["kind"]
	match kind:
		"submit":
			_steam.call("uploadLeaderboardScore", op["score"], op["keep"], op["details"], handle)
		"top":
			var count: int = op["count"]
			_steam.call("downloadLeaderboardEntries", 1, maxi(count, 1), REQUEST_GLOBAL, handle)
		"around":
			var before: int = op["before"]
			var after: int = op["after"]
			_steam.call("downloadLeaderboardEntries", -before, after, REQUEST_AROUND_USER, handle)


func _finish_board_op() -> void:
	if not _board_ops.is_empty():
		_board_ops.pop_front()
	_board_busy = false
	_pump_board_ops()


func _fail_board_op(op: Dictionary) -> void:
	var board: String = op["board"]
	var kind: String = op["kind"]
	if kind == "submit":
		score_submitted.emit(board, false, 0)
	else:
		leaderboard_received.emit(board, [] as Array[LeaderboardEntry], false)


func _on_board_found(handle: int, found: int) -> void:
	if _board_ops.is_empty():
		_board_busy = false
		return
	var op: Dictionary = _board_ops[0]
	if found == 0 or handle == 0:
		_fail_board_op(op)
		_finish_board_op()
		return
	var board: String = op["board"]
	_board_handles[board] = handle
	_run_board_op(op)


func _on_score_uploaded(success: int, _handle: int, score: Dictionary) -> void:
	if _board_ops.is_empty():
		return
	var op: Dictionary = _board_ops[0]
	var board: String = op["board"]
	var rank: int = score.get("global_rank_new", 0)
	score_submitted.emit(board, success != 0, rank)
	_finish_board_op()


func _on_scores_downloaded(_message: String, _handle: int, rows: Array) -> void:
	if _board_ops.is_empty():
		return
	var op: Dictionary = _board_ops[0]
	var board: String = op["board"]
	var entries: Array[LeaderboardEntry] = []
	for item: Variant in rows:
		if not item is Dictionary:
			continue
		var row: Dictionary = item
		var steam_id: int = row.get("steam_id", 0)
		var rank: int = row.get("global_rank", 0)
		var score: int = row.get("score", 0)
		var display_name: String = str(_steam.call("getFriendPersonaName", steam_id))
		var entry: LeaderboardEntry = LeaderboardEntry.create(
			rank, str(steam_id), display_name, score, steam_id == _steam_id
		)
		var details: Variant = row.get("details", PackedInt32Array())
		if details is PackedInt32Array:
			entry.details = details
		entries.append(entry)
	leaderboard_received.emit(board, entries, true)
	_finish_board_op()


# Inventory Service


func _on_inventory_full_update(handle: int) -> void:
	_read_inventory_result(handle)


func _on_inventory_result(result: int, handle: int) -> void:
	if result != RESULT_OK:
		_destroy_result(handle)
		return
	_read_inventory_result(handle)


func _read_inventory_result(handle: int) -> void:
	var response: Variant = _steam.call("getResultItems", handle)
	_destroy_result(handle)
	if not response is Array:
		return
	var items: Array = response
	var before: Dictionary[int, int] = _inventory.duplicate()
	var was_loaded: bool = _inventory_loaded
	_inventory = {}
	for item: Variant in items:
		if not item is Dictionary:
			continue
		var row: Dictionary = item
		var def_id: int = row.get("item_definition", 0)
		var quantity: int = row.get("quantity", 0)
		var owned: int = _inventory.get(def_id, 0)
		_inventory[def_id] = owned + quantity
	_inventory_loaded = true
	inventory_changed.emit()
	if not was_loaded:
		return
	for def_id: int in _pending_purchases.duplicate():
		var now: int = _inventory.get(def_id, 0)
		var earlier: int = before.get(def_id, 0)
		if now > earlier:
			_pending_purchases.erase(def_id)
			purchase_finished.emit(def_id, true)


func _destroy_result(handle: int) -> void:
	if handle != INVALID_RESULT:
		_steam.call("destroyResult", handle)


func _on_start_purchase_result(result: int, _order_id: int, _transaction_id: int) -> void:
	if result == RESULT_OK:
		return
	# Checkout could not start. Nothing tells which item, so every pending one fails.
	var failed: Array[int] = _pending_purchases.duplicate()
	_pending_purchases.clear()
	for def_id: int in failed:
		purchase_finished.emit(def_id, false)


func _on_prices_result(result: int, currency: String) -> void:
	var items: Array[StoreItem] = []
	if result != RESULT_OK:
		store_items_received.emit(items)
		return
	var response: Variant = _steam.call("getItemsWithPrices")
	if response is Array:
		var rows: Array = response
		for item: Variant in rows:
			if not item is Dictionary:
				continue
			var row: Dictionary = item
			var def_id: int = row.get("item", 0)
			var price: int = row.get("price", 0)
			var title: String = str(_steam.call("getItemDefinitionProperty", def_id, "name"))
			var text: String = str(_steam.call("getItemDefinitionProperty", def_id, "description"))
			var price_text: String = "%.2f %s" % [float(price) / 100.0, currency]
			items.append(StoreItem.create(def_id, title, text, price_text))
	store_items_received.emit(items)
