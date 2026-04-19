-- Main entry point for the runner simulation and visualization.
--
-- Sets up terrain, runner configurations, parameter sliders, and manages
-- simulation jobs across multiple throttle levels. Renders performance
-- graphs (distance vs time) and interactive UI controls.

local Runner = require("Runner/Runner")
local Terrain = require("Terrain")
local Graphing = require("Graphing/Graphing")
local Slider = require("Slider")
local RunnerFatigue = require("Runner/RunnerFatigue")
local RunJobManager = require("RunJobManager")
local Utils = require("Graphing/Utils")

local Grapher = Graphing.Grapher
local XYSeries = Graphing.XYSeries

local HSV = Utils.HSV

local terrain
local sliders
local run_job_manager

local throttles = {}
for t = 0.1, 1.0, 0.01 do
    table.insert(throttles, t)
end

-- Creates a copy of elite runner parameters and returns a runner instance
-- configured with the given throttle value.
local function create_elite_runner(throttle)
    local params = {}
    for k, v in pairs(Runner.elite_params) do
        params[k] = v
    end

    local runner = Runner.elite_sprinter(params)
    runner.throttle = throttle

    return runner
end

-- Computes the graph bounds for all collected simulation results.
--
-- Returns {min_x, max_x, min_y, max_y} based on distance (x) and time (y).
-- Falls back to default ranges when no results are available.
local function get_graph_ranges()
    local min_x = math.huge
    local max_x = -math.huge
    local min_y = math.huge
    local max_y = -math.huge
    local found_any = false

    for _, throttle in ipairs(throttles) do
        local results = run_job_manager:get_results_for_throttle(throttle)
        for _, result in ipairs(results) do
            found_any = true
            min_x = math.min(min_x, result.distance)
            max_x = math.max(max_x, result.distance)
            min_y = math.min(min_y, result.time)
            max_y = math.max(max_y, result.time)
        end
    end

    if not found_any then
        local sorted = {}
        for i, d in ipairs(run_distances) do
            sorted[i] = d
        end
        table.sort(sorted)

        local x0 = sorted[1]
        local x1 = sorted[#sorted]
        if x0 == x1 then
            x0 = x0 - 1
            x1 = x1 + 1
        end

        return {x0, x1, 0, 1}
    end

    if min_x == max_x then
        min_x = min_x - 1
        max_x = max_x + 1
    end

    if min_y == max_y then
        min_y = min_y - 1
        max_y = max_y + 1
    end

    return {min_x, max_x, min_y, max_y}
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
            label = "Runner Alpha",
            min = 0.0, max = 1.0, step = 0.1,
            value = Runner.alpha,
            format_value = function(v) return string.format("%.1f", v) end,
            on_changed = function(v) Runner.alpha = v end
        })
    }

    run_job_manager = RunJobManager.new({
        terrain = terrain,
        throttles = throttles,
        runner_factory = create_elite_runner,
    })
end

-- Computes a single series: for each distance bucket, which throttle achieved
-- the lowest time?
--
-- bucket_size is in the same units as distance, e.g. 1.0 for 1-meter buckets.
--
-- Returns points in the form:
--   { {distance_bucket_x, best_throttle}, ... }
-- For each bucket, compare throttles fairly by letting each throttle
-- contribute only its best time within that bucket.
local function get_fastest_throttle_points(bucket_size)
    bucket_size = bucket_size or 1.0

    local best_per_throttle_per_bucket = {}

    for _, throttle in ipairs(throttles) do
        local results = run_job_manager:get_results_for_throttle(throttle)

        for _, result in ipairs(results) do
            local distance = result.distance
            local time = result.time
            local bucket_index = math.floor(distance / bucket_size)

            best_per_throttle_per_bucket[bucket_index] =
                best_per_throttle_per_bucket[bucket_index] or {}

            local current = best_per_throttle_per_bucket[bucket_index][throttle]
            if current == nil or time < current.time then
                best_per_throttle_per_bucket[bucket_index][throttle] = {
                    time = time
                }
            end
        end
    end

    local points = {}

    for bucket_index, throttle_map in pairs(best_per_throttle_per_bucket) do
        local best_throttle = nil
        local best_time = math.huge

        for throttle, entry in pairs(throttle_map) do
            if entry.time < best_time then
                best_time = entry.time
                best_throttle = throttle
            end
        end

        if best_throttle ~= nil then
            local x = (bucket_index + 0.5) * bucket_size
            table.insert(points, { x, best_throttle })
        end
    end

    table.sort(points, function(a, b)
        return a[1] < b[1]
    end)

    return points
end

-- Computes graph bounds for the fastest-throttle chart.
--
-- x = distance
-- y = throttle
local function get_fastest_throttle_graph_ranges(points)
    if #points == 0 then
        return {0, 1, 0, 1}
    end

    local min_x = math.huge
    local max_x = -math.huge

    for _, point in ipairs(points) do
        local distance = point[1]
        min_x = math.min(min_x, distance)
        max_x = math.max(max_x, distance)
    end

    if min_x == max_x then
        min_x = min_x - 1
        max_x = max_x + 1
    end

    return {min_x, max_x, 0.1, 1.0}
end

-- Draws a single line chart showing the fastest throttle at each distance.
--
-- x = distance
-- y = best throttle (the throttle that produced the minimum time)
local function draw_fastest_throttle_graph()
    local points = get_fastest_throttle_points(1.0)
    if #points < 2 then
        return
    end

    local graph_x = 20
    local graph_y = 700
    local graph_w = 1360
    local graph_h = 250

    local graph_ranges = get_fastest_throttle_graph_ranges(points)

    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("line", graph_x, graph_y, graph_w, graph_h)

    local series = XYSeries.new(points)
    local graph = Grapher.new(series)
    graph:draw({graph_x, graph_y, graph_w, graph_h}, {1, 1, 0, 1}, graph_ranges)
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

-- Draws performance graphs for each throttle level.
--
-- Each throttle produces a series of (distance, time) points, rendered
-- as a colored line within a shared graph area.
local function draw_throttle_graphs()
    local graph_ranges = get_graph_ranges()

    local graph_x = 20
    local graph_y = 20
    local graph_w = 1400 - 20 * 2
    local graph_h = 1000 / 2 - 20 * 2

    love.graphics.setColor(1, 1, 1, 1)

    for i, throttle in ipairs(throttles) do
        local results = run_job_manager:get_results_for_throttle(throttle)
        local points = {}

        for _, result in ipairs(results) do
            table.insert(points, { result.distance, result.time })
        end

        local hue = (i - 1) / #throttles
        local r, g, b = HSV(hue, 1, 1)
        local color = {r, g, b, 0.5}

        if #points >= 2 then
            local series = XYSeries.new(points)
            local graph = Grapher.new(series)
            graph:draw({graph_x, graph_y, graph_w, graph_h}, color, graph_ranges)
        end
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
    draw_throttle_graphs()
    draw_fastest_throttle_graph()
    draw_sliders()
end