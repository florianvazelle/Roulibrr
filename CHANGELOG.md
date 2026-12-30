# Changelog

## [0.4.2] - 2026-12-30

### Changed
- With virtual shifting, the real gear is measured from the trainer's speed and
  cadence once you pedal steadily, and the cog setting is corrected if it is
  wrong. You can still change it on the Devices screen.

### Fixed
- Virtual gears felt weak: a shift now changes the resistance at once.
- Devices that dropped did not always reconnect. The app now listens for them
  and connects as soon as they are back, including a phone used as a controller
  that returns under a new Bluetooth address.
- The Zwift Click v2 switched itself off after about a minute.
- On Linux, a device that reconnected could report everything twice.

## [0.4.1] - 2026-12-30

### Added
- 10 more real routes, 14 in all: Box Hill, Burgundy Grands Crus, Col du
  Tourmalet, Kinderdijk, the Flemish climbs (Kwaremont, Paterberg and
  Koppenberg), Moselle, Passo dello Stelvio, Sa Calobra, Sella Ronda and Sintra.
- Search routes by name, filter them by distance and climbing, and sort them.
- A preview of the selected route: its map, and its elevation profile with
  altitudes, distances and climb categories. Where a map pack covers the
  route, the map shows the relief, main roads and towns.
- Favourite routes: star a route to keep it first. Each rider has their own.

### Changed
- Routes has tabs, like Workouts: Favourites, My routes (the ones you imported
  or drew, and your map packs) and Library.
- Pressing the selected route again no longer starts the ride: press Ride.
- Edit and Delete are in the route's preview, and map credits are in Credits.

### Fixed
- In small windows, a summit or sprint card could push the bottom of the ride
  screen out of view.

## [0.4.0] - 2026-12-29

### Added
- Rider progress: levels from 1 to 20, a week streak, a medal for each route
  you finish, 15 achievements and a mission each month. Levels and missions
  unlock new jersey and bike colours. It's all in the new Progress tab of
  Profile, and rides you already saved count. Rides on the simulated trainer
  don't.
- Race a ghost: on a route you finished before, a see-through rider replays
  your best ride, and the lap card shows how far ahead or behind you are.
- ERG on free rides: hold a steady power, in steps of 10 W.
- A power meter, a cadence sensor and a trainer can be used together.
- Older Tacx trainers that use Tacx's own Bluetooth protocol (Vortex, Flow,
  Bushido, Genius, Neo, Neo 2, NEO 2T). Nobody has confirmed them yet.
- Run the whole ride from a Zwift Ride, Click v2 or Play: switch ERG and finish
  the ride too, and with a Ride or Click v2, skip or extend a workout block.
  The ride screen shows which button does what.
- OpenBikeControl controllers, and the BikeControl app on a phone.
- Climb categories, from 4 to HC, on elevation graphs.
- Find a place by name in the route editor.
- Lakes on real terrain, from map packs.
- Save a Bluetooth log from Devices, to report a device that misbehaves.

### Changed
- Home shows your devices, FTP and weight in one checklist card, and what is
  left to check before you ride.
- Virtual gears feel like real ones: the trainer pushes back like the gear you
  chose, and the pedals turn freely when you coast. Set your bike's own
  chainring and cog in Devices, under Riding.
- On Zwift Ride, Click v2 and Play, some buttons that shifted now do something
  else: Y switches ERG (on the left half of a Play, the down arrow does). On a
  Ride or Click v2, B adds a minute to a workout block, and holding the right
  arrow skips it.
- New riders start at 75 % grade difficulty and a 15 % max grade. Saved
  settings are kept.
- Roads are cut into hillsides, with bare stones and snow high up, rounder
  corners, and more road before the start and after the finish.

### Fixed
- Connections that could hang now end within 35 seconds, and a device that
  stops answering is reconnected.
- A calibration the trainer stops answering ends by itself.
- Cadence from a power meter drops to 0 when you stop pedalling.
- The ground could cover the road where a route passes close to itself.

## [0.3.0] - 2026-12-25

### Added
- Route editor: draw your own route on the real roads of a map pack, with its
  distance, climbing and elevation profile. Not on the web. Map packs built
  before this version still give the terrain, but must be rebuilt to draw on.
- A ready-made France map pack, attached to each release.
- German, Spanish, Italian, Portuguese and Dutch.
- User guide button on Home.

### Changed
- Results and trainer messages now show as notifications on every screen.
- Controls have names for screen readers, and text has more contrast.
- Builds are about 30 MB smaller.
- On computers, the two halves of a Zwift Click v2 are listed as left and right.

### Fixed
- A ride could fail to save when the history held an unreadable date.
- Time spent stopped before holding Finish no longer counts in the ride.
- On computers, a device search could fail when another was still running.

## [0.2.1] - 2026-12-23

### Changed
- The rider button on Home is now a square tile in the rider's colour, like
  the "Who's riding?" tiles.

## [0.2.0] - 2026-12-23

### Changed
- Cyckling is now Roulibrr, with a new "R" icon. On Android it is a new app:
  uninstall Cyckling, then install Roulibrr (rides saved on the phone are not
  carried over). In Obtainium, add the app again from the renamed repository.
- Virtual shifting is on by default; workouts can switch ERG off.

### Added
- Offline map packs with real terrain around routes.
- Workout editor to build and edit your own workouts.
- Free ride blocks in library workouts.
- Grade readout on the lap card in free and route rides.
- Workout name on the loading screen.
- F3 debug view.

### Removed
- The cookie reward at the end of rides.

## [0.1.2] - 2026-12-19

### Changed
- The Android APK is now signed with a permanent release key, so later versions
  install as updates. If you installed 0.1.0 or 0.1.1, uninstall it once first.

### Added
- Install and update on Android with Obtainium.

## [0.1.1] - 2026-12-19

### Added
- First-run tour, and auto-connect to the paired trainer.
- Loading screen when opening a ride.

### Changed
- Reworked UI screens and ride HUD.

### Fixed
- ERG commands failing after a Bluetooth search.

## [0.1.0]

- First release.

[0.4.2]: https://github.com/florianvazelle/Roulibrr/compare/0.4.1...0.4.2
[0.4.1]: https://github.com/florianvazelle/Roulibrr/compare/0.4.0...0.4.1
[0.4.0]: https://github.com/florianvazelle/Roulibrr/compare/0.3.0...0.4.0
[0.3.0]: https://github.com/florianvazelle/Roulibrr/compare/0.2.1...0.3.0
[0.2.1]: https://github.com/florianvazelle/Roulibrr/compare/0.2.0...0.2.1
[0.2.0]: https://github.com/florianvazelle/Roulibrr/compare/0.1.2...0.2.0
[0.1.2]: https://github.com/florianvazelle/Roulibrr/compare/0.1.1...0.1.2
[0.1.1]: https://github.com/florianvazelle/Roulibrr/compare/0.1.0...0.1.1
[0.1.0]: https://github.com/florianvazelle/Roulibrr/releases/tag/0.1.0
