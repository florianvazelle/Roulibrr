# Tasks

## 1. Matching

- [x] 1.1 Add `scripts/place_search.gd` as in design.md. Unit-test accents, hyphens, "st", typos, ranking, empty query and no match in `tests/test_ride_packs.gd`
- [x] 1.2 Measure opening and typing on the France pack against the old sort

## 2. Editor

- [x] 2.1 In `scenes/route_draw_map.gd`, use the sorted places and the index, and add showing a picked place, named at any zoom
- [x] 2.2 In `scenes/route_editor.gd`, add the field and the list, with Enter, Esc, Down and the tap that closes the list. Test type, pick, map centred and no point added in `tests/ui_check.gd`
- [x] 2.3 Add the new texts to `assets/i18n/strings.csv` in 6 languages. Verify with the language tests

## 3. Checks

- [x] 3.1 Capture the editor with the list open, no match, and a picked village, at 1280×720 and 593×356, in English and French. Verify no layout problem, with Save and Ride visible
