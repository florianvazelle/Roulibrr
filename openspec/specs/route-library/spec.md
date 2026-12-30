# route-library Specification

## Purpose

Provides the real-world routes riders can ride, bundled with the app or imported from GPX files, processed into distance, elevation, grade and coordinates without any network access.

## Requirements

### Requirement: Bundled routes
The system SHALL ship at least 3 routes made from OpenStreetMap data with elevation: a flat or lightly rolling loop, a rolling route and a famous climb. The credits screen SHALL credit OpenStreetMap contributors (ODbL) for them.

#### Scenario: Library on first launch
- **WHEN** the user opens the routes screen for the first time
- **THEN** at least 3 routes are listed, each with its distance and total climbing

#### Scenario: Credit
- **WHEN** the user opens the credits screen, with or without a map pack installed
- **THEN** the OpenStreetMap credit of the bundled routes is shown

### Requirement: GPX import
The system SHALL import a route from a local GPX file (track or route points), keep it on the device and list it in My routes, which opens with the new route selected. Imported routes SHALL be deletable after confirmation. A file with fewer than 2 points SHALL be refused with a message.

#### Scenario: Import keeps the route
- **WHEN** the user imports a GPX file and restarts the app
- **THEN** the route is still listed with its name, distance and climbing

#### Scenario: Import shows the route
- **WHEN** the user imports a GPX file from the Library tab
- **THEN** My routes opens with the new route selected and previewed

#### Scenario: Not a usable GPX
- **WHEN** the user imports a file with no track or route points
- **THEN** the import is refused with a message and nothing is added

### Requirement: Missing elevation
A GPX file whose points have no elevation SHALL take its elevation from an installed map pack covering it, each time the route loads. With no covering pack, it SHALL be a flat route with a "no elevation data" warning. Points missing elevation among points that have it SHALL take the elevation of the nearest point that has one.

#### Scenario: GPX without elevation
- **WHEN** the user imports a GPX file with no elevation values, and no pack covers it
- **THEN** the route is listed with 0 m climbing and a "no elevation data" warning

#### Scenario: GPX without elevation inside a pack
- **WHEN** the user imports a GPX file with no elevation values, and an installed pack covers it
- **THEN** the route is listed with the climbing of the real terrain, the import message says its elevation comes from the map pack, and there is no "no elevation data" warning

#### Scenario: Pack installed after the import
- **WHEN** a GPX without elevation was imported flat, and a pack covering it is installed later
- **THEN** the next time the route loads, it has real elevation

### Requirement: Route processing
The system SHALL resample a route every 10 m along its length, smooth the elevation, compute the grade between samples clamped to -25..+25 %, and compute total distance and total climbing from the smoothed elevation.

#### Scenario: Steady climb
- **WHEN** a route climbs 100 m in a straight line over 1 km
- **THEN** its distance is 1 km, its climbing is 100 m, and the grade along it is 10 %

### Requirement: Drawn routes
Routes drawn in the route editor SHALL be kept on the device and listed in My routes with the imported routes, with their distance and climbing. They SHALL be deletable after confirmation and editable again with their points. Their elevation SHALL come from the installed pack each time they load. With no covering pack, they SHALL ride flat with the "no elevation data" warning.

#### Scenario: Drawn route kept
- **WHEN** the rider saves a drawn route and restarts the app
- **THEN** the route is listed in My routes with its name, distance and climbing, and can be edited

#### Scenario: Pack deleted
- **WHEN** the pack under a drawn route is deleted
- **THEN** the route is still listed and rides flat with the "no elevation data" warning, and it can't be edited until a pack with roads is installed again

### Requirement: Route tabs with counts
The routes screen SHALL show three tabs: Favourites (every favourited route), My routes (imported and drawn routes) and Library (the bundled routes). Each tab SHALL show how many routes it holds. The screen SHALL open on Library, or on My routes with the route selected when the rider comes back from editing one.

#### Scenario: Counts
- **GIVEN** 1 favourite, 1 imported route, 1 drawn route and 14 bundled routes
- **WHEN** the rider opens the routes screen
- **THEN** the tabs read "Favourites 1", "My routes 2" and "Library 14", and Library is open with its first route selected

#### Scenario: Back from the route editor
- **WHEN** the rider saves a drawn route in the route editor
- **THEN** the routes screen opens on My routes with that route selected

#### Scenario: Empty tabs
- **WHEN** the rider opens Favourites with nothing starred, or My routes with nothing imported or drawn
- **THEN** the list says how routes get there

#### Scenario: Small window
- **WHEN** the screen is shown at 593×356
- **THEN** the tabs are a dropdown with the same counts, and nothing overflows the window

### Requirement: Route search, filters and sorting
The routes screen SHALL filter the open tab by name search, distance range and climbing range, and sort it by shortest, longest or most climbing. The search SHALL ignore case, accents and punctuation. Distance ranges SHALL be in the rider's unit. The number of matching routes and a "Reset filters" action SHALL be shown, and the tabs' counts SHALL ignore the filters. Map packs SHALL stay listed in My routes whatever the filters.

#### Scenario: Search without accents
- **WHEN** the rider types "bedoin" in the Library tab
- **THEN** only "Mont Ventoux from Bédoin" is listed, the count says "1 route", and the tab still reads "Library 14"

#### Scenario: Nothing matches
- **WHEN** no route of the tab matches the filters
- **THEN** the list says so, and the route already previewed stays open

#### Scenario: Import with filters set
- **WHEN** the rider imports a GPX file while filters are set
- **THEN** the filters are reset, so the new route is listed and selected

### Requirement: Favourite routes
Every route row SHALL have a star that marks the route as a favourite. Favourites SHALL be kept on the device after a restart and SHALL be listed first in each tab in the default order. Deleting a route SHALL remove it from the favourites.

#### Scenario: Favourite from the library
- **WHEN** the rider stars Mont Ventoux in the Library tab
- **THEN** the Favourites count goes up by one, and Mont Ventoux is in the Favourites tab and first in Library, also after a restart

#### Scenario: Unstar in the Favourites tab
- **WHEN** the rider unstars a route in the Favourites tab
- **THEN** it leaves that tab, and its preview stays open

#### Scenario: Deleted favourite
- **WHEN** the rider deletes a favourited imported route and confirms
- **THEN** it is no longer listed in any tab, and the Favourites count goes down by one

### Requirement: Route preview
Selecting a route SHALL show its preview to the right of the list, or under the list in small windows: name, distance, climbing, map, and elevation profile with climb categories and altitude and distance scales. Selecting SHALL not start the ride: only "Ride", which stays visible, SHALL. The preview SHALL offer "Delete" for imported and drawn routes.

#### Scenario: Select a route
- **WHEN** the rider selects Alpe d'Huez
- **THEN** the preview shows its distance, climbing, map and elevation profile with an HC climb, altitudes in metres beside it and kilometres (or miles) below it, and "Ride" starts it

#### Scenario: Press the selected route again
- **WHEN** the rider presses the row that is already selected
- **THEN** the route stays selected and no ride starts

#### Scenario: Route without elevation
- **WHEN** the rider selects a route with no elevation data
- **THEN** the preview says "No elevation data: ridden flat", with no elevation profile

#### Scenario: Route on a map pack
- **GIVEN** a map pack with roads covers the route's start
- **WHEN** the rider selects the route
- **THEN** the preview map shows the whole route on the pack's relief, with main roads and the bigger cities and towns named, and without a pack there it shows the route's shape alone

#### Scenario: No scrolling
- **WHEN** a route is previewed beside the list, in any window from 900×560 up
- **THEN** the whole preview is visible without a scroll bar

#### Scenario: Unreadable route
- **WHEN** the rider selects an imported route whose file is missing or damaged
- **THEN** the preview says the route can't be read, "Ride" is disabled, and "Delete" still works
