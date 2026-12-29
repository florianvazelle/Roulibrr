# route-climbs Specification

## Purpose

Finds the climbs on a route and, while riding it, shows how much of the current climb is left, then the time and personal best at its summit.

## Requirements

### Requirement: Climbs found in the route
The system SHALL find the climbs of a route with elevation data: stretches of at least 500 m that gain at least 30 m at an average of at least 3 %, where short dips that lose less than 10 m do not end a climb. Routes without elevation data and generated roads SHALL have no climbs.

#### Scenario: Steady climb
- **WHEN** a route has 2 km flat, then 3 km at 6 %, then 2 km flat
- **THEN** it has one climb starting near 2 km, about 3 km long and gaining about 180 m

#### Scenario: Short ramp
- **WHEN** a route rises 20 m over 300 m and is otherwise flat
- **THEN** it has no climbs

#### Scenario: Flat route
- **WHEN** a route has no elevation data
- **THEN** it has no climbs and no climb card is ever shown

### Requirement: Climb card
While the rider is on a climb, the route banner SHALL show the climb in place of the route progress: the distance left to the top, the height left to gain and the time since the climb started as its text, and the climb's elevation profile coloured by steepness with the rider's position in place of the whole-route profile. The grade SHALL stay in the lap card (see ride-hud). No separate climb card SHALL be shown. At the top, the banner SHALL go back to the route progress.

#### Scenario: Halfway up
- **WHEN** the rider is 1.5 km into a 3 km climb at 6 % after 9 minutes on it
- **THEN** the route banner shows about 1.5 km and 90 m left, a climb time of 9:00, and the rider's marker halfway along a profile coloured by grade, and the lap card shows "6.0 %"

#### Scenario: One card in the middle
- **WHEN** the rider is on a climb in a 1280×720 window
- **THEN** the route banner is the only card between the metrics card and the bottom row, apart from a summit or sprint card

#### Scenario: Over the top
- **WHEN** the rider passes the top of the climb
- **THEN** the banner shows the route name and progress with the whole-route profile again

### Requirement: Summit card and personal best
When the rider reaches the top of a climb, the HUD SHALL show a summit card for about 10 seconds with the climb time and the rider's best time for that climb on that route. A faster time SHALL become the new best, be marked as one, and be kept on the device across launches.

#### Scenario: First time up
- **WHEN** the rider tops a climb never ridden before in 18:20
- **THEN** the summit card shows 18:20 marked as a new best, and the next ride of that route shows 18:20 as the best

#### Scenario: Slower than best
- **WHEN** the best for a climb is 17:05 and the rider tops it in 18:20
- **THEN** the summit card shows 18:20 and "best 17:05", and the best stays 17:05

#### Scenario: Paused on the climb
- **WHEN** the rider pauses for 2 minutes during a climb
- **THEN** the paused time is not counted in the climb time

### Requirement: Climb categories
The system SHALL give each climb a category from its length in metres times its average grade in %: HC from 80,000, 1 from 64,000, 2 from 32,000, 3 from 16,000 and 4 from 8,000. A smaller climb SHALL have no category.

#### Scenario: Hors catégorie
- **WHEN** the route is Alpe d'Huez
- **THEN** its climb is HC

#### Scenario: On a threshold
- **WHEN** a climb is 4 km long at an average of 8 % (32,000)
- **THEN** it is category 2

#### Scenario: Too small
- **WHEN** a climb is 1 km long at an average of 5 % (5,000)
- **THEN** it has no category

### Requirement: Categories on the elevation graph
Every elevation graph of a whole route SHALL mark each categorised climb with a badge reading "HC", "1", "2", "3" or "4" and tint the climb's stretch, with a colour per category. Badges SHALL stay inside the graph and SHALL NOT overlap: where two would, the climb with more height gain keeps its badge and the other keeps only its tint. The rider's position SHALL be drawn over the badges.

#### Scenario: Route with several climbs
- **WHEN** a route with a category 1 climb and, far from it, a category 4 climb is opened in the route editor
- **THEN** the graph shows a "1" and a "4" badge, each at its climb

#### Scenario: Crowded climbs
- **WHEN** a category 2 and a category 4 climb are too close for both badges
- **THEN** only the "2" badge is shown, and both stretches are tinted

#### Scenario: No categorised climb
- **WHEN** a route has only climbs too small for a category
- **THEN** the graph has no badge and no tint

### Requirement: Category of the climb being ridden
The elevation graph of a single climb SHALL show that climb's category badge.

#### Scenario: On the climb
- **WHEN** the rider is on an HC climb
- **THEN** the climb's steepness graph in the route banner shows an "HC" badge

### Requirement: Categories read out
The elevation graph's accessible description SHALL list the categories it covers in route order, including those without room for a badge.

#### Scenario: Screen reader
- **WHEN** a screen reader reaches the graph of a route with a category 2 climb, then a category 4 climb
- **THEN** it reads the categories "2, 4"
