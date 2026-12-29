# Tasks

## 1. Favourites and tabs in the library

- [x] 1.1 In `scripts/route_library.gd`, add `favorites_path`, `set_favorite`, the `favorite` flag in `list()`, `TABS` and `in_tab` (favourites first), and make `delete` drop the favourite (design.md, decisions 2 and 3). Verify with new tests in `tests/test_routes.gd`: a star survives a re-read, tabs hold the right routes, favourites come first with the rest in order, a deleted route leaves the favourites, and a missing or broken file means none.
- [x] 1.2 In `scripts/rider_profile.gd`, add `route_favorites.json` to `PROFILE_FILES` and re-point `RouteLibrary.favorites_path` in `use_profile`. In `tests/test_profile.gd`, make `_with_profiles` restore the path, and verify that two profiles have separate route favourites and that deleting a profile removes its file.

## 2. Shared layout and row

- [x] 2.1 Capture the workouts screen at 1280×720 and 593×356 with the `menu-screenshots` skill, as the reference for 2.2.
- [x] 2.2 Move the split layout, the row and the focus keeping from `scenes/workouts_screen.gd` into `scenes/ui.gd` as `UI.split`, `UI.library_row`, `UI.kept_row` and `UI.refocus_row` (design.md, decision 1), and use them in the workouts screen. Verify that new captures match those of 2.1, and that starring a workout with the keyboard keeps the focus on its star.

## 3. Routes screen

- [x] 3.1 Rebuild `scenes/routes_screen.gd` with the tabs and their counts, the list with stars, the empty texts, and map packs under My routes (design.md, decisions 4 and 5). Verify in `tests/ui_check.gd`, with the import folder and favourites in the test folder: the counts, a star raising the Favourites count, and focus staying on the star.
- [x] 3.2 Add the preview with "Edit" and "Delete", and make "Ride" the only way to start. Verify in `tests/ui_check.gd`: selecting a route fills the preview, pressing it again starts nothing, and a route with a missing file disables "Ride" and can still be deleted.
- [x] 3.3 After a GPX import, open My routes on the new route. After a pack import, open My routes. Coming back from the route editor, open My routes on the edited route. Verify in `tests/ui_check.gd` by calling the import handlers and by setting `open_id`.
- [x] 3.4 Add the new strings to `assets/i18n/strings.csv` in all 6 translations, using "parcours" in French and "percurso" in Portuguese. Remove strings no longer used, and add `RouteLibrary.TABS` to the word lists in `tests/test_language.gd`. Run `godot --headless --import` and verify that the language tests pass.
- [x] 3.5 Follow-up from the user: drop the real terrain icon from the rows, and add the altitude scale to the preview's profile (design.md, decisions 4 and 5). Verify with a scale test in `tests/test_routes.gd` and a capture.
- [x] 3.6 Follow-up from the user: move the map credits from the routes screen to `scenes/credits.gd`, bundled routes included (design.md, decision 6). Verify in `tests/ui_check.gd` that they are only on the credits screen.
- [x] 3.7 Follow-up from the user: show the route on the map pack's relief, main roads and towns in the preview, with no map on the rows, and make the preview fit without scrolling (design.md, decisions 4 and 6). Verify in `tests/ui_check.gd` with the test pack, and with captures at 1280×720 and 900×560.
- [x] 3.8 Follow-up from the user: distances under the elevation profile, a finer route line on the preview map, and no icons on rows nor origin line in the preview (design.md, decisions 4 to 6). Verify with `tests/test_routes.gd` and captures.

## 4. Documentation

- [x] 4.1 In `README.md`, say that routes have favourites and a preview. Retake the routes screenshot if the README shows one. Verify that the text matches the screen.
- [x] 4.2 In `~/roulibrr-webstie`, update the Routes section of `content/docs.md` and its `routes` screenshot with its numbered boxes. Verify with the Hugo build check from `.claude/rules/docs-and-website.md`.
- [x] 4.3 Update the routes board of the "Trainer Ride HUD" design canvas with the `design-canvas-sync` skill, after checking that the live board has no hand edits. Verify that the board matches the new capture.

## 5. Integration check

- [x] 5.1 Run `just test` and confirm 0 failures.
- [x] 5.2 Capture the routes screen with `menu-screenshots` at 1280×720, 800×480 and 593×356, in English and French: Library, My routes with an imported route and a map pack, and an empty Favourites. Confirm that no LAYOUT problem is printed and that "Ride" is visible in each.

## Workflow follow-up

- Archive the change after review (`/openspec-archive-change route-library-tabs`).
