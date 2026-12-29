# Spec Delta

## MODIFIED Requirements

### Requirement: Per-profile data
Each profile SHALL have its own rider fields (weight, FTP, max heart rate, units, language, time of day), FTP test reminder, ride history, unfinished-ride recovery, climb bests, workout favourites and imported workouts, route favourites, sound volumes and mute, and ride-feel settings (grade difficulty, virtual shifting, trainer rider-plus-bike weight, maximum grade). Remembered Bluetooth devices and imported and drawn routes SHALL be shared by all profiles.

#### Scenario: Separate history
- **GIVEN** profile "Anna" has 3 saved rides and profile "Ben" has none
- **WHEN** Ben is the active profile
- **THEN** the history screen lists no rides, and switching to Anna lists her 3 rides

#### Scenario: Language follows the profile
- **GIVEN** Anna's language is Français and Ben's is English
- **WHEN** the user switches from Anna to Ben
- **THEN** the app is shown in English without restarting

#### Scenario: Devices are shared
- **GIVEN** a trainer was paired while Anna was active
- **WHEN** the user switches to Ben and opens the devices screen
- **THEN** the same trainer is remembered and reconnects as before

#### Scenario: Unfinished ride belongs to its profile
- **GIVEN** the app closed during Anna's ride
- **WHEN** the app starts and Ben is picked
- **THEN** no recovery is offered, and it is offered when Anna becomes active

#### Scenario: Route favourites are separate
- **GIVEN** Anna imported a route and starred it
- **WHEN** the user switches to Ben and opens the routes screen
- **THEN** the route is listed in My routes without a star, and switching back to Anna shows it starred
