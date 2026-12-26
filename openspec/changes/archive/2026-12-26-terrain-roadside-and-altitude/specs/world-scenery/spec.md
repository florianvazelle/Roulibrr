# Spec Delta

## ADDED Requirements

### Requirement: Cuttings and embankments
Outside villages, the ground beyond the ditch SHALL meet the hillside as a built road does: a cutting face where the hillside is above the road, an embankment where it is below. A face SHALL be at most 5 m high, and any height left over SHALL blend in by 30 m from the road centre. Mountain cuttings SHALL be steep enough to show rock; those in other areas SHALL be grassy banks.

#### Scenario: Road cut into a mountainside
- **WHEN** a mountain hillside stands 5 m or more above the road
- **THEN** a rock face rises from beyond the ditch, reaching at least 3 m within 13 m of the road centre

#### Scenario: Low bank in the fields
- **WHEN** the land beside a fields stretch is 2 m above the road
- **THEN** a grassy bank rises to it, and no rock shows

#### Scenario: Hillside level with the road
- **WHEN** the land beside the road passes from above the road to below it
- **THEN** the cutting shrinks to nothing and the embankment grows from nothing, with no step

### Requirement: Level village streets
Along a village crossing, the ground SHALL have no cutting or embankment face. The faces SHALL fade out over the 50 m before the village and back in over the 50 m after it.

#### Scenario: Houses in a hilly village
- **WHEN** a village crossing lies where the hills beside the road are 5 m high
- **THEN** the ground 9 m from the road centre is within 1 m of the road's height

### Requirement: Bare ground and snow by altitude
On a route with elevation and coordinates, the ground SHALL change with altitude: grass gives way to pale stones around the tree line, and gentle slopes far above it are snow, while steep ones stay rock. The tree line SHALL be lower at higher latitudes. The changes SHALL be gradual, SHALL cover all ground out to the far plane on every preset, and SHALL never colour the road.

#### Scenario: Top of Mont Ventoux
- **WHEN** the rider reaches the top of Mont Ventoux, at 1906 m
- **THEN** the ground beside the road is mostly pale stones, and at the foot of the climb it is grass

#### Scenario: High summits around a climb
- **WHEN** the rider rides a road above 2500 m in the Alps, with a map pack that covers it, and ground above 3200 m is in view
- **THEN** that ground shows snow on its gentle slopes and rock on its steep ones

#### Scenario: Generated road
- **WHEN** the rider rides the generated road, or a route without elevation
- **THEN** no bare ground or snow appears because of altitude

### Requirement: Trees stop at the tree line
No tree or grass tuft SHALL stand above the tree line, and both SHALL thin out over the 200 m below it. Bushes, rocks and buildings SHALL be unaffected. A route wholly more than 200 m below its tree line SHALL keep all its trees.

#### Scenario: Climbing past the trees
- **WHEN** a climb goes from 300 m below the tree line to 100 m above it
- **THEN** the trees thin out on the way up, and none stands above the tree line

### Requirement: Ground never covers another stretch of road
Where a route passes near itself, the ground beside one stretch, beyond its ditch, SHALL stay below the road of every other stretch, everywhere on its surface and out to its far edge.

#### Scenario: Stacked hairpins without a map pack
- **WHEN** the rider climbs Alpe d'Huez with no map pack
- **THEN** no ground from another leg covers the road or hangs over the rider

#### Scenario: Turning round in a village
- **WHEN** a route turns back on itself between two samples
- **THEN** the ground beside the street is not pulled down by roads more than 40 m away

## MODIFIED Requirements

### Requirement: Terrain surfaces
The ground SHALL blend grass, dirt and rock surfaces. Steep slopes SHALL show rock and gentle ones grass, or stones and snow at high altitude. The repeat of the surface textures SHALL not be visible as a regular pattern from the far view.

#### Scenario: Steep bank
- **WHEN** the terrain beside the road rises steeply
- **THEN** the steep part shows rock and the flatter ground around it shows grass

#### Scenario: No tiling grid
- **WHEN** the rider looks across an open field in the far view
- **THEN** the grass shows large-scale colour variation and no visible repeating grid
