extends Control
## The guide and source code, support, the riders' data (backup, import, auto backup, deletion), and the way to Credits.

const REPO := "https://github.com/florianvazelle/Roulibrr"
## Links that open in the browser: [text, shown address, url, icon].
const ABOUT := [["User guide", "roulibrr.com/docs", "https://roulibrr.com/docs/", "help"],
	["Source code", "florianvazelle/Roulibrr", REPO, "info"]]
const SUPPORT := [["Report an issue", "", REPO + "/issues/new?labels=bug", "alert"],
	["Suggest a feature", "", REPO + "/issues/new?labels=enhancement", "bolt"]]

var _folder: Label
var _last: Label
var _auto_error: Label
var _choose: Button
var _turn_off: Button


func _ready() -> void:
	var box := UI.screen(self, "Data & Help")
	var list := UI.scroll(box, 20)
	var sides := UI.columns(list, 2)
	UI.section(sides[0], "About")
	for link in ABOUT:
		_link(sides[0], link)
	UI.section(sides[0], "Support")
	for link in SUPPORT:
		_link(sides[0], link)
	UI.section(sides[0], "Credits")
	UI.list_row(sides[0], "Credits", "", UI.go.bind(get_tree(), "credits"), false, "list")
	_data(sides[1])
	UI.footer(box, UI.go.bind(get_tree(), "main_menu"))


func _link(parent: Control, link: Array) -> void:
	UI.list_row(parent, link[0], link[1], OS.shell_open.bind(link[2]), false, link[3]).tooltip_text = link[2]


func _note(parent: Control, text: String, variation := "MutedLabel") -> Label:
	var node := UI.label(parent, text, variation)
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return node


## Buttons on one line, wrapped in small windows and long languages.
func _flow(parent: Control) -> HFlowContainer:
	var node := HFlowContainer.new()
	node.add_theme_constant_override("h_separation", 10)
	node.add_theme_constant_override("v_separation", 10)
	parent.add_child(node)
	return node


func _data(card: Control) -> void:
	UI.section(card, "Data")
	_note(card, "Every rider, ride, workout and route in one file. Map packs are not included.")
	var copies := _flow(card)
	if ActivityExport.is_supported():
		UI.button(copies, "Back up", _back_up)
	UI.button(copies, "Import a backup", func(): FilePicker.open_bytes(self, ["zip"], _on_backup), "import")
	if Backup.auto_supported():
		card.add_child(HSeparator.new())
		UI.label(card, "Auto backup")
		_note(card, "Saves a backup to a folder after each ride and keeps the last 7 days you rode.")
		_folder = _note(card, "", "")
		_folder.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
		_folder.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY  # a path has no spaces to wrap at
		_last = _note(card, "")
		_auto_error = UI.error_label(card)
		var buttons := _flow(card)
		_choose = UI.button(buttons, "Choose folder", func(): FilePicker.open_folder(self, _set_folder))
		_turn_off = UI.button(buttons, "Turn off", func():
			_choose.grab_focus(UI.pointing)  # Turn off is about to hide
			_set_folder(""))
		_show_auto()
	card.add_child(HSeparator.new())
	var danger := _flow(card)
	UI.button(danger, "Delete history", _delete_history, "trash").theme_type_variation = "DangerButton"
	UI.button(danger, "Delete all data", _delete_all, "trash").theme_type_variation = "DangerButton"


func _show_auto() -> void:
	var auto := Backup.auto_settings()
	var folder: String = auto.folder
	_folder.text = folder.get_slice("/tree/", 1).uri_decode() if folder.begins_with("content://") else folder
	_last.text = tr("Last backup: %s") % HudFormat.date_line(int(auto.last)) if auto.last else tr("No backup yet")
	_auto_error.text = auto.error
	_folder.visible = folder != ""
	_last.visible = folder != ""
	_auto_error.visible = auto.error != ""
	_turn_off.visible = folder != ""


## Picking a folder writes a first backup, so one that can't be written to shows at once. "" turns auto backup off.
func _set_folder(folder: String) -> void:
	Backup.set_auto_folder(folder)
	Notify.say(Backup.auto_run(Profile), "error")
	_show_auto()


func _back_up() -> void:
	var made := Backup.build(Profile)
	Notify.say(made.message, "warn" if made.ok else "error")
	if made.ok:
		ActivityExport.deliver_bytes(made.bytes, made.name, "application/zip", "*.zip ; ZIP", self,
			func(text): Notify.say(text, "info", 8.0))


func _on_backup(file_name: String, bytes: PackedByteArray) -> void:
	var checked := Backup.check(bytes, file_name)
	if not checked.ok:
		Notify.say(checked.message, "error")
		return
	UI.confirm(self, tr("This backup has %d riders, %d rides and %d routes. It replaces all riders, rides, workouts and routes on this device, and any unfinished ride.")
			% [checked.riders, checked.rides, checked.routes], "Replace my data", func():
		var error := Backup.restore(Profile, checked)
		if error:
			Notify.say(error, "error")
			return
		Notify.say(tr("Backup imported."), "ok")
		UI.go(get_tree(), "main_menu"))


func _delete_history() -> void:
	UI.confirm(self, tr("Delete all %d rides and best times of %s? This can't be undone.") % [RideHistory.list().size(), Profile.active_name()],
			"Delete history", func():
		var error := Backup.delete_history(Profile)
		Notify.say(error if error else tr("History deleted."), "error" if error else "ok"))


func _delete_all() -> void:
	UI.confirm(self, "Delete every rider, ride, workout, route, map pack and setting on this device? This can't be undone. Make a backup first if you may want them back.",
			"Delete all data", func():
		Notify.say(Backup.delete_all(Profile), "error")
		FirstRunTour.step = "account"  # as on a first launch
		UI.go(get_tree(), "profile_picker"))
