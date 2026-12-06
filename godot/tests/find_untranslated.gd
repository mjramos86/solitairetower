extends SceneTree

## Dev tool: prints every authored string in the narrative and game data that
## has no French translation (the reference map), as JSON.
## Run: godot --headless --path godot --script res://tests/find_untranslated.gd

const SKIP_KEYS := ["id", "img", "speaker", "effect", "icon", "reveals", "portrait", "mode", "type", "gtype", "key", "art", "next", "sfx", "heard"]
const FR := preload("res://scripts/data/translations_fr.gd")

var found := []


func _walk(v, key := "") -> void:
	if key in SKIP_KEYS:
		return
	if v is String or v is StringName:
		var s := String(v)
		if s.strip_edges() != "" and not FR.MAP.has(s) and not s in found:
			found.append(s)
	elif v is Array:
		for x in v:
			_walk(x, key)
	elif v is Dictionary:
		for k in v:
			_walk(v[k], String(k))


func _init() -> void:
	for src in [Narrative.PATRONS, Narrative.LORE, Narrative.MARIE_GREETING,
			Narrative.MARIE_CHECKIN_INTRO, Narrative.MARIE_CHECKIN_TOPICS,
			Narrative.MARIE_DIALOGUE3_INTRO, Narrative.MARIE_DIALOGUE3_TOPICS,
			Narrative.MARIE_FINAL, Narrative.MARIE_VICTORY, Narrative.MARIE_DEFEAT,
			Narrative.DEE_DIALOGUE, Narrative.DEE_CHECKIN_INTRO, Narrative.DEE_CHECKIN_TOPICS,
			Narrative.DEE_DIALOGUE3_INTRO, Narrative.DEE_DIALOGUE3_TOPICS, Narrative.DEE_FINAL,
			Narrative.VICTORY_LINES, Narrative.VICTORY_CHOICES, Narrative.VICTORY_RESPONSES,
			GameData.NAMES, GameData.SHOP_ITEMS, GameData.TIER_NAMES, GameData.PATRON_SHOP_NAMES]:
		_walk(src)
	print("<<<JSON>>>")
	print(JSON.stringify(found, "  "))
	print("<<<END>>>")
	quit()
