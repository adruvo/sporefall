class_name IapBackend
extends RefCounted
## Interface for in-game purchases, whatever store is behind it.
##
## Game code asks Entitlements.owns(id) and calls purchase(id); it never knows whether the
## answer came from Steam Inventory, Google Play Billing or the local NullIap.

signal products_received(products: Array[StoreProduct])
signal purchase_finished(product_id: String, success: bool)
signal ownership_changed
## The store accepted the order but the money is not there yet (cash, parental approval).
## Nothing is unlocked; ownership_changed fires when the payment goes through.
signal purchase_pending(product_id: String)
## Answer to restore_purchases(). reached is false when the store could not be asked.
signal restore_finished(reached: bool)


func backend_name() -> String:
	return "base"


func is_available() -> bool:
	return false


func request_products() -> void:
	pass


func purchase(_product_id: String) -> void:
	pass


## Asks the store again what the player owns (new device, reinstall).
func restore_purchases() -> void:
	pass


## The app came back to the front: a purchase may have finished outside of it.
func refresh() -> void:
	pass


func is_pending(_product_id: String) -> bool:
	return false


func owns(_product_id: String) -> bool:
	return false


func owned_quantity(product_id: String) -> int:
	return 1 if owns(product_id) else 0
