class_name SimulatedTrainer
extends Node
## Trainer for development, demos and riding without hardware. effort is the pretend rider's cadence in rpm,
## set by the ride screen's harder/easier keys (RideKeys) and Your effort buttons. Power comes from the command:
## the ERG target, or what the road needs at the speed this cadence gives in the gear. It has no flywheel, so the
## service gives it the gear and the plain road grade instead of a grade adjusted for the gear.

signal state_changed
signal failed(message: String)

const EFFORT_STEP := 5
const MAX_CADENCE := 150

var display_name := "Simulated trainer"
var controllable := true
var state := "connected"
var effort := 0
## Set by the service before each simulation command.
var gear := 1
var mass_kg := 84.0
var values := {"power": 0, "cadence": 0, "speed": null}
var _erg = null
var _grade := 0.0


func kind_label() -> String:
	return "simulated, controllable"


func set_erg(watts: int) -> void:
	_erg = watts
	_update()


func set_simulation(grade_pct: float, _wind_mps: float) -> void:
	_erg = null
	_grade = grade_pct
	_update()


func add_effort(rpm: int) -> void:
	effort = clampi(effort + rpm, 0, MAX_CADENCE)
	_update()


func _update() -> void:
	var pedalling := effort > 0
	var power: int = _erg if _erg != null else TrainerService.gear_watts(gear, effort, mass_kg, _grade)
	values = {"power": power if pedalling else 0, "cadence": effort, "speed": null}
