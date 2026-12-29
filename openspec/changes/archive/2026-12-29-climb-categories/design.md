# Design

## Context

`Route.climbs()` finds the climbs. `ElevationProfile` draws the only elevation graphs in the app: route editor (64 px tall, 30 px compact) and ride banner (40 to 18 px), whole route or current climb.

## Goals / Non-Goals

**Goals:** readable categories on every elevation graph, down to 18 px tall.

**Non-Goals:** changing climb detection, categories in route lists or summit cards, a legend.

## Decisions

- **Gain alone decides.** Length × average grade in % equals gain × 100, so `Route.climb_category(gain)` compares the gain with 800, 640, 320, 160 and 80 m. It is computed on demand; `climbs()` keeps its fields.
- **Drawn in `ElevationProfile`**, so no screen has to change.
- **Colours from `WorkoutGraph.ZONES`:** blue 4, yellow 3, orange 2, red 1, purple HC. Green is skipped because the graph's fill is green. Dark text on all of them. The label carries the meaning.
- **Badges sit at the bottom of the graph, centred on the climb,** clear of the skyline. On the single-climb graph the badge goes in the top left corner, empty because a climb starts low.
- **Harder first:** badges are placed by descending gain and one that would overlap is dropped. Its tint stays.

## Risks / Trade-offs

- On a long route with many climbs some badges are dropped → the tint and the accessible description still show them.
- The rider's line crosses a badge while passing it → the position matters more, and the crossing is brief.
