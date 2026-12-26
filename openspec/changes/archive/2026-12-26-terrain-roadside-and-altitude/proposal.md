# Proposal

## Why

The ground beside the road eases into the hills over about 25 m, so a road across a mountainside looks laid on a soft cushion instead of cut into the slope. The mountains also look the same at every altitude: the ground at the top of Mont Ventoux, and the real 3000 m summits the map packs draw around high passes, are as green as the valley. VeloPopuli, another open-source trainer game, solves both cheaply, by shaping roadsides the way roads are built and by colouring the ground by altitude.

## What Changes

- **Cuttings and embankments**: where the hillside is above the road, the ground rises from the far side of the ditch as a distinct face; where it is below, it falls away as a slope. Faces are at most 5 m high. In the mountains cuttings are steep enough to show rock; in fields, forest and vineyard they are grassy banks. Any height left over blends in by 30 m from the road, as today.
- **Village streets keep their level ground**, so houses don't end up on a bank.
- **Bare ground and snow by altitude**: near the tree line, which depends on the route's latitude, grass gives way to pale stones; far above it, gentle slopes turn white and steep ones stay rock. This covers the ground beside the road and the far ground from map packs.
- **Trees and grass tufts stop at the tree line**, thinning out over the last 200 m below it.
- **Ground no longer covers the road** (bug fix, added during the work): where a route passes close to itself, the wide ground triangles of one stretch could hang over or bury another. On Alpe d'Huez with its map pack this hit 442 of 1523 road samples, and 1245 without it.
- Routes without elevation or coordinates, including the generated road, get no bare ground, snow or tree limit.

Out of scope:
- **Retaining walls between hairpins.** On the four bundled routes, only 20 m of road (Alpe d'Huez, at 8.35 km) has a drop of more than 3 m within 6 m of the road's centre.
- Finer elevation data, a square terrain grid, OpenStreetMap land cover, seasons, and snow on the road.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `world-scenery`: shaped terrain gains cuttings and embankments; terrain surfaces gain bare ground and snow by altitude; trees and grass tufts stop at the tree line; ground never covers another stretch of road.
- `route-areas`: the mountain area's pines grow only up to the tree line.

## Impact

- **Code**: `scripts/terrain.gd` (roadside shape, tree line), `scripts/areas.gd` (a cutting slope per area), `scripts/far_ground.gd` and `scenes/free_ride_world.gd` (altitude per vertex, trees, column heights remembered while a chunk is built), `assets/shaders/terrain.gdshaderinc` (stones, snow, rock threshold).
- **Tests**: `tests/test_terrain.gd`, `tests/test_ride_packs.gd`.
- **Existing rides**: road, physics, grades and recordings are unchanged. The landscape beside every route changes shape.
- **Performance**: no new meshes, draw calls, textures or settings. One more ground column per side, about 200 triangles per 500 m chunk. Building a chunk takes no longer than before.
- **Licence**: VeloPopuli is GPLv3, as is this project. The code that follows its approach credits it in a comment.
