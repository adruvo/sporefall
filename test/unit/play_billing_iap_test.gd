extends GdUnitTestSuite
## PlayBillingIap against FakePlayBilling, which speaks the plugin's real protocol.

const UNLOCK: String = "full_game_unlock"

var _path: String
var _play: FakePlayBilling
var _iap: PlayBillingIap
var _log: PackedStringArray = PackedStringArray()


func before_test() -> void:
	_path = create_temp_dir("play_billing").path_join("purchases.cfg")
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	_play = FakePlayBilling.new()
	_play.catalog[UNLOCK] = "4,99 EUR"
	_open()


func _open() -> void:
	_log.clear()
	_iap = PlayBillingIap.new(_play, PackedStringArray([UNLOCK]), _path)
	_iap.products_received.connect(_on_products)
	_iap.purchase_finished.connect(_on_finished)
	_iap.purchase_pending.connect(_on_pending)
	_iap.ownership_changed.connect(_on_changed)
	_iap.restore_finished.connect(_on_restored)


func _started() -> void:
	_iap.start()
	_play.pump()
	_log.clear()


func _on_products(products: Array[StoreProduct]) -> void:
	for product: StoreProduct in products:
		_log.append("product %s %s" % [product.id, product.price_text])


func _on_finished(product_id: String, success: bool) -> void:
	_log.append("finished %s %s" % [product_id, success])


func _on_pending(product_id: String) -> void:
	_log.append("pending " + product_id)


func _on_changed() -> void:
	_log.append("changed")


func _on_restored(reached: bool) -> void:
	_log.append("restored %s" % reached)


func test_not_available_without_the_plugin() -> void:
	assert_bool(PlayBillingIap.available()).is_false()
	assert_bool(_iap.is_available()).is_false()
	assert_str(_iap.backend_name()).is_equal("play_billing")


func test_start_asks_for_purchases_and_products() -> void:
	_iap.start()
	_play.pump()
	assert_bool(_iap.is_available()).is_true()
	assert_array(_play.calls).is_equal(
		["initPlugin", "startConnection", "queryPurchases:inapp", "queryProductDetails:inapp"]
	)
	assert_array(_log).is_equal(["product full_game_unlock 4,99 EUR"])
	_iap.request_products()
	assert_int(_log.size()).is_equal(2)
	assert_bool(_iap.owns(UNLOCK)).is_false()


func test_purchase_unlocks_and_is_acknowledged_once() -> void:
	_started()
	_iap.purchase(UNLOCK)
	assert_int(_play.count("purchase")).is_equal(1)
	_play.finish_sheet(UNLOCK, PlayBillingIap.STATE_PURCHASED)
	assert_array(_log).is_equal(["changed", "finished full_game_unlock true"])
	_play.pump()
	assert_int(_play.count("acknowledgePurchase")).is_equal(1)
	_iap.refresh()
	_play.pump()
	assert_int(_play.count("acknowledgePurchase")).is_equal(1)
	assert_bool(_iap.owns(UNLOCK)).is_true()
	_log.clear()
	_iap.purchase(UNLOCK)
	assert_array(_log).is_equal(["finished full_game_unlock true"])
	assert_int(_play.count("purchase")).is_equal(1)


func test_failed_acknowledge_is_repeated() -> void:
	_started()
	_play.acknowledge_code = 2
	_iap.purchase(UNLOCK)
	_play.finish_sheet(UNLOCK, PlayBillingIap.STATE_PURCHASED)
	_play.pump()
	assert_bool(_iap.owns(UNLOCK)).is_true()
	_play.acknowledge_code = 0
	_iap.refresh()
	_play.pump()
	assert_int(_play.count("acknowledgePurchase")).is_equal(2)
	assert_bool(_play.purchases[0]["is_acknowledged"]).is_true()


func test_cancel_and_errors_do_not_unlock() -> void:
	_started()
	_iap.purchase(UNLOCK)
	_play.close_sheet(PlayBillingIap.USER_CANCELED)
	_play.launch_code = 3
	_iap.purchase(UNLOCK)
	_iap.purchase("unknown")
	assert_array(_log).is_equal(
		[
			"finished full_game_unlock false",
			"finished full_game_unlock false",
			"finished unknown false"
		]
	)
	assert_bool(_iap.owns(UNLOCK)).is_false()


func test_pending_purchase_unlocks_only_when_paid() -> void:
	_started()
	_iap.purchase(UNLOCK)
	_play.finish_sheet(UNLOCK, PlayBillingIap.STATE_PENDING)
	_play.pump()
	assert_array(_log).is_equal(["pending full_game_unlock"])
	assert_bool(_iap.owns(UNLOCK)).is_false()
	assert_bool(_iap.is_pending(UNLOCK)).is_true()
	assert_int(_play.count("acknowledgePurchase")).is_equal(0)
	# A second tap explains again instead of opening another order.
	_iap.purchase(UNLOCK)
	assert_int(_play.count("purchase")).is_equal(1)
	_log.clear()
	_play.purchases[0]["purchase_state"] = PlayBillingIap.STATE_PURCHASED
	_iap.refresh()
	_play.pump()
	assert_array(_log).is_equal(["changed"])
	assert_bool(_iap.owns(UNLOCK)).is_true()
	assert_bool(_iap.is_pending(UNLOCK)).is_false()
	assert_int(_play.count("acknowledgePurchase")).is_equal(1)


func test_restore_on_a_new_phone() -> void:
	_started()
	_play.purchases.append(FakePlayBilling.make_purchase(UNLOCK, 1, true))
	_iap.restore_purchases()
	_play.pump()
	assert_array(_log).is_equal(["changed", "restored true"])
	assert_bool(_iap.owns(UNLOCK)).is_true()


func test_ownership_survives_an_offline_start_and_a_refund_takes_it_back() -> void:
	_play.purchases.append(FakePlayBilling.make_purchase(UNLOCK, 1, true))
	_started()
	_play.connect_code = 2
	_play.lose_connection()
	_open()
	assert_bool(_iap.owns(UNLOCK)).is_true()
	_iap.start()
	_iap.restore_purchases()
	_play.pump()
	assert_bool(_iap.owns(UNLOCK)).is_true()
	assert_array(_log).is_equal(["restored false"])
	_log.clear()
	_play.connect_code = 0
	_play.purchases.clear()
	_iap.refresh()
	_play.pump()
	assert_bool(_iap.owns(UNLOCK)).is_false()
	assert_array(_log).contains(["changed"])
	_open()
	assert_bool(_iap.owns(UNLOCK)).is_false()


func test_failed_query_keeps_what_is_owned() -> void:
	_play.purchases.append(FakePlayBilling.make_purchase(UNLOCK, 1, true))
	_started()
	_play.purchases_code = 2
	_play.purchases.clear()
	_iap.refresh()
	_play.pump()
	assert_bool(_iap.owns(UNLOCK)).is_true()


func test_purchase_before_the_store_answered_waits_for_it() -> void:
	_iap.start()
	_iap.purchase(UNLOCK)
	assert_int(_play.count("purchase")).is_equal(0)
	_play.pump()
	assert_int(_play.count("purchase")).is_equal(1)
	_play.finish_sheet(UNLOCK, PlayBillingIap.STATE_PURCHASED)
	assert_array(_log).contains(["finished full_game_unlock true"])


func test_purchase_fails_without_a_store_or_a_product() -> void:
	_play.connect_code = 3
	_iap.start()
	_iap.purchase(UNLOCK)
	_play.pump()
	assert_array(_log).is_equal(["finished full_game_unlock false"])
	_play.connect_code = 0
	_play.catalog.clear()
	_log.clear()
	_iap.purchase(UNLOCK)
	_play.pump()
	assert_array(_log).is_equal(["finished full_game_unlock false"])


func test_already_owned_answer_is_resolved_by_the_purchase_list() -> void:
	_started()
	_play.purchases.append(FakePlayBilling.make_purchase(UNLOCK, 1, true))
	_play.launch_code = PlayBillingIap.ITEM_ALREADY_OWNED
	_iap.purchase(UNLOCK)
	_play.pump()
	assert_array(_log).is_equal(["changed", "finished full_game_unlock true"])


func test_already_owned_without_a_purchase_ends_as_failed() -> void:
	_started()
	_iap.purchase(UNLOCK)
	_play.close_sheet(PlayBillingIap.ITEM_ALREADY_OWNED)
	_play.pump()
	assert_array(_log).is_equal(["finished full_game_unlock false"])


func test_resume_during_the_sheet_does_not_end_the_purchase() -> void:
	_started()
	_iap.purchase(UNLOCK)
	_iap.refresh()
	_play.pump()
	assert_array(_log).is_empty()
	_play.finish_sheet(UNLOCK, PlayBillingIap.STATE_PURCHASED)
	assert_array(_log).is_equal(["changed", "finished full_game_unlock true"])


func test_strange_answers_are_ignored() -> void:
	_started()
	_play.query_purchases_response.emit({})
	_play.query_purchases_response.emit({"response_code": 0, "purchases": ["text", 5]})
	_play.on_purchase_updated.emit({"response_code": 0, "purchases": null})
	_play.query_product_details_response.emit({"response_code": 0, "product_details": [1]})
	assert_bool(_iap.owns(UNLOCK)).is_false()
