# Spec Delta

## ADDED Requirements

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
