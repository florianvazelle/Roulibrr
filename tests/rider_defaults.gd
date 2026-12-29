class_name RiderDefaults
## Gives a scripted run a new rider with nothing saved, in a test folder: results must not depend on what is saved on
## this computer (gears, FPS counter, an unfinished ride...), nor change it.

const DIR := "user://tests/new_rider"


static func use(root: Node) -> void:
	var profile := root.get_node("Profile")
	profile._remove_tree(DIR)
	DirAccess.make_dir_recursive_absolute(DIR)
	profile.root = DIR
	profile.load_profiles()
	profile.use_profile(profile.active_id)  # points every per-profile file there
	profile.toured = true
	var graphics := root.get_node("Graphics")
	graphics.settings_path = DIR.path_join("graphics.json")
	graphics.load_settings()
	TranslationServer.set_locale("en")
