# Spec Delta

## ADDED Requirements

### Requirement: Place search
The editor SHALL offer a field to find a city, town or village of the installed map pack by name, without network. While the rider types, it SHALL list up to 8 places over the map, and say "No places found" when none matches. Matching SHALL ignore case and accents, treat hyphens, apostrophes and spaces alike, read "st" and "ste" as "saint" and "sainte", and accept one typo in each word of 4 letters or more. Exact names SHALL come first, then names starting with the text, then names with it elsewhere, then typo matches; within each, larger places first. Each place other than a city SHALL show the nearest city and its distance.

#### Scenario: Accents and hyphens
- **WHEN** the rider types "saint etienne" or "st etienne"
- **THEN** the city of Saint-Étienne is listed first

#### Scenario: Typos
- **WHEN** the rider types "grenobel" or "anecy"
- **THEN** Grenoble or Annecy is listed first

#### Scenario: Same name
- **WHEN** the rider types "saint-denis"
- **THEN** the city comes first and each village of that name shows the nearest city and its distance

#### Scenario: No match
- **WHEN** the rider types "qwxzk"
- **THEN** the list says "No places found"

### Requirement: Going to a place
Picking a place SHALL centre the map on it, about 10 km wide with every road, and SHALL NOT add a point. Enter SHALL pick the first place, Down SHALL move into the list, and Esc SHALL close the list without leaving the editor. A tap on the list, or one on the map that closes it, SHALL NOT add a point. "Save" and "Ride" SHALL stay visible while the list is open.

#### Scenario: Pick a place
- **GIVEN** a route with one point
- **WHEN** the rider types "annecy" and presses Enter
- **THEN** the map is centred on Annecy with every road shown, and the route still has one point

#### Scenario: Close the list
- **WHEN** the list is open and the rider presses Esc
- **THEN** the list closes and the editor stays open

## MODIFIED Requirements

### Requirement: Offline map
The map SHALL show relief shading from the pack's heights, the pack's roads at the current level of detail, and city names. Towns SHALL also show once zoomed in. Villages SHALL not show, except the last place picked in the search, which SHALL be named at any zoom. Smaller roads SHALL appear as the rider zooms in, tracks and paths only in close views. The map SHALL use no network.

#### Scenario: Whole France
- **WHEN** the map shows all of France
- **THEN** the Alps and Pyrenees stand out in the shading, big roads are drawn, and cities such as Paris, Lyon and Marseille are named, with no town names

#### Scenario: Zoomed in
- **WHEN** the rider zooms in on Annecy until the view is about 10 km wide
- **THEN** every road there is drawn, tracks and paths dimmer than paved roads, and Annecy is named

#### Scenario: Picked village
- **WHEN** the rider picks a village in the search
- **THEN** the map names that village
