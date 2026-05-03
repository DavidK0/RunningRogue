-- Main entry point for the runner simulation and visualization.
--
-- Sets up terrain, runner configurations, parameter sliders, and manages
-- simulation jobs across multiple throttle levels. Renders performance
-- graphs (distance vs time) and interactive UI controls.

local Runner = require("runner/Runner")
local Terrain = require("Terrain")
local Grapher = require("graphing/Grapher")
local Slider = require("ui/Slider")
local RunnerFatigue = require("runner/RunnerFatigue")
local RunJobManager = require("RunJobManager")
local record_race_times = require("RealWorldRecords")
local RunDatasets = require("RunDatasets")

local terrain
local sliders
local run_job_manager
local run_datasets

local start_time

local throttles = {}
for t = 0.5, 1.0, 0.03 do
    table.insert(throttles, t)
end

local fresh_runner, runner_max_speed

local GRAPH_MARGIN = 20
local GRAPH_GAP = 20
local GRAPH_W = 1400 - GRAPH_MARGIN * 2
local GRAPH_H = (1000 - GRAPH_MARGIN * 2 - GRAPH_GAP) / 2

local GRAPH_LAYOUT = {
    average_speed = {
        x = GRAPH_MARGIN,
        y = GRAPH_MARGIN,
        w = GRAPH_W,
        h = GRAPH_H,
    },
    best_throttle = {
        x = GRAPH_MARGIN,
        y = GRAPH_MARGIN + GRAPH_H + GRAPH_GAP,
        w = GRAPH_W,
        h = GRAPH_H,
    },
}

local frame_rate

-- Creates a copy of elite runner parameters and returns a runner instance
-- configured with the given throttle value.
local function create_elite_runner(throttle)
    local params = {}
    for k, v in pairs(Runner.elite_params) do
        params[k] = v
    end

    local runner = Runner.elite_sprinter(params)
    
    runner.brain.strategy = "target_speed"
    runner.brain.goals.target_speed_mps = throttle * 10
    runner.brain.goals.target_throttle = throttle

    return runner
end


-- Initializes the simulation state, terrain, UI sliders, and job manager.
function love.load()
    love.math.setRandomSeed(0)

    terrain = Terrain.new(600, 30)

    local sliders_x = 40
    local sliders_y = 60
    local sliders_y_gap = 50

    sliders = {
        Slider.new({
            x = sliders_x, y = sliders_y + sliders_y_gap * 0, w = 260, h = 20,
            label = "Pmax Fresh (W)",
            min = 800, max = 3500, step = 10,
            value = Runner.elite_params.pmax_w_fresh,
            format_value = function(v) return string.format("%.0f W", v) end,
            on_changed = function(v) Runner.elite_params.pmax_w_fresh = v end
        }),
        Slider.new({
            x = sliders_x, y = sliders_y + sliders_y_gap * 1, w = 260, h = 20,
            label = "W' Total (J)",
            min = 10000, max = 90000, step = 500,
            value = Runner.elite_params.w_prime_total,
            format_value = function(v) return string.format("%.0f J", v) end,
            on_changed = function(v) Runner.elite_params.w_prime_total = v end
        }),
        Slider.new({
            x = sliders_x, y = sliders_y + sliders_y_gap * 2, w = 260, h = 20,
            label = "Skiba W' Alpha",
            min = 1.0, max = 4.0, step = 0.1,
            value = RunnerFatigue.alpha,
            format_value = function(v) return string.format("%.1f", v) end,
            on_changed = function(v) RunnerFatigue.alpha = v end
        }),
        Slider.new({
            x = sliders_x, y = sliders_y + sliders_y_gap * 3, w = 260, h = 20,
            label = "Bonking Sharpness",
            min = 0.0, max = 0.9, step = 0.1,
            value = Runner.bonking_sharpness,
            format_value = function(v) return string.format("%.1f", v) end,
            on_changed = function(v) Runner.bonking_sharpness = v end
        })
    }

    run_job_manager = RunJobManager.new({
        terrain = terrain,
        throttles = throttles,
        runner_factory = create_elite_runner,
    })
    
    -- Find the runner's max speed
    fresh_runner = create_elite_runner(1.0)
    
    run_datasets = RunDatasets.new({
        run_job_manager = run_job_manager,
        throttles = throttles,
        records = record_race_times,
        default_step_distance = 2.0,

        speed_fraction_for_throttle = function(throttle)
            return fresh_runner.physics:get_speed_fraction_for_throttle(throttle)
        end,
    })
    
    start_time = love.timer.getTime()
end



-- Updates UI sliders and simulation jobs.
-- Resets simulation jobs when any slider value changes.
function love.update(dt)    
    local config_changed = false

    for _, slider in ipairs(sliders) do
        if slider:update(dt) then
            config_changed = true
        end
    end

    if config_changed then
        run_job_manager:reset()
    end

    run_job_manager:update(dt)
end

-- Forwards mouse press events to all sliders.
function love.mousepressed(x, y, button)
    for _, slider in ipairs(sliders) do
        slider:mousepressed(x, y, button)
    end
end

-- Forwards mouse release events to all sliders.
function love.mousereleased(x, y, button)
    for _, slider in ipairs(sliders) do
        slider:mousereleased(x, y, button)
    end
end

-- Draws all UI sliders.
local function draw_sliders()
    love.graphics.setColor(1, 1, 1, 1)

    for _, slider in ipairs(sliders) do
        slider:draw()
    end
end


-- Renders the frame, including graphs and UI elements.
function love.draw()
    draw_sliders()

    local datasets = run_datasets:build_from_live_results()
    --local speed_envelope_dataset = run_datasets:build_speed_envelope_dataset(2.0, datasets)
    --local record_dataset = run_datasets:build_from_records()

    local ranges = run_datasets:get_axis_ranges(
        datasets,
        "distance",
        "average_speed"
    )

    --ranges[3] = 0.0
    --ranges[4] = 1.0

    run_datasets:draw_graph(
        datasets,
        "distance",
        "average_speed",
        GRAPH_LAYOUT.average_speed,
        ranges,
        {
            max_points = 5,
            sort_by_x = false
        }
    )
--
    --run_datasets:draw_graph(
    --    { speed_envelope_dataset },
    --    "distance",
    --    "normalized_average_speed",
    --    GRAPH_LAYOUT.best_throttle,
    --    ranges
    --)
--
    --run_datasets:draw_graph(
    --    { record_dataset },
    --    "distance",
    --    "normalized_average_speed",
    --    GRAPH_LAYOUT.best_throttle,
    --    ranges
    --)

    -- local best_throttle_dataset = run_datasets:build_fastest_throttle_dataset(2.0, datasets)
    -- run_datasets:draw_graph(
    --     { best_throttle_dataset },
    --     "distance",
    --     "best_throttle_speed_ratio",
    --     GRAPH_LAYOUT.average_speed,
    --     ranges
    -- )
    
    -- Draw the frame rate
    love.graphics.setColor(1, 1, 1, 1)
    local fr = love.timer.getFPS()
    love.graphics.print(string.format("FPS: %d", fr), 10, 10)
    
    -- Draw the elapsed time
    local elapsed_time = love.timer.getTime() - start_time
    love.graphics.print(string.format("Elapsed Time: %.1f s", elapsed_time), 10, 30)
end