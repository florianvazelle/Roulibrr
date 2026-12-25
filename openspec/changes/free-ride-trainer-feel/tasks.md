# Tasks

Run the suite as `timeout 500 godot --headless -s tests/run_tests.gd > log 2>&1`, then check `grep -E "FAIL|failure" log` is empty.

## 1. Grade maths and protocol

- [x] 1.1 In `scripts/ble_protocol.gd`, make `trainer_grade` halve negative grades and clamp to ±`max_grade`, add `DEFAULT_MAX_GRADE := 15.0`, remove `MIN_TRAINER_GRADE`, and default `simulation()` to `RidePhysics.CRR` and `0.5 × AIR_DENSITY × CDA`. Update the cases in `tests/test_trainer.gd`: 8 % at 0.75 gives 6, -8 % gives -3, 30 % at 1.0 capped at 15 gives 15, the 7.2 % mass case, and `simulation(4.0)` ends in bytes 40, 20. Verify they pass.
- [x] 1.2 Add static `TrainerService.gear_grade(g, real_ratio, speed, mass_kg, grade_pct)` (design decision 1). Verify with tests at 84 kg and 50/17: a real ratio equal to the gear's returns the grade unchanged; at 4.5 % and 4 m/s, gears 14, 17 and 20 give about 3.13, 4.61 and 6.35 %; the next gear up is always higher on the flat at 9 m/s; results stay within -25 and 40 at 0 m/s and in gears 1 and 24.

## 2. Real gear and starting gear

- [x] 2.1 In `scripts/trainer_service.gd`, add `real_chainring` and `real_cog` (defaults 50 and 17; clamped to 20–60 and 9–40), `set_real_gear`, load and save, and `start_gear()` in place of `START_GEAR`; set `gear` from it on load and on change. Change the defaults to difficulty 0.75 and max grade 15. Verify with tests: starting gears 17, 15 and 19 for 50×17, 34×14 and 50×14; values survive a reload; out-of-range values are clamped; a file with 0.5 and 20 keeps both; a file without the new keys gives 50×17.
- [x] 2.2 Replace the other `START_GEAR` uses in `scripts/demo.gd` and `.claude/skills/design-canvas-sync/scripts/fake_trainer.gd`, and update tests that expect gear 12 at the start (`tests/test_trainer.gd`, `tests/ui_check.gd`: "17"). Verify `grep -rn START_GEAR --include=*.gd .` finds nothing and `just test` passes.

## 3. What is sent

- [x] 3.1 In `scripts/simulated_trainer.gd`, compute power from a `gear` and `mass_kg` set by the service, and have the service send it the scaled road grade without gear or freewheel (decision 8). Update its doc comment. Verify with tests: 90 rpm in gear 12 on the flat gives `gear_watts(12, 90, mass, 0)`, gear 13 gives more, ERG at 200 W and 70 rpm gives 200 W, and the hands-off demo test passes.
- [x] 3.2 In `_apply_mode`, send `gear_grade` as a simulation command for Bluetooth trainers with gears on, with or without cadence, and extend `set_road_grade` with the speed. Rewrite `test_virtual_shifting_drives_erg` for grades. Verify: no target power command is written in `SIMULATION`, shifting up raises the grade with cadence and without it, the switch off sends the scaled grade, and with a 75 kg trainer mass a 90 kg rider gets a higher grade than a 60 kg one in the same gear on 6 %. Replace the old rider-weight case on `gear_watts` only if it no longer holds.
- [x] 3.3 Add the freewheel share (decision 5). Verify with a faked clock: no pedalling on a climb sends 0 %, half the grade 1 s after pedalling starts, all of it after 2 s; a descent is unchanged; 0 rpm with 25 W is coasting; 0 rpm with 60 W is not; 100 W with no cadence is pedalling; a silent trainer is coasting.
- [x] 3.4 Apply the send timing (decision 6). Verify with a faked clock: 10 s of `set_road_grade` on a steady road writes about 10 commands, five quick shifts write at most two and the last is the final gear's, `_process` alone for 10 s repeats nothing, and the existing ERG tests pass unchanged.
- [x] 3.5 In `scripts/ble_device.gd`, report a rejected op once until it succeeds. Verify with a test: three rejections of 0x11 emit one `failed`, then a success and another rejection emit a second.

## 4. The ride

- [x] 4.1 In `scenes/free_ride_world.gd`, pass `speed` to `set_road_grade`, a grade of 0 while paused or finished, and call `set_road_grade(0.0)` in `_exit_tree`. Verify with a scripted ride on Alpe d'Huez with a fake Bluetooth backend (`Demo.active = false`, recorder and climb bests under `user://tests/`): the grade follows the climb, pausing sends a flat road, leaving the ride sends a flat road, and no target power is written.
- [x] 4.2 Check the debug view during that ride. Verify in `tests/ui_check.gd` that F3 on a free ride shows the gear and a sent grade.

## 5. Settings, texts and docs

- [x] 5.1 In `scenes/devices_screen.gd`, add "Chainring" and "Cog" sliders under the Virtual shifting switch, shown only while it is on, with one hint: set the gear your bike stays in on the trainer, 14 teeth for a Zwift Cog. Refresh the card when the switch changes. Add all 7 languages to `assets/i18n/strings.csv`, using its existing terms, and run `godot --headless --import`. Verify `test_language.gd` passes and `menu-screenshots` of Devices with the simulated trainer shows no overflow at 800×480 in English and French, with the switch on and off.
- [x] 5.2 In the README's Devices list, say that virtual shifting is set from the bike's real gear. Verify the README renders.

## 6. Integration

- [ ] 6.1 Run `just test` and `openspec validate free-ride-trainer-feel --strict`. Verify both pass.
- [ ] 6.2 Ride a real FTMS trainer (needs the rider): a flat, a climb, a descent, shifts up and down, a stop on the climb and a pause. Verify with F3 that grades are sent, that gears change the feel without lag, and that the pedals free up when stopping.

## Workflow follow-up

- Update the website's user guide (`content/docs.md` in the website repo): the real gear settings beside Virtual shifting, and the gear number in the ride screen if its screenshot is retaken.
