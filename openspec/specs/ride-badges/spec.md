# ride-badges Specification

## Purpose
Rewards finishing routes and reaching cycling milestones with badges and achievements, earned from the rider's counted rides.

## Requirements

### Requirement: Route badges
A counted ride that reaches the end of a route in one ride (within 50 m of its length) SHALL earn that route's badge. There SHALL be a badge for each bundled route and for each imported GPX route. The badge SHALL be a medal with the route's simplified shape on it. A badge SHALL stay earned under the route's name even if the imported route is later deleted, with a ribbon icon in place of the shape.

#### Scenario: Finishing Alpe d'Huez
- **WHEN** a counted ride reaches the top of Alpe d'Huez at the end of the route
- **THEN** the Alpe d'Huez badge is earned

#### Scenario: Stopped short
- **WHEN** a ride on Chianti stops 2 km before the end
- **THEN** no Chianti badge is earned

#### Scenario: Deleted imported route
- **WHEN** the rider deletes an imported route they had finished
- **THEN** its badge still shows on the Progress tab under that route's name

### Requirement: Ride achievements
A single counted ride SHALL earn:
- **First pedal strokes:** a first saved ride.
- **Century:** 100 km in one ride.
- **Mountain goat:** 1,000 m climbed in one ride.
- **Grand tour:** all four areas (fields, forest, vineyard, mountain) crossed in one ride.
- **Night owl:** a route ridden at night.
- **Know your numbers:** a finished FTP test.
- **Sprinter:** every sprint of a ride with at least 3 sprints won.

#### Scenario: Century
- **WHEN** a counted ride passes 100 km
- **THEN** Century is earned and the report of that ride lists it

#### Scenario: Grand tour on Chianti
- **WHEN** a counted ride on Chianti goes far enough to cross fields, forest, vineyard and mountain
- **THEN** Grand tour is earned

### Requirement: Long-term achievements
Counted rides added together SHALL earn:
- **Structured:** 10 completed workouts.
- **Regular:** a 4-week streak.
- **Seasoned:** a 12-week streak.
- **1,000 km:** 1,000 km in total.
- **Halfway there:** level 10.

#### Scenario: Thousandth kilometre
- **WHEN** a counted ride takes the total past 1,000 km
- **THEN** 1,000 km is earned and the report of that ride lists it

### Requirement: Secret achievements
Three achievements SHALL stay hidden until earned, shown only as "?" on the Progress tab:
- **Christmas spirit:** ride on 25 December.
- **Midnight rider:** a ride that crosses local midnight.
- **Ventoux by moonlight:** finish Mont Ventoux at night.

Once earned, a secret achievement SHALL show its name and how it was earned.

#### Scenario: Before earning
- **WHEN** a rider who has never ridden on 25 December opens the Progress tab
- **THEN** that achievement shows as "?", with no name or hint

#### Scenario: Earning a secret
- **WHEN** a counted ride finishes Mont Ventoux with the time of day set to night
- **THEN** Ventoux by moonlight is earned, Night owl is earned too, and both show on the report

### Requirement: Achievements need recorded details
Achievements that depend on details saved only from this version on (time of day, summits, sprints won, workout completed) SHALL count only rides that recorded those details. Older rides SHALL still count for achievements based on distance, climbing, dates, route and streaks.

#### Scenario: Old night ride
- **WHEN** a ride from before the update was ridden at night
- **THEN** it doesn't earn Night owl, because its time of day wasn't recorded, but it still counts towards 1,000 km
