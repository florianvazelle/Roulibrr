# Proposal

## Why

The routes and workouts screens do the same job, picking something to ride, but work differently. Workouts have tabs, favourites and a detail panel. Routes are one flat list that mixes bundled routes, the rider's own and map packs, and a rider can't see a route's shape or climbs before starting it.

## What Changes

- The routes screen gets the layout of the workouts screen: the list on the left, a preview of the selected route on the right. In small windows the preview sits under the list.
- Three tabs with counts, opening on Library:
  - **Favourites**: every starred route.
  - **My routes**: imported and drawn routes, then the installed map packs.
  - **Library**: the bundled routes.
- The icons leave the rows: a row is the name, distance, climbing and star.
- A **favourite star** on every route row. Favourites belong to the active rider profile, as workout favourites do. They come first in each tab.
- The **preview** shows the route's name, distance, climbing, map and elevation profile with climb categories and altitude and distance scales. Where a map pack covers the route, the map shows it on the pack's relief, main roads and towns. In the side-by-side layout the preview fits without scrolling. "Edit" and "Delete" move there from the row.
- After a GPX import, My routes opens with the new route selected. After a map pack import, My routes opens so the pack is in view.
- Pressing the selected row again no longer starts the ride. As on the workouts screen, only the "Ride" button does.
- Map credits leave the routes screen. The credits screen shows them all, now including the bundled routes' credit, which it lacked.
- The list-and-panel layout and the list row become shared code, so the two screens stay the same.
- Not in scope:
  - search, filters and sorting for routes;
  - a map or chart on route rows;
  - zooming or panning the preview map;
  - renaming imported routes;
  - any visible change to the workouts screen.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `route-library`: moves the bundled routes' credit to the credits screen, and adds tabs with counts, favourites and the route preview. Imported and drawn routes are listed in My routes.
- `map-packs`: imported packs are listed in the My routes tab, and pack credits show only on the credits screen.
- `rider-profile`: route favourites belong to each profile, while the routes themselves stay shared.

## Impact

- `scenes/routes_screen.gd`: rebuilt around tabs, list and preview.
- `scenes/workouts_screen.gd` and `scenes/ui.gd`: the split layout and the row move from the workouts screen into `UI`.
- `scenes/route_draw_map.gd` and `scripts/route_draft.gd`: the route editor's map can show a finished route, read-only.
- `scenes/elevation_profile.gd`: optional altitude and distance scales, used by the preview only.
- `scenes/credits.gd`: the bundled routes' credit.
- `scripts/route_library.gd`: tabs, favourites, and their cleanup when a route is deleted.
- `scripts/rider_profile.gd`: one more per-profile file, `route_favorites.json`. Existing installs need no migration.
- `assets/i18n/strings.csv`: new strings in every language.
- Tests: `test_routes.gd`, `test_profile.gd`, `test_language.gd` and `ui_check.gd`.
- Docs: `README.md`, the Routes section of the user guide in the website repo, and the routes board of the design canvas.
