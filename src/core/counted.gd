class_name Counted
extends RefCounted
## Words that follow a number: "1 run", "2 runs", in Slovak "1 beh", "2 behy", "5 behov".
## A counted text has three keys in the CSV: KEY_ONE, KEY_FEW and KEY_MANY. English fills
## FEW and MANY with the same words.


## Form of a whole number in a language: ONE, FEW or MANY.
static func form(count: int, locale: String) -> String:
	var number: int = absi(count)
	if number == 1:
		return "ONE"
	if locale.begins_with("sk") or locale.begins_with("cs"):
		return "FEW" if number >= 2 and number <= 4 else "MANY"
	return "MANY"


## The translated text of a key for this number, with {n} replaced by it.
static func text(key: String, count: int) -> String:
	var full: String = "%s_%s" % [key, form(count, TranslationServer.get_locale())]
	return str(TranslationServer.translate(full)).format({"n": count})
