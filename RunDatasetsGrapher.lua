-- This module provides functions for graphing run metrics like time and speed over distance, using the Grapher module.
-- Example usage:
--   RunMetricsGrapher.draw_metric_graph(datasets, "time", GRAPH_LAYOUT.time, time_ranges)
--   RunMetricsGrapher.draw_metric_graph(datasets, "speed", GRAPH_LAYOUT.speed, speed_ranges)
--
-- TODO: Add support for drawing points on the graph

local XYSeries = require("Graphing/XYSeries")
local Grapher = require("Graphing/Grapher")

local RunMetricsGrapher = {}

-- Returns a padded range for the given min and max values.
-- If the values are infinite, returns the default range.
-- If the values are equal, pads them by 1 unit on either side.
function RunMetricsGrapher.padded_range(min_v, max_v, default_min, default_max)
    if min_v == math.huge or max_v == -math.huge then
        return default_min, default_max
    end

    if min_v == max_v then
        min_v = min_v - 1
        max_v = max_v + 1
    end

    return min_v, max_v
end

-- Computes the min and max x and y values across all datasets for the given metric.
function RunMetricsGrapher.get_metric_ranges(datasets, metric)
    local min_x = math.huge
    local max_x = -math.huge
    local min_y = math.huge
    local max_y = -math.huge

    for _, dataset in ipairs(datasets) do
        local points = dataset.metrics and dataset.metrics[metric] or {}
        for _, point in ipairs(points) do
            local x = point[1]
            local y = point[2]

            min_x = math.min(min_x, x)
            max_x = math.max(max_x, x)
            min_y = math.min(min_y, y)
            max_y = math.max(max_y, y)
        end
    end

    min_x, max_x = RunMetricsGrapher.padded_range(min_x, max_x, 0, 1)
    min_y, max_y = RunMetricsGrapher.padded_range(min_y, max_y, 0, 1)

    return { min_x, max_x, min_y, max_y }
end

-- Draws a series of points on the graph with the given layout, color, and ranges.
function RunMetricsGrapher.draw_series(points, layout, color, ranges, graph_options)
    if not points or #points == 0 then
        return
    end
    
    local series = XYSeries.new(points)
    local graph = Grapher.new(series, graph_options or {})
    graph:draw(
        { layout.x, layout.y, layout.w, layout.h },
        color,
        ranges
    )
end

-- Builds a list of points for the given dataset and metrics, with optional sorting by x value.
function RunMetricsGrapher.build_points(dataset, x_metric, y_metric, options)
    local points = {}
    local samples = dataset.samples or {}

    for _, sample in ipairs(samples) do
        local x = sample[x_metric]
        local y = sample[y_metric]
        
        if x ~= nil and y ~= nil then
            points[#points + 1] = { x, y }
        end
    end

    if options and options.sort_by_x then
        table.sort(points, function(a, b)
            return a[1] < b[1]
        end)
    end

    return points
end

-- Computes the axis ranges for the given datasets and metrics, with optional padding.
function RunMetricsGrapher.get_axis_ranges(datasets, x_metric, y_metric, options)
    local min_x = math.huge
    local max_x = -math.huge
    local min_y = math.huge
    local max_y = -math.huge

    for _, dataset in ipairs(datasets) do
        local points = RunMetricsGrapher.build_points(dataset, x_metric, y_metric, options)
        for _, point in ipairs(points) do
            local x, y = point[1], point[2]
            min_x = math.min(min_x, x)
            max_x = math.max(max_x, x)
            min_y = math.min(min_y, y)
            max_y = math.max(max_y, y)
        end
    end

    min_x, max_x = RunMetricsGrapher.padded_range(min_x, max_x, 0, 1)
    min_y, max_y = RunMetricsGrapher.padded_range(min_y, max_y, 0, 1)

    return { min_x, max_x, min_y, max_y }
end

-- Draws a graph of the given datasets for the specified x and y metrics, using the provided layout and ranges.
function RunMetricsGrapher.draw_graph(datasets, x_metric, y_metric, layout, ranges_override, options)
    options = options or {}
    local graph_ranges = ranges_override or
        RunMetricsGrapher.get_axis_ranges(datasets, x_metric, y_metric, options)

    love.graphics.setColor(1, 1, 1, 1)

    for _, dataset in ipairs(datasets) do
        local points = RunMetricsGrapher.build_points(dataset, x_metric, y_metric, options)
        if #points >= (options.min_points or 2) then
            RunMetricsGrapher.draw_series(
                points,
                layout,
                dataset.color,
                graph_ranges,
                options.graph_options
            )
        end
    end
end

return RunMetricsGrapher