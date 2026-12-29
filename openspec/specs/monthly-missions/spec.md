# monthly-missions Specification

## Purpose
Gives the rider a fresh set of three riding goals each month, picked from the calendar without a connection, with a jersey colour for finishing all three.

## Requirements

### Requirement: Three stages a month
Each calendar month SHALL have a mission of three stages, each a riding goal. Stage 1 SHALL open on day 1, stage 2 on day 8 and stage 3 on day 15, all in local time. Every stage SHALL stay open until the end of the month. The goals SHALL be picked from a fixed pool using the year and month, so every rider and every device gets the same mission for the same month. The three stages of a month SHALL be different goals.

#### Scenario: Same mission everywhere
- **WHEN** two riders on different devices look at the March 2027 mission
- **THEN** they see the same three goals

#### Scenario: Stage not open yet
- **WHEN** a rider climbs 1,500 m on 5 March and stage 2 (open from 8 March) is "climb 1,500 m"
- **THEN** stage 2 is not done, because rides before it opened don't count for it

### Requirement: Stage goals
The pool SHALL hold at least 8 goals, each measured over counted rides from the day the stage opens to the end of the month. The pool SHALL include:
- ride 100 km;
- climb 1,000 m;
- ride 3 hours;
- ride on 3 different days;
- complete a Sweet Spot workout;
- complete a Threshold or VO2 Max workout;
- finish any route;
- reach 2 summits from their foot.

The amounts SHALL be fixed per goal and the same for every rider.

#### Scenario: Distance goal
- **WHEN** stage 1 is "ride 100 km" and the rider rides 40, 35 and 30 km after day 1
- **THEN** stage 1 is done after the third ride

### Requirement: Catch-up week
From day 22 to the end of the month, the Progress tab SHALL say it is the catch-up week, so a rider can still finish stages they missed. No stage SHALL open or close during the catch-up week.

#### Scenario: Late start
- **WHEN** a rider does nothing until 23 March, then finishes all three stages by 31 March
- **THEN** the March mission is complete

### Requirement: Monthly medal
Finishing all three stages of a month SHALL earn a medal with that month and year on it, kept for every month completed, the same month of another year included.

#### Scenario: Same month twice
- **WHEN** the rider completes the March 2027 and March 2028 missions
- **THEN** the Progress tab shows one medal for each

### Requirement: Monthly jersey
Finishing all three stages of a month SHALL unlock that month's jersey colour, one of 12 colours, one per calendar month. It SHALL be named after the month and year it was first earned. A month not finished by its end SHALL stay unfinished: there SHALL be no way to complete it afterwards.

#### Scenario: Earning the jersey
- **WHEN** the rider finishes the third stage of March
- **THEN** the report shows "March mission complete" and the March jersey colour becomes available in My rider

#### Scenario: Month over
- **WHEN** April starts with 2 of 3 March stages done
- **THEN** March stays at 2 of 3 and the April mission begins
