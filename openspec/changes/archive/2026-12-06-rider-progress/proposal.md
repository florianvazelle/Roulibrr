# Proposal

## Why

Cyckling rewards one ride at a time: cookies, climb and sprint bests, the ride card. Nothing rewards coming back week after week, which is what makes indoor training work. Zwift and MyWhoosh both lean on levels, streaks, badges and monthly missions for this. Every saved ride already holds what these need, so riders who already have a history start with real progress on day one.

## What Changes

- **Facts per ride.** When a ride is saved, a short summary of it goes into the ride index: whether it counts, distance, moving time, metres climbed, the route and whether it was finished, the workout and whether it was completed, an FTP test, night, areas crossed, summits and sprints won. Old rides get their facts when the index is rebuilt. All progress is worked out from these facts and never stored separately, so deleting a ride takes back what it earned.
- **What counts.** Only rides on a real trainer or power meter count towards progress. Simulated-trainer rides don't, except in a debug build, so the feature can be tested without a trainer. Demo rides are never saved, as today.
- **Rider level.** Levels 1 to 20 from XP: distance, summits reached from the foot, and completed workouts. Some levels unlock a new jersey or bike colour. The level shows on the profile tile, the profile screen and the ride report.
- **Week streak.** Consecutive weeks (Monday to Sunday) with at least 20 minutes of counted riding, plus the best streak so far. Shown on Home, with no warning or message when a streak ends.
- **Route badges.** One badge per route ridden to the end in one ride, for the bundled routes (Chianti, Alpe d'Huez, Mont Ventoux, Lac d'Annecy) and imported ones.
- **Achievements.** About 15 milestones, 3 of them secret until earned.
- **Monthly missions.** Each month the calendar picks three stage goals, which open on days 1, 8 and 15. The last week is a catch-up week. Finishing all three earns that month's jersey colour.
- **Progress on the ride report.** The report of a new ride shows what saving it earns: a new level, the streak continuing, badges, achievements, mission stages.
- **A progress page** under Profile lists level, streaks, badges, achievements (secret ones show as "?") and this month's mission.
- **New notes on rides:** the time of day, summits reached, sprints won and finished workouts. Rides saved before this change can't earn achievements that need those notes.

## Capabilities

### New Capabilities
- `rider-progress`: what counts, facts per ride, rider level, week streak, how progress shows on Home, the profile and the ride report, and the progress page.
- `ride-badges`: route badges and achievements, including secret ones.
- `monthly-missions`: three dated stages a month chosen from the calendar, the catch-up week, and the monthly jersey.

### Modified Capabilities
- `rider-customisation`: adds colours that unlock with level and with missions. Every colour that exists today stays free.

## Impact

- `scripts/ride_history.gd`: facts in the index entries; the index rebuild fills them in for old rides.
- New scripts: `RideFacts` (one ride to facts), `Progress` (level, streak, badges, achievements, missions from a list of facts), and a missions table.
- `scenes/ride_screen.gd` and `scenes/free_ride_world.gd`: new `Recorder.note` calls (time of day, summits, sprints won, workout completed).
- `scenes/ride_report.gd`, `scenes/main_menu.gd`, `scenes/profile_screen.gd`, `scenes/profile_picker.gd`, `scenes/my_rider.gd`: show progress and locked colours.
- `data/rider_items.json`: new colours with an `unlock` field.
- `assets/i18n/strings.csv`: new strings in French.
- No new files in a profile folder and no change to the saved ride format, apart from the new notes.
