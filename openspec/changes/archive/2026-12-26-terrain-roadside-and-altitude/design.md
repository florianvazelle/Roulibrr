# Design

## Context

See proposal.md for the why. What exists today:

- **`Terrain.height(route, areas, i, offset)`** gives the ground relative to the road at sample `i`: 0 to the shoulder (3.6 m), a ditch at 4.5 m, then `n * rise` or `n * fall` faded in by `smoothstep(6, 30)`. Where a pack covers the route, real heights replace the hills with the same fade. Past 90 m the strip dives under `FarGround`. Last, the ground is capped below other parts of the route.
- **Everything beside the road** (props, grass, village houses) stands on the same function, through `_ground_height`, which interpolates between `Terrain.COLUMNS` (…4.5, 6, 9, 13, 19, 28, 42…).
- **The terrain shader** has the area tint in `COLOR.rgb`, gravel in `COLOR.a` and the edge fade in `UV2.x`. **`UV2.y` is always 0 and unused.** Rock starts at `1 - normal.y` of 0.32 (47°) and is full at 0.5 (60°). Low has no rock.
- **Measured on the bundled routes**: ground 19 m from the road is 1.7 m (Annecy, Chianti), 3.2 m (Ventoux) and 4.3 m (Alpe d'Huez) from road level at the median, and 6.5 to 12.7 m at the 95th percentile. So a 5 m face covers most roadsides whole.
- Altitudes: Ventoux tops out at 1906 m, Alpe d'Huez at 1819 m.

## Goals / Non-Goals

**Goals:**
- One height function still serves the mesh, the props and the tests.
- Same draw calls and texture lookups, and chunks build no slower.

**Non-Goals:**
- Changing how packs are fitted to the road.
- Matching real snow or vegetation maps.

## Decisions

### 1. The face is a share of the height that arrives early

`Terrain.height` first works out `natural`: the height the land would have here with no road. That is the procedural hill at full height, blended to the real ground by `_cover` (and to `real - SINK` past `NEAR`, as now). The ground is then:

```
face  = min(|natural|, FACE_MAX) * (1 - street)
held  = smooth_min(face, slope * (reach - HILLS), 0.4 * face)
      + (|natural| - face) * smoothstep(HILLS, FULL, reach)
hill  = sign(natural) * held
```

- `FACE_MAX` is 5 m.
- `smooth_min` rounds the top of the face.
- With `face = 0` this is exactly today's shape, which is what villages use.
- At `natural = 0` both sides give 0, so a cutting turns into an embankment with no step.
- The ditch blend and the cap below other roads stay after it, unchanged. From 30 m out the result is `natural`, so the real-terrain rules still hold.

VeloPopuli allows 7 m faces on 27 m elevation data. Ours is 90 m data, so more of any difference near the road is error, hence 5 m.

Alternative: a separate face mesh. Rejected: props would need to know about it, and it costs a draw call per chunk.

### 2. Slopes

- Embankments: 0.67 (34°) everywhere, grassed.
- Cuttings: a new `cut` value per area in `Areas.DEFS`, 1.5 (56°) for mountain and 0.67 for the others, blended across transitions like `rise`.

The shader's rock range moves from 0.32–0.5 to 0.2–0.4: 34° (0.17) stays grass, 56° (0.44) is rock. With columns at 6, 9 and 13 m the face was a single quad, and smoothed vertex normals flattened it to about 36°, too close to an embankment to tell apart. So `COLUMNS` gains one at 7.5 m.

### 3. Villages

`Terrain._prepare` fills a per-sample `_street` array from `Areas.villages(route)`: 1 inside a village, falling to 0 over 5 samples (50 m) either side. `Areas.villages` depends on the route alone, so `height` stays a pure function of its inputs.

### 4. Altitude goes in `UV2.y`, and the shader draws the bands

Each ground vertex stores its **metres above the tree line** in `UV2.y`:

- strip: `route.ele[i]` plus the vertex's height above the road, minus the tree line;
- `FarGround`: the pack height minus the tree line;
- no altitude (no coordinates or no elevation): -10000.

`Terrain.tree_line(route)` returns `max(3600 - 38 * |latitude|, 600)`, VeloPopuli's rule: about 1920 m at Ventoux and 1890 m at Alpe d'Huez.

The shader turns that into colour, per pixel:

| Band | Metres above the tree line | Effect |
|---|---|---|
| Stones | -200 to 0 | the ground mixes up to 85 % toward pale stone |
| Snow | +900 to +1300 | white, times 1 minus the rock amount |

Order: area tint, gravel shoulder, stones, rock, snow, then the existing macro variation and fades. Stones and snow are flat colours, stones keeping the grass layer's light and dark detail, so there is no new texture lookup. Low had no rock; it now gets a flat rock colour from the same slope term, which also keeps snow off cliffs.

Alternatives:
- Mixing into the vertex colour. Rejected: the shader multiplies it by the grass texture, and 60 m far tiles would smear the bands.
- A tree line uniform and world height. Rejected: local `y` is relative to the route's start and refitted to packs along the way.

The strip uses the route's elevation and the far ground the pack's. They can differ by tens of metres, which doesn't show in bands 200 m and 400 m wide.

### 5. Trees

A tree is kept when its ground altitude is below `tree_line - 200 * randf()`. The check runs last, and draws a random number only within 200 m of the tree line, so lower routes keep their exact scenery. It applies to `tree_pine`, `tree_round` and `tree_birch` props to the `lines` trees, and to grass tufts, which looked wrong on bare stones.

### 6. Ground under other stretches of road

`_below_other_roads` caps a vertex only within 20 m of another road, but columns are up to 180 m apart, so the triangles between them passed over lower roads. `Terrain._caps_at(route, i, side)` works out, once per sample, a cap for each column from 6 m out:

- every road sample within 400 m that lies between this row and a neighbouring one caps the columns on both sides of it, to 0.5 m below that road;
- where rows fan out, the outer end is widened, because the mesh's straight edges cut inside the arc;
- on turns over 26° between two samples, the quads are tested by bounding box instead.

Samples up to 2 away are the same stretch. Road within 4 m sideways and 30 m along is skipped as well: it is this road, or the way back along it, and would cut a notch in the bank. The 20 m rule stays: it shapes the slope below a hairpin. Where a route rides the same road twice, the two road surfaces still overlap.

This doubled the cost of a height, and props asked for the same heights thousands of times, so `FreeRideWorld` remembers column heights while it builds a chunk.

Alternative: the exact triangle test in the game. Rejected as slower; it is the regression test instead.

## Risks / Trade-offs

- [90 m data puts a hillside at the wrong height, making false cuttings on both sides] → 5 m cap; check Alpe d'Huez and Annecy by screenshot, and lower `FACE_MAX` if they look like trenches.
- [A bank hides the view or swallows the camera] → faces start 6 m out and the side view sits 5 m out. Check every view in a mountain cutting.
- [Props on a face lean or float: fences at 6.5 m, walls at 8 m, trees from 7 m] → they already stand on `_ground_height`; check by screenshot in all four areas.
- [The lower rock threshold turns far mountains greyer] → compare Annecy before and after.
- [The rough tree line is off in some regions] → accepted: it is a look, and the bands are wide.
