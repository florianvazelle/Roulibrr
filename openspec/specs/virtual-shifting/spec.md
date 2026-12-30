# virtual-shifting Specification

## Purpose

Makes a single-speed drivetrain such as Zwift Cog feel geared on route rides: the app keeps a virtual gear and turns gear, cadence and road into the resistance the trainer holds.

## Requirements

### Requirement: Virtual shifting setting
The devices screen SHALL offer a Virtual shifting switch, on by default, shown only while a controllable trainer (an FTMS trainer or the simulated trainer) is connected, and stored per profile under a new key so a value saved by older builds is ignored. A Zwift Cog cannot be detected over Bluetooth, so compatibility SHALL be judged from the trainer alone.

#### Scenario: Off by default
- **WHEN** no controllable trainer is connected (none, or only a power meter)
- **THEN** the devices screen shows no Virtual shifting switch and no gear is in use

#### Scenario: Turned on
- **WHEN** the rider turns the switch back on after turning it off, and starts a free ride with an FTMS trainer
- **THEN** the HUD shows a gear and the grade the trainer receives follows that gear

#### Scenario: Saved by an older build
- **WHEN** the settings file holds `virtual_shifting: false` from an older build and an FTMS trainer is connected
- **THEN** the switch is on

### Requirement: Gear table
The system SHALL offer 24 virtual gears, with gear ratios rising progressively from 0.75 (gear 1) to 5.49 (gear 24), and SHALL start each session in the gear whose ratio is closest to the real gear's. Shifting past gear 1 or gear 24 SHALL keep the gear unchanged.

#### Scenario: Top gear
- **WHEN** the rider is in gear 24 and shifts up
- **THEN** the gear stays 24

#### Scenario: Ratios
- **WHEN** the gear table is read
- **THEN** gear 1 is 0.75, gear 24 is 5.49 and every gear is higher than the one before

#### Scenario: Starting gear
- **WHEN** a session starts with the default 50×17 real gear
- **THEN** the gear is 17

### Requirement: Gear to resistance
While gears are in use, the system SHALL send the trainer a simulation grade, never a power target. The grade SHALL make the trainer push back with the force the road needs at the speed the virtual gear gives, multiplied by the virtual gear's ratio over the real gear's ratio, given that the flywheel turns at the speed the real gear gives. That speed SHALL come from the trainer's own speed, or from the ride's while the trainer sends none, so a shift is felt at once. It SHALL start from the scaled road grade, use the rider weight plus the chosen bike's weight, need no cadence, and be clamped to -25 % and 40 %.

#### Scenario: Harder gear
- **WHEN** the rider rides on a flat road and shifts up one gear
- **THEN** the grade sent rises

#### Scenario: Climbing
- **WHEN** the rider holds the same gear and the road goes from 0 % to 6 %
- **THEN** the grade sent rises

#### Scenario: Heavier rider
- **WHEN** the trainer mass is set to 75 kg and two riders of 60 kg and 90 kg hold the same gear at the same speed on a 6 % climb
- **THEN** the 90 kg rider's trainer receives a higher grade

#### Scenario: Same gear as the bike
- **WHEN** the virtual gear's ratio equals the real gear's
- **THEN** the grade sent is the scaled road grade

#### Scenario: No cadence
- **WHEN** the trainer reports power but no cadence and the rider shifts up on a climb
- **THEN** the grade sent rises

#### Scenario: Very hard gear on a steep climb
- **WHEN** the grade worked out for the gear is above 40 %
- **THEN** the trainer receives 40 %

### Requirement: Shifting
The rider SHALL be able to shift with a paired controller's shift buttons, with the Up and Page Up (harder) and Down and Page Down (easier) keys, and with − and + gear buttons on the HUD.

#### Scenario: Keyboard shifting
- **WHEN** gears are in use and the rider presses Page Up
- **THEN** the gear goes up by one and the HUD shows it

#### Scenario: Click shifting
- **WHEN** gears are in use and the rider presses shift-up on a Zwift Click
- **THEN** the gear goes up by one

### Requirement: Gear on the HUD
Whenever gears are in use, the HUD SHALL show the current gear out of 24 with its − and + gear buttons and a bar per gear, the gear in use highlighted. The gear SHALL be hidden while gears are not in use.

#### Scenario: Gear shown
- **WHEN** a free ride or real road ride starts with a controllable trainer and the default real gear
- **THEN** the HUD reads "Gear 17/24"

#### Scenario: Gear follows the workout ERG switch
- **WHEN** the rider turns ERG off during a workout block
- **THEN** the HUD shows the gear in place of the workout intensity, and turning ERG back on hides it again

### Requirement: When gears are in use
Virtual gears SHALL be in use whenever the Virtual shifting switch is on, a controllable trainer (a connected FTMS trainer or the simulated trainer) is in use and ERG is off: on every free ride and real road ride while its ERG switch is off, and in a workout while its ERG switch is off or during a free ride or on-feel block. They SHALL NOT be in use with a power-only source, with no trainer, while ERG is on, or while the switch is off.

#### Scenario: First free ride
- **WHEN** the app starts for the first time with an FTMS trainer connected and the rider starts a free ride
- **THEN** the HUD shows "Gear 17/24" and the trainer receives simulation grades that follow the gear

#### Scenario: Real road
- **WHEN** the rider starts a real road ride with a controllable trainer
- **THEN** gears are in use

#### Scenario: Workout with ERG on
- **WHEN** a workout block with a target runs with ERG on
- **THEN** gears are not in use and the trainer holds the block target

#### Scenario: Free ride with ERG on
- **WHEN** the rider turns ERG on during a free ride
- **THEN** gears are not in use and no gear is shown, and turning ERG off brings back the same gear

#### Scenario: Power meter only
- **WHEN** the trainer slot holds a power-only source
- **THEN** gears are not in use and no gear is shown

#### Scenario: Switch turned off
- **WHEN** the rider has turned Virtual shifting off and starts a free ride with an FTMS trainer
- **THEN** no gear is shown and the trainer receives the scaled road grade as a simulation command

### Requirement: Virtual shifting on the home screen
While the Virtual shifting switch is on and a controllable trainer is connected, the trainer's row in the home screen's checklist card SHALL show a cassette icon, in small and large windows alike, with "Virtual shifting" in the devices button's tooltip. With the switch off, no controllable trainer, or a power-only source, the card SHALL NOT show it.

#### Scenario: Trainer connected
- **WHEN** an FTMS trainer is connected and the switch is on
- **THEN** the trainer's row on the home screen shows the cassette icon, in an 800×480 window too

#### Scenario: Power meter only
- **WHEN** only a power meter is connected
- **THEN** the card shows no cassette icon

#### Scenario: Switch off
- **WHEN** the rider turns the switch off on the Devices screen and returns home
- **THEN** the card no longer shows the cassette icon

### Requirement: Real gear measured
Once per trainer connection, when 10 readings in a row of the trainer's speed and cadence agree, the system SHALL compare the gear they show with the real gear setting. When they differ by 10 % or more it SHALL set the cog to match, keep it in the settings, and move the virtual gear along so the resistance does not jump. A later change by the rider SHALL stay until the next connection.

#### Scenario: Wrong setting
- **WHEN** the real gear is set to 50×10 and the rider holds 95 rpm at 28.5 km/h
- **THEN** the cog becomes 21, and the rider has gears left to shift up

### Requirement: Real gear setting
While the Virtual shifting switch is shown and on, the devices screen SHALL let the rider set the real gear the bike stays in on the trainer: chainring teeth (20–60, default 50) and cog teeth (9–40, default 17), stored per profile. Changing either SHALL move the current gear to the starting gear for the new real gear.

#### Scenario: Zwift Cog
- **WHEN** the rider sets a 34-tooth chainring and a 14-tooth cog
- **THEN** both are kept after a restart and the next ride starts in gear 15

#### Scenario: Older settings file
- **WHEN** the settings file has no real gear
- **THEN** the real gear is 50×17

#### Scenario: Switch off
- **WHEN** Virtual shifting is off
- **THEN** the chainring and cog settings are not shown
