# Proposal

## Why

Finding a start town on the route editor's map means zooming and panning until its name shows, and villages are never named. Typing the name is faster.

## What Changes

- The route editor gets a "Find a place" field. As the rider types, up to 8 places of the installed map pack are listed over the map, tolerating missing accents, hyphens and apostrophes, "st" for "saint", and a typo.
- Picking a place moves the map there at about 10 km wide and names it, even when it is a village. No route point is added.
- The search is offline, on the place list already in the pack.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `route-editor`: adds place search; the offline map names the picked place even if it is a village.

## Impact

- New `scripts/place_search.gd` (sorting, index, matching). `scenes/route_draw_map.gd` keeps the index and shows the picked place. `scenes/route_editor.gd` gets the field and the list.
- `assets/i18n/strings.csv`: new texts in 6 languages.
- `scenes/ui.gd`: Enter submits a text field the rider clicked into, instead of only showing its focus.
- Tests: `tests/test_ride_packs.gd`, `tests/ui_check.gd`. No pack format change, no dependency.
