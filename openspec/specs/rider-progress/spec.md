# rider-progress Specification

## Purpose
Rewards riding regularly over weeks and months with a rider level and a week streak. Both are worked out from the rider's saved rides, so they always agree with the ride history.

## Requirements

### Requirement: Counted rides
A saved ride SHALL count towards progress only if it was ridden on a real trainer or power meter. In a debug build, rides on the simulated trainer SHALL count too, so the feature can be tested without one. Demo rides are never saved and SHALL never count. Each profile's progress SHALL come only from that profile's rides.

#### Scenario: Simulated ride in a release build
- **WHEN** a rider saves a 30 km ride on the simulated trainer in a release build
- **THEN** their level, streak, badges, achievements and missions are unchanged

#### Scenario: Simulated ride in a debug build
- **WHEN** the same ride is saved in a debug build
- **THEN** it counts like a ride on a real trainer

### Requirement: Progress from saved rides
Progress SHALL be worked out from the saved rides every time it is shown, never stored on its own. Rides saved before this feature SHALL count from the first launch after the update. Deleting a ride SHALL take back what it earned. Progress SHALL show without opening each ride's file.

#### Scenario: Existing history
- **GIVEN** a rider with 40 saved rides on a real trainer from before the update
- **WHEN** they open the app after updating
- **THEN** their level and streak already include those 40 rides

#### Scenario: Deleted ride
- **WHEN** the rider deletes the only ride that finished Mont Ventoux
- **THEN** the Mont Ventoux badge is no longer shown as earned

### Requirement: Rider level
Counted rides SHALL earn XP: 20 per km, 50 per climb summited after starting at its foot, and 100 per workout completed. Levels SHALL go from 1 to 20, where reaching level L takes 500 × L × (L − 1) XP in total. The rider SHALL see their level and how much XP remains to the next level. At level 20 the bar SHALL read as full, with no further levels.

#### Scenario: First level up
- **WHEN** a new rider saves a counted 50 km ride
- **THEN** they reach level 2 (1,000 XP)

#### Scenario: Top level
- **WHEN** a rider's total passes 190,000 XP
- **THEN** they are level 20, and the XP bar shows full with no next level

### Requirement: Week streak
A week SHALL run from Monday to Sunday in local time. A week SHALL count when its counted rides add up to at least 20 minutes of moving time. The current streak SHALL be the number of counted weeks in a row up to this week. A week that hasn't counted yet SHALL not break the streak until it is over. The best streak so far SHALL be kept alongside it.

#### Scenario: Streak still alive on a Tuesday
- **GIVEN** the last 5 weeks each counted and this week has no ride yet
- **WHEN** the rider opens Home on Tuesday
- **THEN** the streak shows 5 weeks

#### Scenario: Two short rides
- **WHEN** a week has two counted rides of 12 and 10 minutes
- **THEN** the week counts (22 minutes)

#### Scenario: Streak ended
- **WHEN** a full week passes with no counted riding
- **THEN** the current streak shows 0 next to the best streak, with no warning or message

### Requirement: Progress on Home and the profile
The rider's tile on Home and in the profile picker SHALL show the current week streak as a number in a flame, and no flame when there is no streak. The level and this month's mission SHALL show on the Progress tab only. The flame SHALL fit the 800×480 window in English and French.

#### Scenario: Home at a glance
- **WHEN** a level 6 rider with a 4-week streak opens Home
- **THEN** their tile shows a flame with 4 in it, and no level

### Requirement: Progress page
The profile screen SHALL have a Progress tab showing: the level and XP bar, the current streak in a flame, and the best one when it is longer, with the medals of finished routes and completed monthly missions beside it in a row that slides sideways, achievements and this month's mission with its three stages. The tab SHALL be built from the same progress values as Home and the report.

#### Scenario: Opening the Progress tab
- **WHEN** the rider opens Profile and chooses Progress
- **THEN** they see their level, streaks, their route and month medals, earned and unearned achievements, and this month's mission

### Requirement: Achievement trophies
Each achievement SHALL show on the Progress tab as a bronze, silver or gold trophy, with how many are earned out of the total. Unearned achievements SHALL appear greyed out with how to earn them, and secret ones as "?".

#### Scenario: Some earned
- **WHEN** a rider who earned 4 of the 15 achievements opens the Progress tab
- **THEN** 4 trophies are in colour, 11 are grey, and "4 / 15" shows

### Requirement: Progress on the ride report
The report of a ride that has just finished SHALL list what saving it earns, worked out by comparing progress with and without this ride: XP and any new level, the streak if this ride made the week count, new route medals, new achievements, finished mission stages and the month's jersey. If the ride doesn't count, the report SHALL say so in one line. Nothing SHALL be earned if the ride is discarded. A ride opened from History SHALL show no list.

#### Scenario: A ride that levels up
- **WHEN** a counted ride takes the rider from level 4 to level 5 and unlocks a jersey colour
- **THEN** the report shows the XP earned, "Level 5" and the new colour, with a celebration

#### Scenario: Simulated ride
- **WHEN** a ride on the simulated trainer finishes in a release build
- **THEN** the report says the ride doesn't count towards progress because it used the simulated trainer, and shows no list
