class_name RiderLook
## The rider's look, saved in the active profile's look.json: {head, glasses, jersey, pattern, shorts, shoes, skin,
## bike, bike_color}. Ids come from data/rider_items.json and the bike catalogue; an unknown id falls back to that
## field's default (the first item, or the generic bike) without touching the other fields.

const ITEMS_PATH := "res://data/rider_items.json"
const FIELDS := ["head", "glasses", "jersey", "pattern", "shorts", "shoes", "skin", "bike_color"]

## Re-pointed at the active profile's folder by RiderProfile.use_profile.
static var path := "user://look.json"
static var _items := {}


static func items() -> Dictionary:
	if _items.is_empty():
		_items = JsonFile.read(ITEMS_PATH)
	return _items


static func defaults() -> Dictionary:
	var look := {"bike": BikeCatalog.GENERIC}
	for field in FIELDS:
		look[field] = items()[field][0].id
	return look


## The item of a field with that id, or {} when there is none.
static func item(field: String, id: String) -> Dictionary:
	for entry in items().get(field, []):
		if entry.id == id:
			return entry
	return {}


## The saved look, each unknown or missing field replaced by its default.
static func load_look() -> Dictionary:
	var look := defaults()
	var stored = JsonFile.read(path)
	if not stored is Dictionary:
		return look
	for field in FIELDS:
		if stored.get(field) is String and not item(field, stored[field]).is_empty():
			look[field] = stored[field]
	if stored.get("bike") is String and BikeCatalog.has(stored.bike):
		look.bike = stored.bike
	return look


static func save(look: Dictionary) -> void:
	var err := JsonFile.write(path, look)
	if err != OK:
		push_error("Cannot save the rider's look: %s" % error_string(err))


## Whether the rider has an item: items with an "unlock" ("level:5", "month:03") are earned through Progress.
static func unlocked(entry: Dictionary, progress: Dictionary) -> bool:
	var unlock: String = entry.get("unlock", "")
	if unlock.begins_with("level:"):
		return progress.level >= unlock.trim_prefix("level:").to_int()
	if unlock.begins_with("month:"):
		return progress.jerseys.has(unlock.trim_prefix("month:").to_int())
	return true


## The look as it shows: an item the rider hasn't unlocked (or no longer has) shows as that field's default.
## The saved look keeps it, so earning it again brings it back.
static func worn(look: Dictionary, progress: Dictionary) -> Dictionary:
	var shown := look.duplicate()
	for field in FIELDS:
		if not unlocked(item(field, look[field]), progress):
			shown[field] = items()[field][0].id
	return shown


## Dresses a rider rig: bike, colours, head item and glasses. The frame colour only applies to the generic bike.
## progress: what is unlocked; the active profile's (Progress.current()) when not given.
static func apply(look: Dictionary, rig: RiderRig, progress: Variant = null) -> void:
	look = worn(look, progress if progress != null else Progress.current())
	rig.set_bike(look.bike)
	rig.set_color("jersey", Color(item("jersey", look.jersey).color), look.pattern)
	for field in ["shorts", "shoes", "skin"]:
		rig.set_color(field, Color(item(field, look[field]).color))
	if rig.bike_id == BikeCatalog.GENERIC:
		rig.set_color("frame", Color(item("bike_color", look.bike_color).color))
	rig.wear("head", item("head", look.head).model)
	rig.wear("glasses", item("glasses", look.glasses).model)
