# Tasks

## 1. Status rules

- [x] 1.1 Add `slot_status(kind)` to `scripts/trainer_service.gd` as in design.md. Unit-test connected, connecting during the search, missing once the search ends, disconnected after a drop, never used, and the simulated trainer. Verify with `just test`
- [x] 1.2 Add `ftp_unchecked()` to `scripts/rider_profile.gd` and use it in `ftp_nudge_due()`. Unit-test a set FTP, the default FTP, and the default after 3 answers. Verify with `just test`

## 2. Checklist card

- [x] 2.1 Add the 4 new strings to `assets/i18n/strings.csv` in all 7 languages, using the app's own words. Verify with the language tests in `just test`
- [x] 2.2 In `scenes/main_menu.gd`, replace `_corner_top`, `_who`, `_device_row` and the pill's variables with the card: title, devices button (to `devices_screen`) with one row per device and the cassette on the trainer's row, and rider button (to `profile_screen`) with the tile, FTP, weight and W/kg. Set tooltips and accessible names. In `tests/ui_check.gd`, update `_rider_button`, `_home_pill` and the power meter check, and test the title for each scenario of "Ready title". Verify with `just test`
- [x] 2.3 Rebuild the title and rows on `devices_changed` and `found_changed`, once per frame. Test in `ui_check.gd` that a trainer connecting while Home is open updates both and that the devices button keeps the focus. Verify with `just test`
- [x] 2.4 In `_fit()`, size the card for small windows and move the menu left below 1060 px. Test with `LayoutCheck` in `ui_check.gd` at 593×356, 900×560, 960×600, 1059×700, 1060×700 and 1280×720 that the card overlaps nothing, with one and with five devices, in English and French. The existing overlap of the bottom buttons with the menu is not part of this check. Verify with `just test`
- [x] 2.5 Capture Home with `PROBE=main` and the `menu-screenshots` script at 1280×720, 960×600 and 800×480, in English and French, ready and with things to check. Verify against option E on the canvas

## 3. Documentation

- [x] 3.1 Add lines to `CHANGELOG.md` under an unreleased heading: the card, and the rider tile's new destination. Verify both are there
- [x] 3.2 Capture Home at 1280×720 in English with a connected trainer (the probe's `fake_trainer.gd`) and replace `docs/screenshots/home.jpg` here and `static/img/home.jpg` in `../roulibrr-webstie`. Verify by opening both
- [x] 3.3 In `../roulibrr-webstie/content/docs.md`, redo the Home shot's boxes and list (the card's title, devices and rider, plus the missing User guide button), explain what counts as a thing to check, and update "Connect them", "Set your FTP" and the "Who's riding?" intro. Verify the boxes drawn on the new shot, and that `hugo --gc --minify --panicOnWarning -d <scratchpad>/site` passes
- [x] 3.4 Update the Home corner in `.claude/skills/design-canvas-sync/scripts/gen.py`. Verify it generates without errors and that only Home's artboard changed. Update the canvas only if the user asks
