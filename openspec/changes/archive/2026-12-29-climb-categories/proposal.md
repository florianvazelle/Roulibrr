# Proposal

## Why

The elevation graph shows the shape of a route but not how hard its climbs are. Cyclists read that from the usual categories: 4 (easiest) to 1, then HC (hors catégorie).

## What Changes

- Each climb gets a category from its length and average grade, or none when it is too small.
- The elevation graph marks each categorised climb with a labelled badge and a tinted stretch, in the route editor and in the ride's route banner.
- While on a climb, its steepness graph shows the climb's category.
- The graph's accessible description lists the categories.

Climb detection, climb times and personal bests don't change.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `route-climbs`: adds climb categories and how the elevation graph shows them.

## Impact

`scripts/route.gd`, `scenes/elevation_profile.gd`, one string in `assets/i18n/strings.csv`, `tests/test_routes.gd`.
