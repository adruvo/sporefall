# gdlint: disable=function-name
class_name FakePlayBilling
extends RefCounted
## Stands in for the GodotGooglePlayBilling singleton (plugin 3.3.0): same method names,
## arguments, signals and dictionary keys. Answers wait in a queue until pump(), as the
## real ones arrive on a later frame. The test plays Google and the player.

signal connected
signal disconnected
signal connect_error(response_code: int, debug_message: String)
signal query_product_details_response(response: Dictionary)
signal query_purchases_response(response: Dictionary)
signal on_purchase_updated(response: Dictionary)
signal consume_purchase_response(response: Dictionary)
signal acknowledge_purchase_response(response: Dictionary)

## Response codes the next calls answer with.
var connect_code: int = 0
var details_code: int = 0
var purchases_code: int = 0
var launch_code: int = 0
var acknowledge_code: int = 0
## Products Google knows, id to formatted price.
var catalog: Dictionary[String, String] = {}
## Purchases of the account: dictionaries as the plugin builds them.
var purchases: Array[Dictionary] = []
## Every call in order, for example "purchase:full_game_unlock".
var calls: PackedStringArray = PackedStringArray()

var _ready: bool = false
var _known: Dictionary[String, bool] = {}
var _queue: Array[Callable] = []


func pump() -> void:
	while not _queue.is_empty():
		var answer: Callable = _queue.pop_front()
		answer.call()


func count(call_name: String) -> int:
	var found: int = 0
	for entry: String in calls:
		if entry == call_name or entry.begins_with(call_name + ":"):
			found += 1
	return found


## A purchase of the account in the plugin's format.
static func make_purchase(product_id: String, state: int, acknowledged: bool) -> Dictionary:
	return {
		"purchase_token": "token_" + product_id,
		"purchase_state": state,
		"is_acknowledged": acknowledged,
		"quantity": 1,
		"product_ids": PackedStringArray([product_id]),
	}


## The player finishes the Google Play sheet. state 1 paid, 2 pending.
func finish_sheet(product_id: String, state: int) -> void:
	var bought: Dictionary = make_purchase(product_id, state, false)
	purchases.append(bought)
	on_purchase_updated.emit({"response_code": 0, "debug_message": "", "purchases": [bought]})


func close_sheet(code: int = 1) -> void:
	on_purchase_updated.emit({"response_code": code, "debug_message": ""})


func initPlugin() -> void:
	calls.append("initPlugin")


func startConnection() -> void:
	calls.append("startConnection")
	_queue.append(_answer_connection)


## The real call gives 0 or 1 to GDScript, not a bool.
func isReady() -> int:
	return 1 if _ready else 0


func queryProductDetails(ids: PackedStringArray, type: String) -> void:
	calls.append("queryProductDetails:" + type)
	_queue.append(_answer_details.bind(ids))


func queryPurchases(type: String, _suspended: bool) -> void:
	calls.append("queryPurchases:" + type)
	_queue.append(_answer_purchases)


func purchase(id: String, _option: String, _offer: String, _personalized: bool) -> Dictionary:
	calls.append("purchase:" + id)
	var code: int = launch_code if _known.has(id) else 5
	return {"response_code": code, "debug_message": ""}


func acknowledgePurchase(token: String) -> void:
	calls.append("acknowledgePurchase:" + token)
	_queue.append(_answer_acknowledge.bind(token))


func lose_connection() -> void:
	_ready = false
	disconnected.emit()


func _answer_connection() -> void:
	_ready = connect_code == 0
	if _ready:
		connected.emit()
	else:
		connect_error.emit(connect_code, "no store")


func _answer_details(ids: PackedStringArray) -> void:
	var response: Dictionary = {"response_code": details_code, "debug_message": ""}
	if details_code == 0:
		var details: Array[Dictionary] = []
		for id: String in ids:
			if not catalog.has(id):
				continue
			_known[id] = true
			var offers: Array[Dictionary] = [{"formatted_price": catalog[id]}]
			var entry: Dictionary = {"product_id": id, "name": "Full game", "description": "All"}
			entry["one_time_purchase_offer_details_list"] = offers
			details.append(entry)
		response["product_details"] = details
	query_product_details_response.emit(response)


func _answer_purchases() -> void:
	var response: Dictionary = {"response_code": purchases_code, "debug_message": ""}
	if purchases_code == 0:
		response["purchases"] = purchases.duplicate(true)
	query_purchases_response.emit(response)


func _answer_acknowledge(token: String) -> void:
	if acknowledge_code == 0:
		for bought: Dictionary in purchases:
			if bought["purchase_token"] == token:
				bought["is_acknowledged"] = true
	acknowledge_purchase_response.emit({"response_code": acknowledge_code, "token": token})
