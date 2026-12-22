extends GdUnitTestSuite

const FIXTURES: String = "res://test/fixtures/saves/"

var _dir: String
var _path: String


func before_test() -> void:
	_dir = create_temp_dir("save_store")
	_path = _dir.path_join("save.json")
	SaveStore.new(_path).delete_all()


func _store_with(fixture: String) -> SaveStore:
	DirAccess.copy_absolute(FIXTURES + fixture, _path)
	return SaveStore.new(_path)


func _read_json(file_path: String) -> Dictionary:
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file_path))
	return parsed


func test_missing_file_gives_defaults() -> void:
	var store: SaveStore = SaveStore.new(_path)
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.NEW)
	assert_int(SaveMigrations.version_of(data)).is_equal(SaveMigrations.CURRENT_VERSION)


func test_current_fixture_loads_unchanged() -> void:
	var store: SaveStore = _store_with("v%d.json" % SaveMigrations.CURRENT_VERSION)
	store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.OK)


func test_fixture_v1_moves_up_and_keeps_everything() -> void:
	var store: SaveStore = _store_with("v1.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.MIGRATED)
	assert_int(SaveProfile.biomass(data)).is_equal(140)
	assert_int(SaveProfile.runs(data)).is_equal(6)
	assert_int(SaveProfile.mutation_level(data, "vigor")).is_equal(2)
	assert_float(SaveProfile.dish_best(data, 0)).is_equal_approx(0.41, 0.001)
	assert_int(SaveProfile.record_chain(data)).is_equal(5)
	assert_bool(SaveProfile.hint_seen(data, "did_steer")).is_true()


func test_every_version_has_a_fixture() -> void:
	for version: int in range(1, SaveMigrations.CURRENT_VERSION + 1):
		assert_bool(FileAccess.file_exists(FIXTURES + "v%d.json" % version)).is_true()


func test_round_trip() -> void:
	var store: SaveStore = SaveStore.new(_path)
	var data: Dictionary = SaveMigrations.defaults()
	data["biomass"] = 12
	assert_int(store.save_data(data)).is_equal(OK)
	var loaded: Dictionary = SaveStore.new(_path).load_data()
	assert_int(SaveProfile.biomass(loaded)).is_equal(12)
	assert_bool(FileAccess.file_exists(store.temp_path())).is_false()


func test_save_writes_current_version_even_if_data_says_otherwise() -> void:
	var store: SaveStore = SaveStore.new(_path)
	store.save_data({"version": 0, "biomass": 3})
	assert_int(SaveMigrations.version_of(_read_json(_path))).is_equal(
		SaveMigrations.CURRENT_VERSION
	)


func test_second_save_keeps_previous_as_backup() -> void:
	var store: SaveStore = SaveStore.new(_path)
	var data: Dictionary = SaveMigrations.defaults()
	data["biomass"] = 1
	store.save_data(data)
	assert_bool(FileAccess.file_exists(store.backup_path())).is_false()
	data["biomass"] = 2
	store.save_data(data)
	assert_int(SaveProfile.biomass(_read_json(store.backup_path()))).is_equal(1)
	assert_int(SaveProfile.biomass(store.load_data())).is_equal(2)


func test_corrupt_main_recovers_from_backup() -> void:
	var store: SaveStore = SaveStore.new(_path)
	var data: Dictionary = SaveMigrations.defaults()
	data["biomass"] = 7
	store.save_data(data)
	data["biomass"] = 8
	store.save_data(data)
	DirAccess.copy_absolute(FIXTURES + "corrupt.json", _path)
	var loaded: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RECOVERED_FROM_BACKUP)
	assert_int(SaveProfile.biomass(loaded)).is_equal(7)
	assert_bool(FileAccess.file_exists(store.corrupt_path())).is_true()
	assert_bool(FileAccess.file_exists(_path)).is_false()


func test_corrupt_main_without_backup_resets() -> void:
	var store: SaveStore = _store_with("corrupt.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RESET_CORRUPT)
	assert_int(SaveProfile.biomass(data)).is_equal(0)
	assert_bool(FileAccess.file_exists(store.corrupt_path())).is_true()


func test_non_object_json_counts_as_corrupt() -> void:
	var store: SaveStore = _store_with("not_object.json")
	store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RESET_CORRUPT)


func test_empty_file_counts_as_corrupt() -> void:
	FileAccess.open(_path, FileAccess.WRITE).close()
	var store: SaveStore = SaveStore.new(_path)
	store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RESET_CORRUPT)


func test_missing_main_uses_backup() -> void:
	DirAccess.copy_absolute(FIXTURES + "v1.json", _path + ".bak")
	var store: SaveStore = SaveStore.new(_path)
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RECOVERED_FROM_BACKUP)
	assert_int(SaveProfile.biomass(data)).is_equal(140)


func test_newer_version_is_set_aside_not_destroyed() -> void:
	var store: SaveStore = _store_with("newer.json")
	var data: Dictionary = store.load_data()
	assert_int(store.last_status).is_equal(SaveStore.Status.RESET_NEWER_VERSION)
	assert_int(SaveProfile.biomass(data)).is_equal(0)
	assert_int(SaveMigrations.version_of(_read_json(store.newer_path()))).is_equal(99)


func test_save_creates_missing_directory() -> void:
	var nested: SaveStore = SaveStore.new(_dir.path_join("deep/er/save.json"))
	assert_int(nested.save_data(SaveMigrations.defaults())).is_equal(OK)
	assert_bool(FileAccess.file_exists(nested.path)).is_true()
	nested.delete_all()


func test_delete_all_removes_every_file() -> void:
	var store: SaveStore = SaveStore.new(_path)
	store.save_data(SaveMigrations.defaults())
	store.save_data(SaveMigrations.defaults())
	store.delete_all()
	assert_bool(FileAccess.file_exists(_path)).is_false()
	assert_bool(FileAccess.file_exists(store.backup_path())).is_false()
