extends GdUnitTestSuite


func test_no_steam_gives_null_backend() -> void:
	var backend: PlatformBackend = PlatformFactory.select(null, 480, "")
	assert_object(backend).is_instanceof(NullBackend)
	assert_str(backend.backend_name()).is_equal("null")


func test_working_steam_gives_steam_backend() -> void:
	var backend: PlatformBackend = PlatformFactory.select(FakeSteam.new(), 480, "")
	assert_object(backend).is_instanceof(SteamBackend)
	assert_str(backend.player_name()).is_equal("Fake Player")


func test_steam_that_fails_to_init_falls_back() -> void:
	var steam: FakeSteam = FakeSteam.new()
	steam.init_status = 1
	var backend: PlatformBackend = PlatformFactory.select(steam, 480, "")
	assert_object(backend).is_instanceof(NullBackend)
	assert_bool(steam.calls.has("steamInitEx")).is_true()


func test_this_build_has_no_steam_extension() -> void:
	# The repository never bundles GodotSteam, so the real factory must pick the fallback.
	assert_bool(PlatformFactory.steam_available()).is_false()
	assert_object(PlatformFactory.create(480, "")).is_instanceof(NullBackend)
	assert_object(Platform.backend).is_instanceof(NullBackend)
	assert_object(Platform.iap).is_instanceof(NullIap)
	assert_bool(Platform.entitlements.is_demo()).is_false()
