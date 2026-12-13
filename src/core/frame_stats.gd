class_name FrameStats
extends Node
## Prints frame times to the log every few seconds, for measuring on real phones:
##   adb logcat -s godot | findstr frame_stats
## Added by the Mobile autoload when the game runs with --frame-stats.

const REPORT_SECONDS: float = 5.0

var _samples: PackedFloat32Array = PackedFloat32Array()
var _left: float = REPORT_SECONDS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	_samples.append(delta * 1000.0)
	_left -= delta
	if _left > 0.0:
		return
	print(report(_samples))
	_samples.clear()
	_left = REPORT_SECONDS


## One log line: average, 95th percentile and worst frame in milliseconds.
static func report(samples: PackedFloat32Array) -> String:
	if samples.is_empty():
		return "frame_stats: no frames"
	var sorted: PackedFloat32Array = samples.duplicate()
	sorted.sort()
	var total: float = 0.0
	for value: float in sorted:
		total += value
	var average: float = total / float(sorted.size())
	var late: float = sorted[mini(int(float(sorted.size()) * 0.95), sorted.size() - 1)]
	return (
		"frame_stats: %d frames, avg %.1f ms (%.0f fps), p95 %.1f ms, max %.1f ms"
		% [sorted.size(), average, 1000.0 / average, late, sorted[-1]]
	)
