@tool
extends EditorPlugin
## Export side of the mobile builds. Adds the Google Play Billing plugin (fetched by
## tools/fetch_play_billing, not in git) to Android exports. The game talks to it through
## src/store/play_billing_iap.gd. Nothing here runs in the game. See docs/mobile.md.

const AAR_DIR: String = "res://addons/google_play_billing"
## Same version as the pinned plugin release was built against.
const BILLING_LIBRARY: String = "com.android.billingclient:billing-ktx:9.1.0"

var _export: EditorExportPlugin


func _enter_tree() -> void:
	_export = PlayBillingExport.new()
	add_export_plugin(_export)


func _exit_tree() -> void:
	remove_export_plugin(_export)
	_export = null


class PlayBillingExport:
	extends EditorExportPlugin

	func _get_name() -> String:
		return "MobileExport"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _export_begin(
		features: PackedStringArray, _is_debug: bool, _path: String, _flags: int
	) -> void:
		if features.has("android") and not _has_billing():
			push_warning("Play Billing is missing: run tools/fetch_play_billing. No purchases.")

	func _get_android_libraries(
		_platform: EditorExportPlatform, debug: bool
	) -> PackedStringArray:
		return PackedStringArray([_aar(debug)]) if _has_billing() else PackedStringArray()

	func _get_android_dependencies(
		_platform: EditorExportPlatform, _debug: bool
	) -> PackedStringArray:
		return PackedStringArray([BILLING_LIBRARY]) if _has_billing() else PackedStringArray()

	func _has_billing() -> bool:
		return FileAccess.file_exists(_aar(true)) and FileAccess.file_exists(_aar(false))

	func _aar(debug: bool) -> String:
		return "%s/GodotGooglePlayBilling-%s.aar" % [AAR_DIR, "debug" if debug else "release"]
