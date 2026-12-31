# Design

## Context

- A rider's files are `RiderProfile.PROFILE_FILES` in `profile.profile_dir(id)`: the root for the first profile, `profiles/<id>/` for the others. `profiles.json` lists them. Routes (`RouteLibrary.import_dir`), packs (`RidePacks.dir`), devices and graphics are shared.
- `-s` test scripts can't name autoloads, so `Backup` takes the `Profile` node and finds `Trainer` and `Graphics` from it, as `use_profile()` does. Trainer and Graphics may be missing in unit tests.
- Two agents build the two sides in parallel: the API below is the contract.

## Decisions

### API: `scripts/backup.gd`

```gdscript
class_name Backup
## One .zip with every rider's data and the imported routes: made, checked, put back; and deleting data.

const FORMAT := 1
static var settings_path := "user://auto_backup.json"  # per device: {folder, last, error}

## {ok: bool, message: String, bytes: PackedByteArray, name: String}. message: the failure, or how many files were
## left out (ok is true), or "". name: roulibrr-backup-YYYY-MM-DD-HHMM.zip.
static func build(profile: Node) -> Dictionary

## Changes nothing. {ok, message, riders: int, rides: int, routes: int, files: {entry name: PackedByteArray}}.
static func check(bytes: PackedByteArray, file_name: String) -> Dictionary

## Puts a checked backup in place and activates its rider. "" when done, else the message (old data is back).
static func restore(profile: Node, checked: Dictionary) -> String

## Undoes an import the app closed in the middle of; does nothing otherwise. Called by RiderProfile._ready() first.
static func recover(root: String) -> void

## The active rider's rides and bests. "" when done, else the message.
static func delete_history(profile: Node) -> String

## Everything. "" when done, else the message. The caller then starts the tour.
static func delete_all(profile: Node) -> String

## False on the web.
static func auto_supported() -> bool

## {folder: String ("" is off), last: int (unix time of the last success, 0 for none), error: String ("" when the last one worked)}
static func auto_settings() -> Dictionary

## "" turns it off. Resets last and error, and on Android keeps (or gives back) the permission to the folder.
static func set_auto_folder(folder: String) -> void

## Writes today's file and records the result. "" when written, off or in a demo; else the message.
static func auto_run(profile: Node) -> String
```

Messages are returned translated (`TranslationServer.translate`). Exact English keys:

| Where | Text |
|---|---|
| build, partial | `%d files could not be read and are not in the backup.` |
| build, failure | `Could not make the backup: %s` (error string) |
| check, not a backup or damaged | `%s is not a usable backup.` (file name) |
| check, newer format | `%s needs a newer version of Roulibrr.` (already in `strings.csv`) |
| restore | `Could not import the backup: %s Your data is unchanged.` (error string) |
| delete_history | `Could not delete the history: %s` (error string) |
| delete_all | `Some data could not be deleted: %s` (error string) |
| auto_run | `Auto backup failed: %s` (error string or build message) |

`auto_run` still writes when `build` left files out, and returns `""`.

### Screen texts

The screen side owns these, and adds them and the messages above to `strings.csv`:

- Home button and title: `Data & Help`. Sections: `About`, `Support`, `Credits`, `Data`.
- Links: `User guide`, `Report an issue`, `Suggest a feature`, `Source code`.
- Data: `Back up`, `Import a backup`, `Auto backup`, `Choose folder`, `Turn off`, `Delete history`, `Delete all data`. Notes: `Every rider, ride, workout and route in one file. Map packs are not included.`, `Saves a backup to a folder after each ride and keeps the last 7 days you rode.`, `Last backup: %s`, `No backup yet`.
- Import confirmation: `This backup has %d riders, %d rides and %d routes. It replaces all riders, rides, workouts and routes on this device, and any unfinished ride.` with the button `Replace my data`. Done: `Backup imported.`
- Delete history confirmation: `Delete all %d rides and best times of %s? This can't be undone.` Done: `History deleted.`
- Delete all confirmation: `Delete every rider, ride, workout, route, map pack and setting on this device? This can't be undone. Make a backup first if you may want them back.`

### File format

A `.zip` that mirrors the root folder, so there is nothing to map: `manifest.json` (`{"app": "roulibrr", "format": 1, "version", "created"}`), `profiles.json`, each rider's files, and `routes/`. Rides go in without `rides/index.json` (`RideHistory` rebuilds it) and without `current.jsonl`. `routes/index.json` is kept: it holds the drawn routes' points. `build` leaves out files that don't parse, so its own backups always pass `check`.

### Check

Entry names must match an allow-list built from `PROFILE_FILES`: no other name is ever joined to a path. Rider files must belong to an id listed in `profiles.json`, which is `""` or matches `^p\d+x*$`, unique, 1 to `MAX_PROFILES`, with a name, and `active` among them. Every `.json` must parse to the type its reader expects; a ride must have `id` equal to its file name, `start`, `samples` and `summary`; every `routes/index.json` entry must have its `.gpx`. Known values inside a profile are validated on load, as today.

### Replacing the data

The swapped names are `profiles.json`, `PROFILE_FILES`, `profiles` and the routes folder.

1. Write the new files to `restore-new/`. Failure: delete it, nothing changed.
2. Move the current names to `restore-old/`, then write the marker `restore-old/moved`.
3. Move the new names in.
4. Commit: rename `restore-old` to `restore-done`, then delete it and `restore-new`.

`recover()` is the only rollback, used on failure and at startup. When `restore-old` exists: if the marker is there, remove the swapped names from the root, then the marker; then move everything in `restore-old` back. The marker goes before the moves back, so a second interruption never deletes data that is already back. It always deletes leftover `restore-new` and `restore-done`.

After it, `load_profiles()` and `use_profile(active_id)` reload everything; `RouteLibrary.selected`, `selected_id` and `_outlines` are cleared. Alternative rejected: writing over the files in place, which leaves a mix of both on failure.

### Auto backup

- File name `roulibrr-auto-backup-<1-7>.zip`, 1 for Monday. Fixed names need no listing or deleting, which `DirAccess` is reported not to do on Android folder URIs.
- Desktop: `folder.path_join(name)`. Android: the folder dialog gives a tree URI (`content://...`), and the file is `<tree uri>#<name>`. `set_auto_folder` calls `updatePersistableUriPermission(uri, persist)` on the `AndroidRuntime` singleton.
- Called after `RideHistory.save` succeeds in `ride_report.gd` (`_save`) and `main_menu.gd` (recovered ride), not inside `RideHistory`, whose callers include tests. A message returned goes to `Notify.say(..., "error")`.
- `FilePicker.open_folder(parent, on_folder)` is new. After picking, the screen calls `set_auto_folder` then `auto_run`, so a folder that can't be written shows at once.

### Deleting

- `delete_history` keeps `rides/current.jsonl`, removes the other ride files, `climbs.json` and `sprints.json`, and clears `Progress`.
- `delete_all` disconnects and forgets devices (else a connected one would be saved again), removes the swapped names, packs, `devices.json`, the graphics settings and `settings_path`, then reloads profiles and graphics. The screen sets `FirstRunTour.step = "account"` and opens `profile_picker`.

### Tests never touch the rider's data

Every path is overridable. `RiderDefaults.use()` also points the routes, packs, devices and auto backup paths into its folder. Run every test and capture with `XDG_DATA_HOME` set to a scratch folder.

## Risks / Trade-offs

- [The whole backup is in memory, and each auto backup zips every ride] → rides are about 100 KB each; noted as a `shortcut:` in the code.
- [Android folder access can't be tested here] → a manual task; a failure shows on the screen and never blocks saving the ride.
- [Auto backup in a synced folder leaves the device] → only if the rider picks such a folder.
- [Importing drops an unfinished ride] → the confirmation says so.
