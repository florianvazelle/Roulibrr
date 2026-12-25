# Tasks

Run the suite as `timeout 500 godot --headless -s tests/run_tests.gd > log 2>&1`, then check `grep -E "FAIL|failure" log` is empty. Screenshots use the `world-screenshots` skill.

## 1. Before pictures

- [x] 1.1 Save shots to compare against, on High and Low: Alpe d'Huez at 3000 and 14000 m, Mont Ventoux at 2000 and 21000 m, Lac d'Annecy at 10000 m, Chianti at 13000, 26416 (village) and 28500 m. Note `just bench low` draw calls and frame times. Verify all files exist.

## 2. Cuttings and embankments

- [x] 2.1 Add `cut` to each area in `scripts/areas.gd` (mountain 1.5, others 0.67) and reshape `Terrain.height` as in design decisions 1 and 2, crediting VeloPopuli (GPLv3) in a comment. Verify with new cases in `tests/test_terrain.gd`: wherever the land 13 m out is at least 5 m above a mountain road, clear of other roads, the ground there is at least 3 m up; no ground in 6–30 m is higher above or deeper below the road than the land it blends into; stepping along a route changes no height by a jump where the land crosses road level. The existing shoulder, ditch, hairpin and pack tests pass.
- [x] 2.2 Add the `_street` fade in `Terrain._prepare` (decision 3). Verify with a test on Chianti's villages: the ground 9 m out is within 1 m of the road along each village, and 100 m past its end the face is back.
- [x] 2.3 Move the rock range in `assets/shaders/terrain.gdshaderinc` (decision 2). Verify by screenshot against 1.1: rock on the mountain cuttings, grass on lowland banks, no trench look on Alpe d'Huez or Annecy, houses level in the Chianti village, no floating or buried fences, walls or trees.
- [x] 2.4 Shoot all six camera views in a mountain cutting on Alpe d'Huez, at 3000 m. Verify none is inside the ground and the road ahead is visible.

## 3. Altitude

- [x] 3.1 Add `Terrain.tree_line(route)` and a helper for metres above it (decision 4). Verify with tests: about 1923 m for Ventoux, 600 m at latitude 85, and -10000 for the generated road and for a route without elevation.
- [x] 3.2 Write it to `UV2.y` in `_grid` (`scenes/free_ride_world.gd`) and in `FarGround.build`. Verify in `tests/test_ride_packs.gd` that a far tile's `UV2.y` is its pack height minus the tree line, and that `UV2.x` is still 0.
- [x] 3.3 Draw stones and snow in `terrain.gdshaderinc`, for both the full and Low shaders. Verify by screenshot on High and Low: pale stones at the top of Ventoux and grass at its foot, snow on ground above 2800 m from a made-up GPX at 2500 m in the pack (from Alpe d'Huez itself, the nearest is past the far plane), and Chianti's colours unchanged from 2.3.
- [x] 3.4 Stop trees at the tree line in `_place_area` (decision 5), with the keep rule as a static function. Verify with a test: never kept above the tree line, always kept more than 200 m below it, some but not all kept 100 m below. Check by screenshot that the top of Ventoux has no trees above the line.

## 4. Covered road

- [x] 4.1 Add per-column caps in `Terrain` (decision 6). Verify with a test on the exact mesh triangles that no ground covers another stretch on the switchback fixture and Alpe d'Huez, that it fails without the caps, and that Chianti's U-turns are not pulled down by roads over 40 m away. Check Alpe d'Huez at 3000 and 14000 m by screenshot.
- [x] 4.2 Remember column heights while building a chunk. Verify that building Alpe d'Huez chunks on High takes no longer than the old code.

## 5. Integration

- [x] 5.1 Run `just test` and `openspec validate terrain-roadside-and-altitude --strict`. Verify both pass.
- [x] 5.2 Run `just bench low`, `medium` and `high`. Verify draw calls match 1.1 on Low and stay under 150, and that frame times are within noise of the previous code on each preset.

## Workflow follow-up

- Retake the README and website screenshots that show mountain roads, if the difference is visible.
