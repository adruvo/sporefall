class_name DevTools
extends RefCounted
## Starts development tools from user command line arguments (after "--"):
##   --autoplay=smoke   scripted visual playtest with screenshots (tools/autoplay.gd)
##   --bench=2000       performance bench with N pooled objects (tools/bench.gd)
## The tools folder is not in release exports, so those ignore these arguments.
## A debug build on a phone reads the arguments from user://dev_args.txt (tools\android.cmd args).

const TOOLS: Dictionary[String, String] = {
	"--autoplay": "res://tools/autoplay.gd",
	"--bench": "res://tools/bench.gd",
	"--gallery": "res://tools/gallery.gd",
	"--frames": "res://tools/frame_log.gd",
}

const PHONE_ARGUMENTS: String = "user://dev_args.txt"

## Tests set this so a window that loses focus does not open the pause menu mid-test.
static var force_automated: bool = false


## Value of "--name=value" in the arguments, "" when absent. "--name" alone gives "1".
static func argument(arguments: PackedStringArray, name: String) -> String:
	for raw: String in arguments:
		if raw == name:
			return "1"
		if raw.begins_with(name + "="):
			return raw.substr(name.length() + 1)
	return ""


## Arguments after "--", plus the ones a debug build on a phone finds in its user folder
## (Android does not let anyone pass arguments to an app from outside).
static func user_arguments() -> PackedStringArray:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	var phone: bool = OS.is_debug_build() and OS.has_feature("mobile")
	if phone and FileAccess.file_exists(PHONE_ARGUMENTS):
		arguments.append_array(parse_arguments(FileAccess.get_file_as_string(PHONE_ARGUMENTS)))
	return arguments


static func parse_arguments(text: String) -> PackedStringArray:
	return text.replace("\n", " ").replace("\r", " ").split(" ", false)


## True when a script drives the game instead of a player: a dev tool from the command
## line, or a test that set force_automated. The game then does not pause itself when
## the window loses focus.
static func is_automated() -> bool:
	if force_automated:
		return true
	var arguments: PackedStringArray = user_arguments()
	for flag: String in TOOLS:
		if not argument(arguments, flag).is_empty():
			return true
	return false


## The frame log measures the start, so it needs the boot screen like a player.
static func skips_boot() -> bool:
	return is_automated() and argument(user_arguments(), "--frames").is_empty()


static func attach_if_requested(host: Node) -> void:
	var arguments: PackedStringArray = user_arguments()
	for flag: String in TOOLS:
		var value: String = argument(arguments, flag)
		if value.is_empty() or not ResourceLoader.exists(TOOLS[flag]):
			continue
		var script: GDScript = load(TOOLS[flag])
		var tool_node: Node = script.new()
		tool_node.set("argument", value)
		host.add_child.call_deferred(tool_node)
