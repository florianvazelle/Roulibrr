# free-ride Specification

## Purpose

Lets the rider ride a route in a stylized 3D world, where speed follows real cycling physics and the trainer feels the road gradient through simulation mode.

## Requirements

### Requirement: Speed from physics
During a free ride, a real road ride and a workout, speed SHALL come from the rider's real power, total mass (the profile's rider weight plus the weight of the bike chosen in My rider), the full road grade (not scaled by the grade difficulty), rolling resistance and air drag, with acceleration (no instant speed changes). This SHALL also apply to power-only sources and while ERG is on.

#### Scenario: Climbing is slower
- **WHEN** the rider holds 200 W on a 0 % section and then on an 8 % section
- **THEN** the settled speed on the 8 % section is less than half of the flat speed

#### Scenario: Gradual acceleration
- **WHEN** the rider goes from 0 to 300 W on the flat
- **THEN** speed increases over several seconds rather than jumping to its final value

#### Scenario: Workout hills slow the avatar only
- **WHEN** a workout holds 200 W in ERG and the road goes from 0 % to 6 %
- **THEN** the avatar slows down while the trainer keeps the 200 W target

#### Scenario: Lighter rider climbs faster
- **WHEN** a 60 kg rider and a 100 kg rider on the generic bike each hold 250 W on a 6 % climb
- **THEN** the 60 kg rider's settled speed is higher

### Requirement: Road grade to the trainer
During a free ride or a real road ride, the system SHALL keep the grade at the rider's position, scaled as in `trainer-control`, as the road the trainer feels, and while ERG is off SHALL send it as a simulation grade, adjusted for the gear while gears are in use. It SHALL never send a power target on these rides unless the rider has turned ERG on. While the ride is paused or finished, and when the rider leaves it, the road sent SHALL be flat.

#### Scenario: On a climb
- **WHEN** the rider pedals on a 9 % section with the default 75 % difficulty and gears off
- **THEN** the trainer receives a grade of 6.75 %

#### Scenario: Climb on gears
- **WHEN** the rider holds a gear with ERG off and the road goes from 0 % to 9 %
- **THEN** the simulation grade sent rises and no power target is sent

#### Scenario: Paused on a climb
- **WHEN** the rider pauses on a 9 % section with gears off
- **THEN** the trainer receives a grade of 0 %

#### Scenario: Leaving the ride
- **WHEN** the rider ends a free ride on a climb and goes back to the menus
- **THEN** the trainer is left on a flat road, not on the last climb

### Requirement: Position and recording
The system SHALL move the rider along the route by the distance travelled, and SHALL record latitude, longitude and altitude for each sample, so exported activities show the route on a map. When the rider reaches the end of the route, the ride SHALL finish and show the summary.

#### Scenario: Map in the export
- **WHEN** a free ride is saved and exported as FIT
- **THEN** the records contain positions along the route

#### Scenario: End of the route
- **WHEN** the rider reaches the last point of the route
- **THEN** the user is told the route is complete and the ride summary is shown

### Requirement: Stylized world and route display
The system SHALL render the road around the rider with the ground following the road height and detailed, textured stylized scenery (see `world-scenery`), and SHALL show distance done and left, current grade, altitude and an elevation profile with the rider's position.

#### Scenario: HUD on a climb
- **WHEN** the rider is 3.2 km into a 15.2 km route on a 7.5 % section
- **THEN** the display shows 3.2 km done, 12.0 km left, 7.5 % and the rider's mark on the elevation profile

### Requirement: Camera views
During a ride in the 3D world, the V key and a Camera button on the HUD SHALL cycle the camera through far, close, side, first person, back and helicopter views, in that order, starting at far. The camera SHALL keep following the rider in every view. It SHALL turn smoothly with the road, with no jump where the route's points meet, and frame the rider the same way at any frame rate. Views behind or ahead of the rider SHALL follow the road through bends rather than cut across them. At night the rider's headlight SHALL stay on in every view, first person included.

#### Scenario: Cycling views
- **WHEN** the rider presses V twice from the start of a ride
- **THEN** the view goes from far to close to side, and the HUD names the view briefly

#### Scenario: Touch screen
- **WHEN** the rider taps the Camera button
- **THEN** the view changes exactly as with V

#### Scenario: Riding a bend
- **WHEN** the rider rides through a bend in any view
- **THEN** the rider's heading and the camera turn smoothly, with no snap every few metres

#### Scenario: Slow machine
- **WHEN** the same ride runs at 30 fps and at 60 fps in the far view
- **THEN** the rider appears the same size on screen

#### Scenario: Hairpin
- **WHEN** the rider rounds a hairpin in the far or close-up view
- **THEN** the camera stays above the road behind the rider instead of crossing the inside of the bend

#### Scenario: First person at night
- **WHEN** the rider rides at night in the first person view
- **THEN** the headlight still lights the road ahead

### Requirement: Time of day
Before the first pedal stroke of a ride in the 3D world, the rider SHALL be able to choose morning, golden hour or night with chips on the HUD. The sky, clouds, sun or moon, haze and light SHALL change together to match (see `sky-and-atmosphere`), the road and HUD SHALL stay readable at night, and the choice SHALL be remembered for the next ride.

#### Scenario: Night ride
- **WHEN** the rider picks Night before the first pedal stroke
- **THEN** the sky turns dark, the road around the rider stays visible, and the next ride starts at night

#### Scenario: Default
- **WHEN** the rider has never chosen
- **THEN** rides start in the morning

### Requirement: Road markings
In the 3D world the road SHALL show a continuous white line along each edge and a dashed white centre line, on routes and on the generated road alike. The lines SHALL follow the road through bends and slopes without gaps between samples, and SHALL be visible in every time of day.

#### Scenario: Straight road
- **WHEN** the rider looks ahead on a straight stretch in the far view
- **THEN** both edge lines and the dashed centre line are visible and continuous to the fog

#### Scenario: Night
- **WHEN** the rider rides at night
- **THEN** the lines near the rider are lit by the headlight and stand out from the asphalt

### Requirement: Asphalt surface
The road surface SHALL look like asphalt: a dark grey tint lighter than the night sky, with fine grain and occasional darker patches and repaired cracks, all of which stay steady (no shimmer or swimming) as the rider moves. Patches and cracks SHALL not repeat in a visible pattern along the road.

#### Scenario: Close-up view
- **WHEN** the rider switches to the close-up view while riding
- **THEN** the road shows a fine grain that moves with the road, not with the camera

#### Scenario: Long straight
- **WHEN** the rider rides a 2 km straight in the far view
- **THEN** the asphalt shows irregular patches and cracks with no regular repeat

### Requirement: Smooth road and ground shading
The road and the ground beside it SHALL be shaded smoothly across samples, so bends and changes of grade show no visible crease or band at sample boundaries.

#### Scenario: Long bend
- **WHEN** the rider rides a long, gentle bend on a sunny morning
- **THEN** the light on the road changes gradually through the bend, with no stripes every 10 m

### Requirement: No folded corners
On a corner tighter than the road's half-width, the road's inner edge and its edge line SHALL stop short of the corner's centre and SHALL never cross the centre line or the other edge. The route, the rider's position and the recording SHALL be unchanged.

#### Scenario: Hairpin
- **WHEN** a route has a hairpin with a turn radius under 3 m
- **THEN** the road at the hairpin is one continuous surface with no part folded over another, and the inner edge stays on its own side of the centre line

#### Scenario: Route data untouched
- **WHEN** the same GPX ride is recorded before and after this change
- **THEN** the recorded positions and distances are identical

### Requirement: ERG on a free ride
During a free ride or a real road ride on a controllable trainer, the rider SHALL be able to turn ERG on, so the trainer holds a target power whatever the road does, and off again. ERG SHALL be off at the start of every ride, including one continued after an interruption. Each time it is turned on, the target SHALL ease in from 50 % to 100 % over 6 seconds of pedalling, as in a workout.

#### Scenario: Holding power on a climb
- **WHEN** ERG holds 180 W and the road goes from 0 % to 8 %
- **THEN** the trainer keeps its 180 W target, receives no grade, and the avatar slows down

#### Scenario: Turned on while pedalling
- **WHEN** the rider pedals at 90 rpm and turns ERG on with a 180 W target
- **THEN** the trainer receives 90 W first and 180 W after 6 seconds

#### Scenario: Trainer without cadence
- **WHEN** the trainer reports power but no cadence and the rider pedals with ERG on at 180 W
- **THEN** the trainer receives 180 W after 6 seconds

#### Scenario: Next ride
- **WHEN** the rider ends a ride with ERG on and starts another free ride
- **THEN** ERG is off and the trainer follows the road

### Requirement: Starting target
When the rider turns ERG on during a free ride, the target SHALL be the average power of the last 30 recorded seconds. With less than 10 recorded seconds, or an average under 50 W, it SHALL be 60 % of FTP. It SHALL be rounded to 10 W and stay within the target limits.

#### Scenario: Riding along
- **WHEN** the rider has averaged 184 W over the last 30 seconds and turns ERG on
- **THEN** the target is 180 W

#### Scenario: Before the start
- **WHEN** a rider with an FTP of 200 W turns ERG on before the first pedal stroke
- **THEN** the target is 120 W

### Requirement: Changing the target
While ERG is on in a free ride, harder and easier SHALL change the target by 10 W, between 50 W and 1000 W. Quick repeats SHALL reach the trainer as the last target rather than one command per step.

#### Scenario: One step
- **WHEN** the target is 180 W and the rider presses + on the HUD
- **THEN** the target is 190 W and the trainer receives it

#### Scenario: Limits
- **WHEN** the target is 50 W and the rider presses −
- **THEN** the target stays 50 W

#### Scenario: Key held down
- **WHEN** the rider holds Up from 150 W to 250 W within half a second
- **THEN** the trainer receives 250 W within a second, without a command per step

### Requirement: ERG lets go when not recording
While ERG is on in a free ride and the ride is waiting to start, paused, auto-paused or finished, the trainer SHALL receive a flat road within a second and no target power. When recording starts or resumes, the same target SHALL ease in again. Leaving the ride SHALL end ERG and leave the trainer on a flat road.

#### Scenario: Paused
- **WHEN** the rider pauses a ride with ERG at 200 W
- **THEN** the trainer receives a grade of 0 % and no target power until the ride resumes

#### Scenario: Auto-pause and back
- **WHEN** the rider stops pedalling until the ride pauses by itself, then pedals again
- **THEN** the pedals are free, the ride resumes, and the trainer receives 100 W rising to 200 W over 6 seconds

#### Scenario: Leaving with ERG on
- **WHEN** the rider finishes a free ride with ERG on and goes back to the menus
- **THEN** the trainer is in simulation on a flat road

### Requirement: Back to the road grade
When the rider turns ERG off during a free ride, the trainer SHALL return to the road grade, and to the gear while virtual shifting is on, with any uphill grade rising from 0 % to its full value over 2 seconds.

#### Scenario: Turned off on a climb
- **WHEN** the rider turns ERG off while pedalling where the grade to send is 6 %
- **THEN** the grade sent is about 3 % after 1 second and 6 % after 2 seconds
