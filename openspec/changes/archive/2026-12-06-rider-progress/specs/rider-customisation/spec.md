# Spec Delta

## ADDED Requirements

### Requirement: Unlockable colours
Some jersey and bike colours SHALL be locked until earned: by reaching a level (levels 3, 5, 7, 10, 13, 16 and 20 each unlock one) or by finishing a monthly mission (12 monthly jersey colours). On My rider, a locked colour SHALL show with a lock and how to earn it, and SHALL not be selectable. Every colour that existed before this change SHALL stay free.

#### Scenario: Locked colour
- **WHEN** a level 4 rider looks at the jersey colours on My rider
- **THEN** the level 5 colour shows a lock and "Reach level 5", and choosing it does nothing

#### Scenario: Unlocked by level
- **WHEN** the rider reaches level 5
- **THEN** that colour can be chosen and saved like any other

### Requirement: Losing an unlock
If a colour in the saved look becomes locked again, for example after the ride that earned it is deleted, rides and the preview SHALL show that field's default colour, and the other choices SHALL be kept. The saved look SHALL keep the colour, so earning it again restores it.

#### Scenario: Deleted ride takes back a level
- **GIVEN** a rider wearing the level 5 jersey colour drops back to level 4 after deleting a ride
- **WHEN** they start a ride
- **THEN** the rider wears the default jersey colour, with the same pattern and other choices
