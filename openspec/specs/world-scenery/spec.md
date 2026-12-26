# world-scenery Specification

## Purpose

Defines how the 3D world beside the road looks: a detailed, colourful, stylized landscape with PS2-era charm and Zwift-like density. It covers the terrain, roadside, vegetation, buildings, props, the distant backdrop and lighting, and how detail fades with distance.

## Requirements

### Requirement: Detailed stylized look
Scenery SHALL be smooth-shaded and textured, with natural proportions and silhouettes, and SHALL not be built from bare primitive shapes or flat-shaded facets. Colours SHALL be saturated and stylized rather than photographic.

#### Scenario: Close-up of a tree
- **WHEN** the rider passes a broad tree in the close-up view
- **THEN** it shows a trunk and branches with bark texture and a leafy, irregular crown, not a cone or ball on a cylinder

### Requirement: Shaped terrain
The ground beside the road SHALL have organic, varied contours. It SHALL rise above the road in banks, cuts and rock faces as well as fall away, and its shape SHALL come from the route, so the same route always has the same terrain. The road surface, the rider's position and the recording SHALL be unchanged.

#### Scenario: Cutting on a climb
- **WHEN** the rider climbs through a mountain stretch
- **THEN** the ground rises above the road on at least one side in places, showing a rock face or grassy bank

#### Scenario: Same terrain
- **WHEN** the rider rides the same route twice
- **THEN** the hills and banks are in the same places both times

### Requirement: Terrain surfaces
The ground SHALL blend grass, dirt and rock surfaces. Steep slopes SHALL show rock and gentle ones grass, or stones and snow at high altitude. The repeat of the surface textures SHALL not be visible as a regular pattern from the far view.

#### Scenario: Steep bank
- **WHEN** the terrain beside the road rises steeply
- **THEN** the steep part shows rock and the flatter ground around it shows grass

#### Scenario: No tiling grid
- **WHEN** the rider looks across an open field in the far view
- **THEN** the grass shows large-scale colour variation and no visible repeating grid

### Requirement: Roadside
Outside villages, the road SHALL have a narrow gravel or dirt shoulder between the asphalt and the verge. In villages it SHALL have raised kerbs, gutters and sidewalks on both sides. None of these SHALL cover the road markings or change the rideable road width.

#### Scenario: Country road
- **WHEN** the rider rides through fields
- **THEN** a strip of gravel shoulder runs between the edge line and the grass

#### Scenario: Village street
- **WHEN** the rider rides through a village crossing
- **THEN** kerbs and sidewalks run along both sides of the road

### Requirement: Vegetation
Trees and bushes SHALL have leafy crowns with irregular, see-through edges that sway gently in the wind. Grass SHALL grow densely near the road. There SHALL be at least four kinds of tree and two kinds of bush across the areas.

#### Scenario: Wind
- **WHEN** the rider is paused beside trees
- **THEN** the leaves move gently while the trunks stay still

#### Scenario: Roadside grass
- **WHEN** the rider rides through fields on Medium or High
- **THEN** grass blades cover the verge near the road

### Requirement: Buildings
Buildings SHALL have recognisable architecture with textured walls and roofs, windows with shutters, doors, chimneys and varied materials (stone, plaster, timber, tile). There SHALL be at least five building kinds, including farmhouses and a village church. Buildings SHALL be closed from every side the rider can see (no see-through faces or slits), their chimneys, doors and balconies SHALL sit on the roof, ground and wall they belong to, they SHALL keep their modelled size, they SHALL reach below the ground so they never float over a slope, and each far version SHALL stand on the same footprint as the near model.

#### Scenario: Farmhouse
- **WHEN** the rider passes a farmhouse in the close-up view
- **THEN** its walls, roof tiles, windows and shutters are distinct and textured

#### Scenario: Gable ends are solid
- **WHEN** the rider looks at either gable end of any building, near or far
- **THEN** the gable is drawn, with no gap or line between it and the wall below

#### Scenario: Building on a slope
- **WHEN** a building stands where the ground falls away from its centre by up to 2 m
- **THEN** its walls reach the ground on every side

#### Scenario: Chunk turns near
- **WHEN** a chunk switches a building from its far model to its near one
- **THEN** the building stays where it was, within half a metre

### Requirement: Village crossings
In lowland areas, the road SHALL now and then pass through a village of 300 to 500 m, with houses on both sides, sidewalks and village props such as lamp posts, benches and planters. Villages SHALL be placed from the route alone. There SHALL be at most one village in any 5 km.

#### Scenario: Village on a long route
- **WHEN** the rider rides a flat 30 km route
- **THEN** the road passes through at least one village

#### Scenario: Same village
- **WHEN** the rider rides the same route twice
- **THEN** each village starts and ends at the same distance both times

### Requirement: Roadside props
The roadside SHALL show varied props that suit each area, such as signposts, field gates, power poles, bollards and flower patches, as well as the kilometre stones. No prop SHALL stand on the asphalt.

#### Scenario: Props clear of the road
- **WHEN** any chunk of any area is built
- **THEN** no prop instance lies on the asphalt between the road edges

### Requirement: Distant backdrop
Beyond the terrain, the world SHALL show layered distant hills or mountains, with nearer layers darker and farther layers paler and closer to the haze colour. The backdrop SHALL follow the area, so mountain stretches show peaks and lowland stretches show rolling hills.

#### Scenario: Layered horizon
- **WHEN** the rider looks toward the horizon on a lowland stretch
- **THEN** two or more layers of hills are visible, each fainter than the one in front

### Requirement: Lighting and shadows
Scenery SHALL be lit by the sun from the sky palette, with soft ambient occlusion in the creases of models (under eaves, inside tree crowns, at wall bases). On Medium and High, the rider and nearby scenery SHALL cast sun shadows. On Low, the rider SHALL show a soft contact shadow on the road.

#### Scenario: Shadows on High
- **WHEN** the rider rides on High on a sunny morning
- **THEN** the rider and roadside trees cast shadows on the road

#### Scenario: Low preset
- **WHEN** the rider rides on Low
- **THEN** a soft dark patch under the bike grounds the rider on the road

### Requirement: Detail fades with distance
Distant scenery SHALL switch to simpler versions and dense grass SHALL thin out with distance, without visible popping in the middle of the view. On every preset, the scenery SHALL stay dense to the fog.

#### Scenario: Riding toward a forest
- **WHEN** the rider rides along a straight road toward a forest 1 km away
- **THEN** the trees are visible all the way, and no tree switches to a different shape when nearer than 400 m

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
