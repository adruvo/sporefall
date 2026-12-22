class_name Drive
extends RefCounted
## How awake the mat is. A small mat grows by itself. A large one falls into a crawl when it
## is left alone, and pulling, a good cut or a burst wakes it up again. So a strong colony is
## worth as much as the hand that leads it.

## Ticks from wide awake to asleep, and how long it stays awake before that starts.
const FADE_TICKS: float = 110.0
const HOLD_TICKS: int = 45
## What each verb does: pulling wakes it slowly and not all the way.
const PULL_STEP: float = 0.03
const PULL_TOP: float = 0.7
const BURST_LEVEL: float = 0.85
## Below this the mat counts as asleep, for the hint and the picture.
const ASLEEP: float = 0.12

## 0 asleep, 1 wide awake.
var level: float = 0.0
## Cells per tick the mat gets for free.
var calm_rate: float = 6.0
## Share of the rest it can get at all, the gel of the dish.
var gel: float = 1.0
## True when the size of the mat asks for more than it gets.
var is_held_back: bool = false
## How awake pulling alone can keep it.
var pull_top: float = PULL_TOP

var _hold: int = 0


func _init(calm: float, richness: float = 1.0) -> void:
	calm_rate = calm
	gel = richness


func pull() -> void:
	if level < pull_top:
		level = minf(level + PULL_STEP, pull_top)
	_hold = maxi(_hold, 10)


func wake(to: float) -> void:
	level = maxf(level, to)
	_hold = HOLD_TICKS


func step() -> void:
	if _hold > 0:
		_hold -= 1
		return
	level = maxf(level - 1.0 / FADE_TICKS, 0.0)


## What is left of a growth rate: all of it up to the calm rate, the rest as far as the mat is
## awake.
func temper(rate: float) -> float:
	is_held_back = rate > calm_rate * 1.4 and level < ASLEEP
	if rate <= calm_rate:
		return rate
	return calm_rate + (rate - calm_rate) * level * gel
