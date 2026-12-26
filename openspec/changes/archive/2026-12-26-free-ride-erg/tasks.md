# Tasks

Run the suite as `timeout 500 godot --headless -s tests/run_tests.gd > log 2>&1`, then check `grep -E "FAIL|failure" log` is empty.

## 1. Before starting

- [x] 1.1 Compare this change's MODIFIED requirements with `openspec/specs/` and with the deltas of `free-ride-trainer-feel`, `sensor-merging` and `controller-actions`, and carry over any wording they changed. Verify each MODIFIED block differs from its current text only by free ride ERG, and by the sentences design.md says were moved.

## 2. Service

- [x] 2.1 In `scripts/trainer_service.gd`, add static `free_erg_start(recent, ftp)` (design decision 2). Verify in `tests/test_trainer.gd`: 30 samples of 184 W give 180; only the last 30 count; nulls are left out; 5 samples at 300 W with FTP 200 give 120; a mean of 20 W with FTP 200 gives 120; an empty list with FTP 60 gives 50; a mean of 1500 W gives 1000.
- [x] 2.2 Add `free_erg`, `hold_power`, `release_power` and `step_erg`, and clear the flag in `set_mode` (decisions 1, 3, 6 and 7). Verify with the fake backend and a faked clock: pedalling at 90 rpm, `hold_power` sends half the target, then all of it after 6 s, also the second time it is turned on; `set_road_grade` and `shift` send nothing while on; a step adds 10 W; steps stop at 50 and 1000 W; ten quick steps write at most two commands and the last is the final target; `set_mode` of either kind clears the flag; with gears off, `release_power` where the grade to send is 6 % sends 0 %, about half the grade after 1 s and all of it after 2 s.
- [x] 2.3 In the ERG branch of `_apply_mode`, send a flat road while `free_erg` and the ride is not recording (decision 4), and use power for a missing cadence with `free_erg` (decision 8). Verify with a `RideRecorder` set as the service's recorder: idle, paused, auto-paused and finished each send `simulation(0.0)` once and no target; resuming sends half the target, then all of it after 6 s; a trainer with power and no cadence gets the full target after 6 s. Verify a paused workout (`set_mode(ERG)` without the flag) still sends its target, and that `test_erg_ramp_from_standstill` and `tests/test_workouts.gd` pass unchanged.

## 3. Keys, controllers and HUD

- [x] 3.1 In `scripts/ride_keys.gd`, return `"erg"` from `target` (decision 9) and update its comments. Verify in `tests/test_trainer.gd`: `"erg"` on a real and on the simulated trainer with `free_erg`; `""` when the trainer has disconnected; `apply` reaches the HUD callback and leaves the simulated effort alone; the existing workout cases pass unchanged.
- [x] 3.2 In `scripts/hud_format.gd`, give `adjust_parts("erg", 180)` as "Target", "180", "W", and add "Target" to `assets/i18n/strings.csv` in every language column with the words already used for targets (fr Cible, de Ziel, es Objetivo, it Obiettivo, pt Alvo, nl Doel). Run `godot --headless --import`. Verify the updated case in `tests/test_layout.gd` and `tests/test_language.gd` pass.
- [x] 3.3 In `scenes/ride_screen.gd`, build the switch for free rides, connect it, show the target in the pair and beside the power, step it from `_trainer_side`, and let go in `_exit_tree` (decisions 5 and 9). Verify in `tests/ui_check.gd` (replacing "a free ride has no ERG switch"): the switch is there and off; hidden with no trainer or a power-only one, and back when a controllable one connects; on, the pair reads "Target" with no gear ladder and "/ N W" shows by the power; Up, a controller's harder button (`Trainer.control_pressed`) and the + button each add 10 W; pausing keeps the target shown and sends a flat road; off, "Gear 17/24" is back; freeing the HUD with ERG on leaves the trainer in simulation with a road grade of 0; a new ride starts with it off. The workout checks pass unchanged.
- [x] 3.4 Extend `tests/hud_fit_check.gd`: for the free and climb rides at both sizes, turn ERG on at 1000 W with a heart rate shown and measure, and at the small size measure again with "More" open, also before the start. Verify the check exits 0.
- [x] 3.5 Check the look with the `world-screenshots` skill (`--hud=1`, ERG turned on for the shot) and the small-window HUD at 800×480, in English and French. Verify the switch, the target pair and the target by the power are readable, and nothing overlaps.

## 4. Docs

- [x] 4.1 In the README, say that ERG also works on free rides, with a target changed in 10 W steps. Verify the README renders.

## 5. Integration

- [x] 5.1 Run `just test` and `openspec validate free-ride-erg --strict`. Verify both pass.
- [ ] 5.2 **Needs real hardware and the rider**: ride a hilly route on an FTMS trainer. Turn ERG on while pedalling, change the target from the HUD, the keys and a controller, climb, stop until it auto-pauses, resume, pause by hand, turn ERG off on a climb, and leave with it on. Verify with F3 and by feel that the watts hold on the climb, the pedals are free while paused, the target eases in, the hill eases back, and nothing is held after leaving.

## Workflow follow-up

- Archive `free-ride-trainer-feel` before this change.
- Update the website's user guide (`content/docs.md` in the website repo): the ERG switch on free rides.
