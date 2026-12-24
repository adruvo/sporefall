class_name MutationDef
extends RefCounted
## One node of the mutation web. Plain data, built by MutationDefs.

enum Arm { GROWTH, FEEDING, SPORES, WAR, CONTROL }
## How the effect of one level is written in the preview.
enum Unit { PERCENT, COUNT, SECONDS, RULE }

var id: String = ""
var arm: Arm = Arm.GROWTH
## Place in the web: ring is the distance from the middle, offset the angle off the arm.
var ring: float = 1.0
var offset: float = 0.0
## Ids of neighbors. The node can be bought once one of them is owned. Empty: from start.
var links: PackedStringArray = PackedStringArray()
var max_level: int = 1
var cost: int = 10
var growth: float = 2.0
var unit: Unit = Unit.PERCENT
## Effect of one level in the unit (25 means +25 percent, 5 means +5).
var step: float = 0.0
## Dish that must be unlocked before the node shows what it is. It is also the page of the
## web the node lives on.
var dish_required: int = 0
## Id of the other side of a fork, empty for an ordinary node. A colony has one side.
var other_side: String = ""


## Place on its page, in rings around the middle. The first page has five arms, on the
## later ones the offset is the whole angle.
func place() -> Vector2:
	var angle: float = offset - PI * 0.5
	if dish_required == 0:
		angle += TAU * float(arm) / 5.0
	return Vector2.RIGHT.rotated(angle) * ring


func is_fork() -> bool:
	return not other_side.is_empty()


func is_rule() -> bool:
	return unit == Unit.RULE


func name_key() -> String:
	return "MUT_%s_NAME" % id.to_upper()


func description_key() -> String:
	return "MUT_%s_DESC" % id.to_upper()


## Which way of playing a side of a fork is made for.
func made_for_key() -> String:
	return "MUT_%s_FOR" % id.to_upper()
