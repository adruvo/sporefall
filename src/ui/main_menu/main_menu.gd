extends Control
## Main menu: play, settings, quit. Works with keyboard, gamepad, mouse and touch.

const SETTINGS_SCENE: PackedScene = preload("res://src/ui/settings/settings_screen.tscn")

@onready var _content: MarginContainer = %Content
@onready var _play: Button = %Play
@onready var _settings: Button = %Settings
@onready var _quit: Button = %Quit
@onready var _progress: Label = %Progress
@onready var _bank: Label = %Bank
@onready var _demo_badge: PanelContainer = %DemoBadge
@onready var _version: Label = %Version
@onready var _hints: HintBar = %Hints


func _ready() -> void:
	_play.pressed.connect(_on_play)
	_settings.pressed.connect(_on_settings)
	_quit.pressed.connect(_on_quit)
	_demo_badge.visible = Platform.entitlements.is_demo()
	_version.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_version.text = "v%s" % str(ProjectSettings.get_setting("application/config/version", ""))
	_hints.set_hints([&"ui_accept", &"ui_cancel"], ["HINT_SELECT", "HINT_QUIT"])
	# Quit makes no sense on phones and consoles handle it themselves.
	_quit.visible = not OS.has_feature("mobile")
	_refresh_progress()
	Audio.play_ambience()
	UiOverlay.focus(_play)
	Juice.slide_in(_content, Vector2(-60.0, 0.0), 0.4)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_progress()


func _unhandled_input(event: InputEvent) -> void:
	if _is_blocked():
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_quit()


func _is_blocked() -> bool:
	return _content.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED


func _refresh_progress() -> void:
	var data: Dictionary = Save.data
	var started: bool = SaveProfile.has_progress(data)
	_play.text = "MENU_CONTINUE" if started else "MENU_PLAY"
	_progress.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_bank.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_progress.visible = started
	_bank.visible = started
	if not started:
		return
	var dish: int = SaveProfile.current_dish(data)
	_progress.text = tr("MENU_PROGRESS").format(
		{
			"dish": tr(DishDefs.name_key(dish)),
			"best": floori(SaveProfile.dish_best(data, dish) * 100.0)
		}
	)
	_bank.text = tr("MENU_BANK").format(
		{"bank": SaveProfile.biomass(data), "mutations": SaveProfile.mutation_count(data)}
	)


func _on_play() -> void:
	Audio.play_ui(&"ui_confirm")
	SceneRouter.go_to_game()


func _on_settings() -> void:
	var screen: Control = SETTINGS_SCENE.instantiate()
	UiOverlay.open(_content, screen, self)


func _on_quit() -> void:
	if not _quit.visible:
		return
	var dialog: ConfirmDialog = ConfirmDialog.create("QUIT_TITLE", "QUIT_TEXT", "QUIT_CONFIRM")
	UiOverlay.open(_content, dialog, self)
	dialog.finished.connect(_on_quit_answer)


func _on_quit_answer(confirmed: bool) -> void:
	if confirmed:
		SceneRouter.quit_game()
