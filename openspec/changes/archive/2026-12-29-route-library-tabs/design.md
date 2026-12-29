# Design

## Context

See proposal.md for the motivation. What shapes the approach:

- `scenes/workouts_screen.gd` already has the target layout: `UI.band_tabs` (a dropdown in small windows), a list beside a 470 px panel that stacks in small windows, a two-line row with a `StarButton`, and focus kept across list rebuilds. All of it is private to that screen.
- `scenes/routes_screen.gd` rebuilds one flat list with `UI.list_row`. Pressing the selected row rides it.
- `RouteLibrary.list()` returns summaries (`id, name, distance, ascent, has_elevation, bundled, start, real_terrain`, plus `drawn` for drawn routes). `load_route(id)` returns the full `Route`, with elevation filled from map packs.
- `RouteMap` and `ElevationProfile` draw a `Route` once their `route` is set. The route editor already uses `ElevationProfile` this way.
- Routes are shared by all profiles (`user://routes`). Workout favourites are per profile (`workouts.json`, re-pointed by `RiderProfile.use_profile`).

## Goals / Non-Goals

**Goals:**
- One implementation of the split layout and the row, used by both screens.
- Reuse the existing map, elevation, star, tab and metric components as they are.

**Non-Goals:**
- A generic library screen class. The two screens differ in filters, parameters and actions, and share only layout and rows.
- Changing how routes are stored, loaded or ridden.

## Decisions

1. **Move the shared parts of the workouts screen into `UI`.**
   - `UI.split(box, compact) -> {list, details, page_scroll}`: the list column, the panel column, and the single page scroll used in small windows (null otherwise). It includes the current `_scroll` helper.
   - `UI.library_row(parent, id, name, detail, selected, favorite, on_open, on_star) -> HBoxContainer`: the two-line row with its star and its left and right focus links. It returns the row's line, where the workouts screen adds its mini chart and the routes screen its icons, before the star.
   - `UI.kept_row(list)` and `UI.refocus_row(list, kept)`: find the focused row or star before a rebuild, then focus it again. Rows are matched by id instead of name, since two routes can share a name.
   - `UI.library_tabs`, `UI.show_tab` and `UI.tab_counts`: the tabs in the band, or a dropdown in small windows, with their counts.
   - The workouts screen switches to these and must look the same as before.
   - Alternative: copy the code into the routes screen. It is less work now, but the screens would drift apart again, which is what this change fixes.
2. **Favourites in their own per-profile file.** `route_favorites.json` is a JSON array of route ids.
   - `RouteLibrary.favorites_path` is re-pointed in `RiderProfile.use_profile`, and the file joins `PROFILE_FILES` so it is deleted with the profile.
   - `RouteLibrary.list()` adds `favorite` to each entry. `set_favorite(id, on)` writes the file. A missing or unreadable file means no favourites.
   - `RouteLibrary.delete(id)` also removes the id from the active profile's favourites. Other profiles may keep the id of a deleted route. That is harmless: counts and tabs come from `list()`, and ids are never reused.
   - Alternatives: `routes/index.json` is shared by all profiles and doesn't hold bundled routes. `workouts.json` belongs to another library.
3. **Tabs in `RouteLibrary`, like `WorkoutLibrary`.** `TABS := ["Favourites", "My routes", "Library"]` and `in_tab(list, tab)`, which also puts favourites first. It joins two filtered lists rather than sorting, because Godot's `sort_custom` is not stable.
4. **Routes screen.**
   - Page width 1200, as on the workouts screen. Tabs go in the band, or in a dropdown at the top of the list in small windows. "New route", "Import GPX" and "Import map pack" stay on their own line under the band: three buttons don't fit beside the title in a small window. The intro text is hidden there.
   - Row: name, then "distance · climbing". No icons: the tab says where a route comes from, and the preview shows the rest.
   - Preview, top to bottom: the name with "Edit" (drawn routes, when `RouteDraft.available()`) and "Delete" beside it, the no-elevation warning, Distance and Climbing as `UI.metric`, the map, and `ElevationProfile` when there is elevation. The map takes the height left, so the preview needs no scrolling beside the list.
   - `_open(entry)` loads the route once, for both the preview and "Ride". A null route gives the unreadable state: message, "Ride" disabled, "Delete" kept.
   - Changing tab keeps the preview, as on the workouts screen. Deleting the open route opens the first route of the tab, or empties the preview and disables "Ride".
   - Importing or deleting a map pack reopens the selected route, because its elevation and terrain may have changed.
   - Map packs stay in the same scroll, under the routes of My routes. The tab's count covers routes only.
5. **Scales.** `ElevationProfile.show_scale` (off by default, so the ride HUD and the route editor don't change) keeps 52 px on the left for round altitudes, at most 5, with a line across the graph for each, and 18 px below it for round distances, in km or miles as the profile says.
6. **Map in the preview.** Where the pack with roads covers the route's start, the preview uses the route editor's `RouteDrawMap` through `show_route()`: relief, big roads, cities and towns, with no input. The route is a finer line there than in the editor, so hairpins stay apart. Elsewhere it keeps `RouteMap`.
   - Loading France's big roads takes 0.6 s on the dev machine and the router only runs on the main thread. So the plain shape shows first and the roads load once the screen is up. They are then kept in a static var until a ride starts or a pack changes. Drawing another route takes about 4 ms.
   - Alternative: load only the route's 1° road tiles. They cost 0.2 to 0.6 s for each route picked.
7. **Credits.** `scenes/credits.gd` always shows a Maps section: the bundled routes' credit, then the packs'. The ODbL needs the credit to be somewhere users can find it, and Home links to that screen.
8. **Empty texts.** Favourites: "Star a route to keep it here." My routes: "Routes you import or draw are kept here.", which is also true on web, where drawing isn't offered.

## Risks / Trade-offs

- [The first map of a visit freezes the screen for about 0.6 s with the France pack, longer on a phone] → It happens after the screen is shown, once per visit until a ride. Building the router with godot-rust's `experimental-threads` would allow a background load.
- [Opening a route parses its GPX and may read map pack tiles] → Measured on the dev machine in a headless run: 15 to 55 ms, except the first load of Alpe d'Huez and Mont Ventoux, 230 to 300 ms, which drops to 15 ms once their map pack tiles are in memory. It happens when a row is pressed, not when focus moves over it, so there is no background loading for now. A slow phone could show a short pause.
- [Moving code out of the workouts screen could change it] → Capture it before and after at 1280×720 and 593×356 and compare. The existing checks cover the rest.
- [Riders used to pressing a route twice to ride it] → "Ride" is always visible in the footer.
- [The preview's map and elevation profile take height in small windows] → They scroll with the page, and pressing a row scrolls down to the preview, as on the workouts screen.
