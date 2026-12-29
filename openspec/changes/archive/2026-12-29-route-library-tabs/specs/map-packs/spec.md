# Spec Delta

## MODIFIED Requirements

### Requirement: Pack import
The user SHALL be able to import a `.ridepack` file from the routes screen. The pack SHALL be copied into the app's own storage and listed with its name in the My routes tab, under the rider's routes. It SHALL be usable at once, with no restart. On web, pack import SHALL not be offered.

#### Scenario: Importing a pack
- **WHEN** the user imports a valid pack for Haute-Savoie
- **THEN** the routes screen opens My routes, which lists the pack, and the preview of a route inside Haute-Savoie shows it on the pack's map

### Requirement: Pack credits
While at least one pack is installed, the credits screen SHALL show each pack's credits from its manifest, which include "© OpenStreetMap contributors" and the Copernicus credit.

#### Scenario: Credits shown
- **WHEN** a pack is installed and the user opens the credits screen
- **THEN** the OpenStreetMap and Copernicus credits of that pack are shown

### Requirement: Pack deletion
The user SHALL be able to delete an imported pack after confirmation. Routes it covered SHALL go back to procedural terrain, and a GPX that took its elevation from it SHALL go back to flat, the next time it loads.

#### Scenario: Deleting a pack
- **WHEN** the user deletes the only pack covering a route and confirms
- **THEN** the pack leaves the list, and the route's preview shows its shape without the pack's map
