# Running Rogue Documentation

- Lua files: `23`
- Top-level functions: `132`
- Requires: `22`

## Files

- [`RealWorldRecords.lua`](#realworldrecords-lua) - 0 functions
- [`Run.lua`](#run-lua) - 8 functions
- [`RunDatasets.lua`](#rundatasets-lua) - 15 functions
- [`RunDatasetsGrapher.lua`](#rundatasetsgrapher-lua) - 6 functions
- [`RunJobManager.lua`](#runjobmanager-lua) - 11 functions
- [`Terrain.lua`](#terrain-lua) - 8 functions
- [`conf.lua`](#conf-lua) - 1 functions
- [`graphing/Grapher.lua`](#graphing-grapher-lua) - 7 functions
- [`graphing/IndexSeries.lua`](#graphing-indexseries-lua) - 2 functions
- [`graphing/Utils.lua`](#graphing-utils-lua) - 1 functions
- [`graphing/XYSeries.lua`](#graphing-xyseries-lua) - 2 functions
- [`main.lua`](#main-lua) - 7 functions
- [`runner/NameMaker.lua`](#runner-namemaker-lua) - 9 functions
- [`runner/Runner.lua`](#runner-runner-lua) - 6 functions
- [`runner/RunnerBrain.lua`](#runner-runnerbrain-lua) - 8 functions
- [`runner/RunnerFatigue.lua`](#runner-runnerfatigue-lua) - 6 functions
- [`runner/RunnerMetabolism.lua`](#runner-runnermetabolism-lua) - 2 functions
- [`runner/RunnerPhysics.lua`](#runner-runnerphysics-lua) - 4 functions
- [`runner/RunnerPulmonary.lua`](#runner-runnerpulmonary-lua) - 6 functions
- [`ui/Slider.lua`](#ui-slider-lua) - 14 functions
- [`utils/HistoryBuffer.lua`](#utils-historybuffer-lua) - 4 functions
- [`utils/MathUtils.lua`](#utils-mathutils-lua) - 1 functions
- [`utils/PID.lua`](#utils-pid-lua) - 4 functions

## RealWorldRecords.lua

## Run.lua

This class represents a running event, which includes the terrain, the runners, and the logic for updating their positions and times based on their speeds and the passage of time.

### Functions

#### `Run.new(terrain, distance)` - global
Create a new running event with a specified terrain configuration.
Inputs:
terrain - Terrain model used to determine grade and environmental effects during the run.
Outputs / Returns:
A new Run instance with the given terrain and default parameters.
Use a negative distance to create an infinite run that never finishes.

#### `Run:add_runner(runner)` - global, method
Registers a runner in the event so they can participate in the simulation.
Inputs:
runner - Runner instance to include in the run.

#### `Run:get_runners_by_position()` - global, method
Determines the current ordering of runners based on distance traveled in the run.
Inputs: None.
Returns: List of runner entries sorted by distance_m (meters) in descending order, with the leading runner first.

#### `Run:update(dt)` - global, method
Updates the positions and times of the runners based on their speeds, the terrain grade, and the passage of time.
Inputs:
dt - Time delta in seconds since the last update.
Side Effects:
Modifies the distance_m and time fields of each runner entry.

#### `Run:finish()` - global, method
Advances the simulation until all runners finish the race.
Uses a fixed timestep loop for stability, with a smaller final step to reduce overshoot.
Inputs: None.
Side Effects:
Calls update(dt) repeatedly, modifying run time and runner state.
Raises an error if max_steps is exceeded (e.g., a runner cannot finish).

#### `Run:is_finished()` - global, method
Checks if all runners have finished the race
Returns: true if all runners have distance_m >= self.distance_m, false otherwise

#### `Run:get_progress()` - global, method
Computes the progress of the run as a percentage of the total distance.
Returns: the distance the trailing runner has covered as a percentage of the total race distance

#### `Run:get_fixed_dt()` - global, method

## RunDatasets.lua

RunDatasets.lua

Builds and owns graph-ready datasets for runner simulations and
real-world running records.

Dataset shape:
{
throttle = throttle_or_label,
color = { r, g, b, a },
samples = {
{
distance = ...,
time = ...,
speed = ...,
normalized_speed = ...,
average_speed = ...,
normalized_average_speed = ...,
}
}
}

### Requires

`graphing/Utils`, `RunDatasetsGrapher`

### Functions

#### `RunDatasets.new(config)` - global

#### `RunDatasets:set_run_job_manager(run_job_manager)` - global, method

#### `RunDatasets:set_throttles(throttles)` - global, method

#### `RunDatasets:set_records(records)` - global, method

#### `RunDatasets:get_average_max_speed_from_results()` - global, method

#### `RunDatasets:build_from_live_results()` - global, method

#### `RunDatasets.interpolate_metric_at_distance(samples, target_distance, metric_key)` - global

#### `RunDatasets.get_max_available_distance(datasets)` - global

#### `RunDatasets:build_speed_envelope_dataset(step_distance, source_datasets)` - global, method

#### `record_first_crossings(samples, throttle, step_distance, winners_by_bucket)` - local

#### `RunDatasets:build_fastest_throttle_dataset(step_distance, source_datasets)` - global, method

#### `RunDatasets:build_from_records()` - global, method

#### `RunDatasets:refresh()` - global, method

#### `RunDatasets:get_axis_ranges(datasets, x_metric, y_metric, options)` - global, method

#### `RunDatasets:draw_graph(datasets, x_metric, y_metric, layout, ranges_override, options)` - global, method

## RunDatasetsGrapher.lua

This module provides functions for graphing run metrics like time and speed over distance, using the Grapher module.
Example usage:
RunMetricsGrapher.draw_metric_graph(datasets, "time", GRAPH_LAYOUT.time, time_ranges)
RunMetricsGrapher.draw_metric_graph(datasets, "speed", GRAPH_LAYOUT.speed, speed_ranges)

TODO: Add support for drawing points on the graph

### Requires

`Graphing/XYSeries`, `Graphing/Grapher`

### Functions

#### `RunMetricsGrapher.padded_range(min_v, max_v, default_min, default_max)` - global
Returns a padded range for the given min and max values.
If the values are infinite, returns the default range.
If the values are equal, pads them by 1 unit on either side.

#### `RunMetricsGrapher.get_metric_ranges(datasets, metric)` - global
Computes the min and max x and y values across all datasets for the given metric.

#### `RunMetricsGrapher.draw_series(points, layout, color, ranges, graph_options)` - global
Draws a series of points on the graph with the given layout, color, and ranges.

#### `RunMetricsGrapher.build_points(dataset, x_metric, y_metric, options)` - global
Builds a list of points for the given dataset and metrics, with optional sorting by x value.

#### `RunMetricsGrapher.get_axis_ranges(datasets, x_metric, y_metric, options)` - global
Computes the axis ranges for the given datasets and metrics, with optional padding.

#### `RunMetricsGrapher.draw_graph(datasets, x_metric, y_metric, layout, ranges_override, options)` - global
Draws a graph of the given datasets for the specified x and y metrics, using the provided layout and ranges.

## RunJobManager.lua

### Requires

`Run`

### Functions

#### `RunJobManager.new(config)` - global

#### `RunJobManager:reset()` - global, method

#### `RunJobManager:create_run(throttle, throttle_index)` - global, method

#### `RunJobManager:record_sample(run_state)` - global, method

#### `RunJobManager:update(dt)` - global, method

#### `RunJobManager:get_results_for_throttle(throttle)` - global, method

#### `RunJobManager:get_all_results_by_throttle()` - global, method

#### `RunJobManager:get_active_throttle()` - global, method

#### `RunJobManager:get_active_checkpoint_distance()` - global, method

#### `RunJobManager:get_active_progress()` - global, method

#### `RunJobManager:is_complete()` - global, method

## Terrain.lua

### Functions

#### `Terrain.new(period_m, max_height_m)` - global
This class represents the terrain of the game, which is a sine wave with a specified period and maximum height. It also handles the camera position and drawing the terrain and runners on the screen.

#### `Terrain:get_height(distance_m)` - global, method
Calculates the height of the terrain at a given distance in meters, based on a sine wave function

#### `Terrain:sine_terrain(distance_m)` - global, method

#### `Terrain:sloped_terrain(distance_m)` - global, method
Calculates the height of the terrain at a given distance in meters, based on a linear function with a specified grade

#### `Terrain:get_grade(distance_m)` - global, method
Calculates the grade (slope) of the terrain at a given distance in meters by using a numerical approximation of the derivative of the height function

#### `Terrain:world_to_screen(distance_m, height_m)` - global, method
Converts world coordinates (distance in meters and height in meters) to screen coordinates (x and y in pixels) based on the camera position and view width

#### `Terrain:screen_to_distance(x)` - global, method
Converts screen coordinates (x in pixels) to world distance in meters based on the camera position and view width

#### `Terrain:draw(run)` - global, method
Draws the terrain and the runners on the screen by sampling the terrain height at regular intervals across the width of the screen and drawing a line, as well as drawing circles for each runner based on their distance and the terrain height at that distance

## conf.lua

Configures core settings for the LÖVE engine before the game starts.
Enables the console.

### Functions

#### `love.conf(config)` - global

## graphing/Grapher.lua

Draws line graphs for indexed values or explicit x/y point series.
Provides a graph view plus two series types that expose a common iterator API.

### Functions

#### `is_valid_series(series)` - local
Returns true when the value looks like a drawable series.

#### `Grapher.new(series, opts)` - global
Creates a graph that draws the given series.

opts may include:
show_points: boolean
point_radius: number
point_mode: "fill" or "line"

#### `Grapher:setSeries(series)` - global, method
Replaces the graph series and returns the graph.

#### `clamp(v, lo, hi)` - local
Clamps a number to the inclusive range between lo and hi.

#### `Grapher:setPointRadius(radius)` - global, method

#### `Grapher:setPointMode(mode)` - global, method

#### `Grapher:draw(pos, color, ranges, opts)` - global, method
Draws the current series inside the given rectangle.

pos is {x, y, width, height}.
color is {r, g, b, a}.
ranges optionally provides {min_x, max_x, min_y, max_y}.
opts optionally provides per-draw overrides:
show_points: boolean
point_radius: number
point_mode: "fill" or "line"

## graphing/IndexSeries.lua

### Functions

#### `IndexSeries.new(values)` - global
Creates a series that uses array indices as x values.

#### `IndexSeries:iter()` - global, method
Returns an iterator that yields index and value pairs.

## graphing/Utils.lua

### Functions

#### `Utils.HSV(h, s, v)` - global
Converts HSV color values to RGB.

h, s, v are expected in the range [0, 1].
Returns r, g, b in the range [0, 1].

## graphing/XYSeries.lua

### Functions

#### `XYSeries.new(points)` - global
Creates a series from an array of {x, y} points.

#### `XYSeries:iter()` - global, method
Returns an iterator that yields x and y pairs from the point list.

## main.lua

Main entry point for the runner simulation and visualization.

Sets up terrain, runner configurations, parameter sliders, and manages
simulation jobs across multiple throttle levels. Renders performance
graphs (distance vs time) and interactive UI controls.

### Requires

`runner/Runner`, `Terrain`, `graphing/Grapher`, `ui/Slider`, `runner/RunnerFatigue`, `RunJobManager`, `RealWorldRecords`, `RunDatasets`

### Functions

#### `create_elite_runner(throttle)` - local
Creates a copy of elite runner parameters and returns a runner instance
configured with the given throttle value.

#### `love.load()` - global
Initializes the simulation state, terrain, UI sliders, and job manager.

#### `love.update(dt)` - global
Updates UI sliders and simulation jobs.
Resets simulation jobs when any slider value changes.

#### `love.mousepressed(x, y, button)` - global
Forwards mouse press events to all sliders.

#### `love.mousereleased(x, y, button)` - global
Forwards mouse release events to all sliders.

#### `draw_sliders()` - local
Draws all UI sliders.

#### `love.draw()` - global
Renders the frame, including graphs and UI elements.

## runner/NameMaker.lua

### Functions

#### `isVowel(char)` - local

#### `NameMaker.weightedRandom(list)` - global

#### `NameMaker.capitalize(str)` - global

#### `NameMaker.joinParts(a, b)` - global

#### `NameMaker.buildName(pattern)` - global

#### `NameMaker.generateFirstName()` - global

#### `NameMaker.generateLastName()` - global

#### `NameMaker.pickWeightedPattern(patterns, weights)` - global

#### `NameMaker.generateName()` - global

## runner/Runner.lua

This class represents one runner.

### Requires

`runner/RunnerFatigue`, `runner/RunnerPhysics`, `runner/RunnerMetabolism`, `runner/RunnerPulmonary`, `runner/NameMaker`, `utils/HistoryBuffer`, `runner/RunnerBrain`

### Functions

#### `Runner.new(params)` - global
Creates and initializes a runner entity with physiological, performance,
and biomechanical parameters used by the simulation.
Inputs:
params (table, optional) - Overrides for runner configuration values:
mass_kg (kg)
baseline_loss_n_per_kg (J/kg/m) - cost of transport
mechanical_efficiency (ratio)
pmax_w_fresh (W)
w_prime_total (J)
critical_power_w (W)
resting_power_w (W)
stomach_kcal (kcal)
blood_kcal (kcal)
vo2_rest_mlkgmin (ml/kg/min)
vo2max_mlkgmin (ml/kg/min)
hr_rest_bpm (beats/min)
hr_max_bpm (beats/min)
Returns:
Runner - Initialized runner instance ready for simulation.
Notes:
- If params is not provided, default values will be used for all parameters.

#### `Runner:reset()` - global, method
Restores the runner to its initial simulation state and reinitializes
all physiological and physics sub-models.

#### `Runner.random()` - global
Generates a runner with randomized physiological and performance
characteristics within typical human ranges for the simulation.
Returns:
Runner - Newly created runner instance with randomized parameters.
Notes:
Randomized quantities include mass (kg), running cost of transport
(J/kg/m), mechanical efficiency (ratio), power parameters (W, J),
aerobic capacity (ml/kg/min), and heart rate limits (beats/min).

#### `Runner.elite_sprinter(override_params)` - global

#### `Runner:update(dt, grade, wind_mps)` - global, method

#### `Runner:draw_debug(x, y)` - global, method

## runner/RunnerBrain.lua

### Requires

`utils/PID`, `utils/MathUtils`

### Functions

#### `RunnerBrain.new(config)` - global

#### `RunnerBrain:reset()` - global, method

#### `RunnerBrain:set_fixed_throttle(throttle)` - global, method

#### `RunnerBrain:set_target_speed_mps(speed_mps)` - global, method

#### `RunnerBrain:get_throttle()` - global, method

#### `RunnerBrain:get_strategy()` - global, method

#### `RunnerBrain:update(dt, sensors)` - global, method

#### `RunnerBrain:update_target_speed(dt, sensors)` - global, method

## runner/RunnerFatigue.lua

This is a Lua implementation of the W'BAL-INT model from Skiba et al. 2012, which tracks the balance of W' (anaerobic work capacity) over time based on power output relative to critical power. The model accounts for both expenditure of W' when power is above critical power and recovery of W' at all times, using an exponential recovery function with a time constant that depends on the current power output.

### Functions

#### `SkibaWPrime.new(config)` - global

#### `recovery_tau(critical_power_w, power_w)` - local
Helper function to calculate the recovery time constant tau based on the current power output relative to critical power, using the exponential formula from Skiba et al. 2012. The time constant tau determines how quickly W' recovers when the power output is below critical power.

#### `SkibaWPrime:update(dt_s, power_w)` - global, method
Updates the W' balance based on the current power output and the passage of time.

#### `SkibaWPrime:get_balance_fraction()` - global, method
Returns the current W' balance as a fraction of total capacity (between 0 and 1).

#### `SkibaWPrime:get_freshness()` - global, method
Returns the current W' balance as a fraction of total capacity (between 0 and 1), which can be interpreted as the "freshness" of the runner's anaerobic energy reserve.

#### `SkibaWPrime:reset()` - global, method
Resets the W' balance to full capacity and clears all expenditure history, effectively "refilling" the runner's anaerobic energy reserve and marking them as not exhausted.

## runner/RunnerMetabolism.lua

### Functions

#### `RunnerMetabolism.new(config)` - global
This class models the metabolism of a runner, including energy storage and expenditure based on speed and time. It includes properties for mass, resting power, stomach and blood energy stores, and running cost. The update method calculates metabolic power based on speed and updates energy stores accordingly.

#### `RunnerMetabolism:update(dt, speed_mps)` - global, method
Updates metabolism based on speed and time

## runner/RunnerPhysics.lua

This class models the physics of a runner, including mass, speed, power, cost of transport, and drag coefficient. It provides a method to update the runner's speed based on the commanded mechanical power, the grade of the terrain, and the wind speed

### Functions

#### `RunnerPhysics.new(config)` - global
Creates and initializes the physics state for a runner, including mass, speed, power, cost of transport, and drag coefficient.

#### `RunnerPhysics:update(dt, throttle, pmax_w, critical_power_w, freshness, grade, wind_mps)` - global, method
Updates physics using commanded effort, subject to force and power limits
throttle requests a fraction of max propulsive force
actual propulsive force may be reduced by the current power limit
grade = slope (rise/run, e.g. 0.05 for 5%)
absolute_wind_mps = wind speed in m/s (positive for tailwind, negative for headwind)

#### `RunnerPhysics:get_speed_fraction_for_throttle(throttle)` - global, method
Returns the estimated steady-state speed as a fraction of top speed
for a given throttle input in [0, 1].

The mapping is nonlinear because baseline loss consumes part of the
available propulsive force before the remainder can balance drag.

#### `RunnerPhysics:get_top_speed_mps(pmax_w)` - global, method
Estimates the top speed for a given power limit,
ignoring transient effects, flat ground, no wind.

## runner/RunnerPulmonary.lua

### Functions

#### `RunnerPulmonary.new(config)` - global
This class models the pulmonary response of a runner, including VO2 and heart rate kinetics, as well as audio feedback for heartbeat and breathing. It provides a method to update the runner's VO2 and heart rate based on the current speed and grade of the terrain, and methods to play heartbeat and breathing sounds based on the current physiological state of the runner.

#### `clamp(x, lo, hi)` - local
Helper function to clamp a value between a minimum and maximum

#### `first_order_update(x, target, dt, tau)` - local
Helper function for first-order kinetics update, used for both VO2 and heart rate updates

#### `RunnerPulmonary:update(dt, speed_mps, grade)` - global, method
Updates the runner's VO2 and heart rate based on the current speed and grade of the terrain, using first-order kinetics to model the physiological response. The target VO2 is calculated based on the cost of running at the current speed and grade, and the heart rate is calculated based on the VO2 as a fraction of VO2 max.

#### `RunnerPulmonary:playHeartbeat(dt)` - global, method
Plays the heartbeat sound based on the current heart rate, with the volume of the heartbeat sound increasing as the heart rate increases. The heartbeat is played at intervals corresponding to the current heart rate.

#### `RunnerPulmonary:playBreathing(dt)` - global, method
Plays the breathing sounds based on the current VO2, with the breathing rate and volume of the breathing sounds increasing as the VO2 increases. The breathing sounds are played at intervals corresponding to the current breathing rate, which is determined by the current VO2 as a fraction of VO2 max.

## ui/Slider.lua

Interactive slider UI component.
Supports mouse dragging, optional step snapping, and change callbacks.

### Functions

#### `clamp(x, lo, hi)` - local
Clamps a number to the inclusive range [lo, hi].

#### `round_to_step(value, step, min)` - local
Rounds a value to the nearest step increment relative to a minimum.

step defines the increment size. When step is zero or nil, the value
is returned unchanged.

#### `Slider.new(config)` - global
Creates a new slider instance with position, size, and value settings.

config defines layout (x, y, w, h), range (min, max, step), initial value,
label text, formatting function, and optional on_changed callback.

#### `Slider:set_value(value, silent)` - global, method
Sets the slider value, applying clamping and step snapping.

silent suppresses the on_changed callback when true.
Returns true if the value changed.

#### `Slider:get_value()` - global, method
Returns the current slider value.

#### `Slider:reset()` - global, method
Resets the slider to its initial default value.

#### `Slider:contains_point(mx, my)` - global, method
Returns true if the given point lies within the slider bounds.

#### `Slider:get_fraction()` - global, method
Returns the normalized value in the range [0, 1].

#### `Slider:get_knob_x()` - global, method
Returns the x-position of the slider knob based on the current value.

#### `Slider:update_from_mouse(mx)` - global, method
Updates the slider value based on a mouse x-position.

Returns true if the value changed.

#### `Slider:update(dt)` - global, method
Updates hover state and handles dragging behavior each frame.

Returns true if the value changed during this update.

#### `Slider:mousepressed(x, y, button)` - global, method
Handles mouse press events and begins dragging when clicked.

Only responds to left mouse button. Returns true if the slider
handled the input or changed value.

#### `Slider:mousereleased(x, y, button)` - global, method
Handles mouse release events and stops dragging.

Returns true if the slider was previously being dragged.

#### `Slider:draw()` - global, method
Draws the slider track, knob, and label text.

## utils/HistoryBuffer.lua

HistoryBuffer.lua

### Functions

#### `HistoryBuffer.new(capacity)` - global
Creates a new history buffer with a specified capacity for storing recent values.

#### `HistoryBuffer:add(value)` - global, method
Adds a new value to the history buffer, automatically handling the circular buffer logic.

#### `HistoryBuffer:get(i)` - global, method
Retrieves a value from the history buffer by index, where 1 is the oldest value and size is the most recent value.

#### `HistoryBuffer:iter()` - global, method
Returns an iterator function for iterating over the values in the history buffer from oldest to newest.

## utils/MathUtils.lua

### Functions

#### `MathUtils.clamp(x, lo, hi)` - global

## utils/PID.lua

### Functions

#### `clamp(x, lo, hi)` - local

#### `PID.new(config)` - global

#### `PID:reset()` - global, method

#### `PID:update(dt, error)` - global, method
