# Tasks

Run every `godot` command with `XDG_DATA_HOME` set to a scratch folder.

## 1. Data core

- [x] 1.1 Add `sprints.json` to `PROFILE_FILES` in `scripts/rider_profile.gd` and call `Backup.recover(root)` first in `_ready()`. Test in `test_profile.gd` that deleting a rider removes their sprint bests. Verify with `tests/run_tests.gd`
- [x] 1.2 Add `build` and `check` in `scripts/backup.gd` as in design.md. In `tests/test_backup.gd` (found by the runner by its name), test two riders and a route in and out, an unreadable ride left out and counted, no packs or `current.jsonl`, and refusals: not a zip, no manifest, newer format, `../` and unknown names, broken JSON, a bad, duplicate or sixth rider. Verify with `tests/run_tests.gd`
- [x] 1.3 Add `restore` and `recover`. Test a full round trip onto other data, and recovery from an interruption in each phase of design.md, including during the recovery itself. Verify with `tests/run_tests.gd`
- [x] 1.4 Add `delete_history` and `delete_all`. Test that other riders and the unfinished ride survive the first, and that nothing survives the second. Verify with `tests/run_tests.gd`
- [x] 1.5 Add the auto backup functions. Test off, on, the same day twice, a missing folder, the recorded result, and no backup in a demo. Verify with `tests/run_tests.gd`

## 2. Screen

- [x] 2.1 Add `FilePicker.open_folder` and the `data_help` scene with its five sections, texts and links as in design.md; auto backup hidden when not supported. Verify with captures at 1280×720 and 800×480 in English and French, with no layout problems printed
- [x] 2.2 Replace Home's two buttons with Data & Help, and send Credits' Back to `data_help`. Verify in `ui_check.gd`
- [x] 2.3 Wire back up, import, auto backup and both deletions, with their confirmations, notifications and what opens next. Verify in `ui_check.gd`: cancel changes nothing, delete history empties only the active rider, delete all opens the tour, a bad file shows the message
- [x] 2.4 Call `Backup.auto_run(Profile)` after a saved ride in `ride_report.gd` and a recovered one in `main_menu.gd`. Verify in `ui_check.gd` that a saved ride writes a file and that a failure keeps the ride
- [x] 2.5 Add every new string of design.md, the core's messages included, to `assets/i18n/strings.csv` in all 7 languages, with the app's own words. Verify with the language tests
- [x] 2.6 Point the shared paths into the test folder in `tests/rider_defaults.gd`, and add the new screen to the checks that open every screen. Verify with `just test`
- [ ] 2.7 Manual, needs an Android phone: pick a folder, save a ride, restart the app, save another; both days' files import on another device. Can't be done on the development machine

## 3. Documentation

- [x] 3.1 Add the change to `CHANGELOG.md` under an unreleased heading. Verify every item of the proposal is there
- [x] 3.2 Capture Home at 1280×720 in English and replace `docs/screenshots/home.jpg` here and `static/img/home.jpg` in `../roulibrr-webstie`. Verify by opening both
- [x] 3.3 In `../roulibrr-webstie/content/docs.md`, redo the Home corner's boxes and list, and extend "Your data" with backup, import, auto backup, deletion and what a backup leaves out. Verify that `hugo --gc --minify --panicOnWarning -d <scratchpad>/site` passes
- [x] 3.4 Update the Home corner and add the screen in `.claude/skills/design-canvas-sync/scripts/gen.py`. Verify it generates without errors. Update the canvas only if the user asks
- [x] 3.5 Tell the user that "Backup and restore" in their untracked `TODO.md` is done; don't edit the file. Verify it is in the final report
