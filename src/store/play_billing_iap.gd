class_name PlayBillingIap
extends IapBackend
## IapBackend for Google Play: non-consumable products through the official Godot plugin
## "GodotGooglePlayBilling" 3.3.0 (Play Billing Library 9). The only file that talks to it.
##
## The rules that matter:
## - a product is owned when Google says PURCHASED, never while it is PENDING;
## - every purchase is acknowledged, otherwise Google refunds it after three days. A lost
##   acknowledgement is repeated the next time the purchases are asked (start, resume);
## - the answer to "what does the player own" replaces the local list, so a refund locks
##   the game again. The local list is only there for a start without a connection.

const SINGLETON: StringName = &"GodotGooglePlayBilling"
const PRODUCT_TYPE: String = "inapp"
const CACHE_SECTION: String = "owned"

## BillingResponseCode
const OK_CODE: int = 0
const USER_CANCELED: int = 1
const ITEM_ALREADY_OWNED: int = 7
const FAILED_CODE: int = 6

## Purchase.PurchaseState
const STATE_PURCHASED: int = 1
const STATE_PENDING: int = 2

var _billing: Object
var _product_ids: PackedStringArray
var _cache_path: String
var _products: Dictionary[String, StoreProduct] = {}
var _owned: Dictionary[String, bool] = {}
var _pending: Dictionary[String, bool] = {}
var _started: bool = false
var _connecting: bool = false
## Product the player wants, from purchase() until the store answered.
var _buying: String = ""
var _launched: bool = false
## Google said "already owned": the next purchase list decides.
var _checking_owned: bool = false
var _restoring: bool = false


func _init(billing: Object, product_ids: PackedStringArray, cache_path: String) -> void:
	_billing = billing
	_product_ids = product_ids
	_cache_path = cache_path
	_read_cache()


static func available() -> bool:
	return Engine.has_singleton(SINGLETON)


## Connects to Google Play. Products and purchases are asked as soon as it answers.
func start() -> void:
	if not _started:
		_started = true
		_billing.connect("connected", _on_connected)
		_billing.connect("disconnected", _on_disconnected)
		_billing.connect("connect_error", _on_connect_error)
		_billing.connect("query_product_details_response", _on_products)
		_billing.connect("query_purchases_response", _on_purchases)
		_billing.connect("on_purchase_updated", _on_purchase_updated)
		_billing.connect("acknowledge_purchase_response", _on_acknowledged)
		_billing.call("initPlugin")
	_connect_store()


func backend_name() -> String:
	return "play_billing"


func is_available() -> bool:
	return _is_ready()


func request_products() -> void:
	if not _products.is_empty():
		_emit_products()
	elif _is_ready():
		_query_products()
	else:
		_connect_store()


func purchase(product_id: String) -> void:
	if not _product_ids.has(product_id):
		purchase_finished.emit(product_id, false)
		return
	if owns(product_id):
		purchase_finished.emit(product_id, true)
		return
	if is_pending(product_id):
		purchase_pending.emit(product_id)
		return
	if not _buying.is_empty():
		return
	_buying = product_id
	_launched = false
	if not _is_ready():
		_connect_store()
	elif not _products.has(product_id):
		_query_products()
	else:
		_launch()


func restore_purchases() -> void:
	_restoring = true
	if _is_ready():
		_query_purchases()
	else:
		_connect_store()


func refresh() -> void:
	if not _started:
		return
	if _is_ready():
		_query_purchases()
	else:
		_connect_store()


func is_pending(product_id: String) -> bool:
	return _pending.has(product_id)


func owns(product_id: String) -> bool:
	return _owned.has(product_id)


func _is_ready() -> bool:
	return _started and _flag(_billing.call("isReady"))


func _connect_store() -> void:
	if _connecting:
		return
	_connecting = true
	_billing.call("startConnection")


func _query_products() -> void:
	_billing.call("queryProductDetails", _product_ids, PRODUCT_TYPE)


func _query_purchases() -> void:
	_billing.call("queryPurchases", PRODUCT_TYPE, false)


## Opens the Google Play sheet. The result comes as on_purchase_updated.
func _launch() -> void:
	_launched = true
	var answer: Variant = _billing.call("purchase", _buying, "", "", false)
	var code: int = _code(answer)
	if code == ITEM_ALREADY_OWNED:
		_checking_owned = true
		_query_purchases()
	elif code != OK_CODE:
		_fail_purchase()


func _on_connected() -> void:
	_connecting = false
	_query_purchases()
	_query_products()


func _on_disconnected() -> void:
	_connecting = false


func _on_connect_error(code: int, message: String) -> void:
	_connecting = false
	print("Play Billing not available: %d %s" % [code, message])
	_fail_purchase()
	_finish_restore(false)


func _on_products(response: Dictionary) -> void:
	if _code(response) == OK_CODE:
		var details: Array = _array(response.get("product_details"))
		for item: Variant in details:
			if item is Dictionary:
				var product: Dictionary = item
				_add_product(product)
		_emit_products()
	if _buying.is_empty() or _launched:
		return
	if _products.has(_buying):
		_launch()
	else:
		_fail_purchase()


func _on_purchases(response: Dictionary) -> void:
	if _code(response) != OK_CODE:
		_finish_restore(false)
		if _checking_owned:
			_fail_purchase()
		return
	var before: Dictionary[String, bool] = _owned.duplicate()
	_owned.clear()
	_pending.clear()
	_take(_array(response.get("purchases")))
	if _owned != before:
		_write_cache()
		ownership_changed.emit()
	_finish_restore(true)
	# During a purchase this list also arrives when the app resumes; only a "yes" or the
	# answer to "already owned" ends the purchase.
	if not _buying.is_empty() and (owns(_buying) or _checking_owned):
		_finish_purchase(owns(_buying))


func _on_purchase_updated(response: Dictionary) -> void:
	var code: int = _code(response)
	if code == ITEM_ALREADY_OWNED:
		_checking_owned = true
		_query_purchases()
		return
	if code != OK_CODE:
		_fail_purchase()
		return
	var before: Dictionary[String, bool] = _owned.duplicate()
	_take(_array(response.get("purchases")))
	if _owned != before:
		_write_cache()
		ownership_changed.emit()
	if _buying.is_empty():
		return
	if owns(_buying):
		_finish_purchase(true)
	elif is_pending(_buying):
		var product_id: String = _buying
		_buying = ""
		_launched = false
		purchase_pending.emit(product_id)
	else:
		_fail_purchase()


func _on_acknowledged(response: Dictionary) -> void:
	# Nothing to undo: the purchase stays valid and is acknowledged again on the next query.
	if _code(response) != OK_CODE:
		print("Play Billing: acknowledge failed with %d, will retry" % _code(response))


## Books purchases: owned or pending, and acknowledges the paid ones.
func _take(purchases: Array) -> void:
	for item: Variant in purchases:
		if not item is Dictionary:
			continue
		var bought: Dictionary = item
		var state: int = _int(bought.get("purchase_state"), 0)
		for product: Variant in _array(bought.get("product_ids")):
			var product_id: String = str(product)
			if not _product_ids.has(product_id):
				continue
			if state == STATE_PURCHASED:
				_owned[product_id] = true
				_pending.erase(product_id)
			elif state == STATE_PENDING:
				_pending[product_id] = true
		if state == STATE_PURCHASED and not _flag(bought.get("is_acknowledged")):
			_billing.call("acknowledgePurchase", str(bought.get("purchase_token", "")))


func _add_product(details: Dictionary) -> void:
	var price: String = ""
	var offers: Array = _array(details.get("one_time_purchase_offer_details_list"))
	if not offers.is_empty() and offers[0] is Dictionary:
		var offer: Dictionary = offers[0]
		price = str(offer.get("formatted_price", ""))
	var product_id: String = str(details.get("product_id", ""))
	_products[product_id] = StoreProduct.create(
		product_id, str(details.get("name", "")), str(details.get("description", "")), price
	)


func _emit_products() -> void:
	var list: Array[StoreProduct] = []
	for product_id: String in _products:
		list.append(_products[product_id])
	products_received.emit(list)


func _fail_purchase() -> void:
	_finish_purchase(false)


func _finish_purchase(success: bool) -> void:
	if _buying.is_empty():
		return
	var product_id: String = _buying
	_buying = ""
	_launched = false
	_checking_owned = false
	purchase_finished.emit(product_id, success)


func _finish_restore(reached: bool) -> void:
	if _restoring:
		_restoring = false
		restore_finished.emit(reached)


func _read_cache() -> void:
	var config: ConfigFile = ConfigFile.new()
	if config.load(_cache_path) != OK or not config.has_section(CACHE_SECTION):
		return
	for product_id: String in config.get_section_keys(CACHE_SECTION):
		if _product_ids.has(product_id) and config.get_value(CACHE_SECTION, product_id) == true:
			_owned[product_id] = true


func _write_cache() -> void:
	var config: ConfigFile = ConfigFile.new()
	for product_id: String in _owned:
		config.set_value(CACHE_SECTION, product_id, true)
	config.save(_cache_path)


static func _code(response: Variant) -> int:
	if response is Dictionary:
		var values: Dictionary = response
		return _int(values.get("response_code"), FAILED_CODE)
	return FAILED_CODE


## Java booleans come back from a call as 0 or 1, inside a dictionary as bool.
static func _flag(value: Variant) -> bool:
	if value is bool:
		var flag: bool = value
		return flag
	return _int(value, 0) != 0


static func _int(value: Variant, fallback: int) -> int:
	if value is int:
		var number: int = value
		return number
	return fallback


## Java arrays arrive as Array or PackedStringArray.
static func _array(value: Variant) -> Array:
	if value is Array:
		var items: Array = value
		return items
	if value is PackedStringArray:
		var texts: PackedStringArray = value
		return Array(texts)
	return []
