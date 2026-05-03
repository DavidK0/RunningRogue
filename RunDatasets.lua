-- RunDatasets.lua
--
-- Builds and owns graph-ready datasets for runner simulations and
-- real-world running records.
--
-- Dataset shape:
-- {
--     throttle = throttle_or_label,
--     color = { r, g, b, a },
--     samples = {
--         {
--             distance = ...,
--             time = ...,
--             speed = ...,
--             average_speed = ...,
--         }
--     }
-- }

local Utils = require("graphing/Utils")
local RunDatasetsGrapher = require("RunDatasetsGrapher")

local HSV = Utils.HSV

local RunDatasets = {}
RunDatasets.__index = RunDatasets

function RunDatasets.new(config)
    config = config or {}

    local self = setmetatable({}, RunDatasets)

    self.run_job_manager = config.run_job_manager
    self.throttles = config.throttles or {}
    self.records = config.records or {}

    self.speed_fraction_for_throttle = config.speed_fraction_for_throttle

    self.default_step_distance = config.default_step_distance or 2.0

    self.max_average_speed = 0
    self.result_read_counts_by_throttle = {}

    self.live_datasets = {}
    self.live_samples_by_throttle = {}
    self.live_result_read_counts_by_throttle = {}

    self.speed_envelope_dataset = nil
    self.fastest_throttle_dataset = nil
    self.record_dataset = nil

    return self
end

function RunDatasets:set_run_job_manager(run_job_manager)
    self.run_job_manager = run_job_manager
    self:reset_live_result_cache()
end

function RunDatasets:set_throttles(throttles)
    self.throttles = throttles or {}
    self:reset_live_result_cache()
end

function RunDatasets:set_records(records)
    self.records = records or {}
end

function RunDatasets:reset_live_result_cache()
    self.max_average_speed = 0
    self.result_read_counts_by_throttle = {}

    self.live_datasets = {}
    self.live_samples_by_throttle = {}
    self.live_result_read_counts_by_throttle = {}
end

function RunDatasets:update_max_average_speed_from_new_results()
    if not self.run_job_manager then
        return self.max_average_speed or 0
    end

    self.max_average_speed = self.max_average_speed or 0
    self.result_read_counts_by_throttle = self.result_read_counts_by_throttle or {}

    local needs_full_rescan = false

    for _, throttle in ipairs(self.throttles) do
        local results = self.run_job_manager:get_results_for_throttle(throttle) or {}
        local previous_count = self.result_read_counts_by_throttle[throttle] or 0

        if #results < previous_count then
            needs_full_rescan = true
            break
        end
    end

    if needs_full_rescan then
        self.max_average_speed = 0
        self.result_read_counts_by_throttle = {}
    end

    for _, throttle in ipairs(self.throttles) do
        local results = self.run_job_manager:get_results_for_throttle(throttle) or {}

        local previous_count = self.result_read_counts_by_throttle[throttle] or 0
        local current_count = #results

        for i = previous_count + 1, current_count do
            local result = results[i]
            local average_speed = result.average_speed

            if average_speed == nil and result.distance ~= nil and result.time ~= nil and result.time > 0 then
                average_speed = result.distance / result.time
            end

            if average_speed ~= nil and average_speed > self.max_average_speed then
                self.max_average_speed = average_speed
            end
        end

        self.result_read_counts_by_throttle[throttle] = current_count
    end

    return self.max_average_speed
end

function RunDatasets:build_from_live_results()
    if not self.run_job_manager then
        self.live_datasets = {}
        return self.live_datasets
    end

    self:update_max_average_speed_from_new_results()
    
    self.live_samples_by_throttle = self.live_samples_by_throttle or {}
    self.live_result_read_counts_by_throttle = self.live_result_read_counts_by_throttle or {}

    local datasets = {}

    for i, throttle in ipairs(self.throttles) do
        local results = self.run_job_manager:get_results_for_throttle(throttle) or {}

        local samples = self.live_samples_by_throttle[throttle]
        if samples == nil then
            samples = {}
            self.live_samples_by_throttle[throttle] = samples
        end

        local previous_count = self.live_result_read_counts_by_throttle[throttle] or 0
        local current_count = #results

        -- If the result list was reset or replaced with a shorter list,
        -- rebuild this throttle's samples from scratch.
        if current_count < previous_count then
            previous_count = 0
            samples = {}
            self.live_samples_by_throttle[throttle] = samples
        end

        for result_index = previous_count + 1, current_count do
            local result = results[result_index]

            if result.distance ~= nil and result.time ~= nil and result.time > 0 then
                local average_speed = result.distance / result.time

                samples[#samples + 1] = {
                    distance = result.distance,
                    time = result.time,
                    speed = result.speed,
                    average_speed = average_speed,
                }
            end
        end

        self.live_result_read_counts_by_throttle[throttle] = current_count

        local hue = (#self.throttles > 1) and ((i - 1) / (#self.throttles - 1)) or 0
        local r, g, b = HSV(hue, 0.8, 1.0)

        datasets[#datasets + 1] = {
            throttle = throttle,
            color = { r, g, b, 1 },
            samples = samples,
        }
    end

    self.live_datasets = datasets
    return datasets
end

function RunDatasets.interpolate_metric_at_distance(samples, target_distance, metric_key)
    if not samples or #samples < 2 then
        return nil
    end

    for i = 1, #samples - 1 do
        local a = samples[i]
        local b = samples[i + 1]

        local d1 = a.distance
        local d2 = b.distance
        local v1 = a[metric_key]
        local v2 = b[metric_key]

        if d1 ~= nil and d2 ~= nil and v1 ~= nil and v2 ~= nil and d2 > d1 then
            if d1 <= target_distance and target_distance <= d2 then
                local fraction = (target_distance - d1) / (d2 - d1)
                return v1 + fraction * (v2 - v1)
            end
        end
    end

    return nil
end

function RunDatasets.get_max_available_distance(datasets)
    local max_distance = 0

    for _, dataset in ipairs(datasets or {}) do
        local samples = dataset.samples or {}
        local last_sample = samples[#samples]

        if last_sample and last_sample.distance ~= nil then
            max_distance = math.max(max_distance, last_sample.distance)
        end
    end

    return max_distance
end

function RunDatasets:build_speed_envelope_dataset(step_distance, source_datasets)
    step_distance = step_distance or self.default_step_distance

    local datasets = source_datasets or self.live_datasets or self:build_from_live_results()
    local max_distance = RunDatasets.get_max_available_distance(datasets)

    local samples = {}

    for distance = step_distance, max_distance, step_distance do
        local best_speed = nil

        for _, dataset in ipairs(datasets) do
            local speed = RunDatasets.interpolate_metric_at_distance(
                dataset.samples,
                distance,
                "average_speed"
            )

            if speed ~= nil and (best_speed == nil or speed > best_speed) then
                best_speed = speed
            end
        end

        if best_speed ~= nil then
            samples[#samples + 1] = {
                distance = distance,
                average_speed = best_speed,
            }
        end
    end

    self.speed_envelope_dataset = {
        throttle = "speed_envelope",
        color = { 1, 0, 1, 1 },
        samples = samples,
    }

    return self.speed_envelope_dataset
end

local function record_first_crossings(samples, throttle, step_distance, winners_by_bucket)
    if not samples or #samples < 2 then
        return
    end

    for i = 1, #samples - 1 do
        local a = samples[i]
        local b = samples[i + 1]

        local d1 = a.distance
        local d2 = b.distance
        local t1 = a.time
        local t2 = b.time

        if d1 ~= nil and d2 ~= nil and t1 ~= nil and t2 ~= nil and d2 > d1 then
            local first_bucket = math.floor(d1 / step_distance) + 1
            local last_bucket = math.floor(d2 / step_distance)

            for bucket_index = first_bucket, last_bucket do
                local target_distance = bucket_index * step_distance

                if d1 < target_distance and target_distance <= d2 then
                    local fraction = (target_distance - d1) / (d2 - d1)
                    local crossing_time = t1 + fraction * (t2 - t1)

                    local current = winners_by_bucket[bucket_index]
                    if current == nil or crossing_time < current.time then
                        winners_by_bucket[bucket_index] = {
                            distance = target_distance,
                            time = crossing_time,
                            throttle = throttle,
                        }
                    end
                end
            end
        end
    end
end

function RunDatasets:build_fastest_throttle_dataset(step_distance, source_datasets)
    step_distance = step_distance or self.default_step_distance

    local datasets = source_datasets or self.live_datasets or self:build_from_live_results()
    local winners_by_bucket = {}

    for _, dataset in ipairs(datasets) do
        record_first_crossings(
            dataset.samples,
            dataset.throttle,
            step_distance,
            winners_by_bucket
        )
    end

    local samples = {}

    for _, winner in pairs(winners_by_bucket) do
        local best_throttle_speed_ratio = winner.throttle

        if self.speed_fraction_for_throttle then
            best_throttle_speed_ratio = self.speed_fraction_for_throttle(winner.throttle)
        end

        samples[#samples + 1] = {
            distance = winner.distance,
            throttle = winner.throttle,
            best_throttle_speed_ratio = best_throttle_speed_ratio,
        }
    end

    table.sort(samples, function(a, b)
        return a.distance < b.distance
    end)

    self.fastest_throttle_dataset = {
        throttle = "best_throttle",
        color = { 1, 1, 0, 1 },
        samples = samples,
    }

    return self.fastest_throttle_dataset
end

function RunDatasets:build_from_records()
    local samples = {}

    local max_speed = 0

    for _, record in ipairs(self.records or {}) do
        local distance = record.meters
        local time = record.seconds

        if distance ~= nil and time ~= nil and time > 0 then
            local average_speed = distance / time
            if average_speed > max_speed then
                max_speed = average_speed
            end
        end
    end

    if max_speed <= 0 then
        self.record_dataset = {
            throttle = "records",
            color = { 1, 1, 1, 1 },
            samples = samples,
        }

        return self.record_dataset
    end

    for _, record in ipairs(self.records or {}) do
        local distance = record.meters
        local time = record.seconds

        if distance ~= nil and time ~= nil and time > 0 then
            local average_speed = distance / time

            samples[#samples + 1] = {
                distance = distance,
                time = time,
                average_speed = average_speed,
            }
        end
    end

    table.sort(samples, function(a, b)
        return a.distance < b.distance
    end)

    self.record_dataset = {
        throttle = "records",
        color = { 1, 1, 1, 1 },
        samples = samples,
    }

    return self.record_dataset
end

function RunDatasets:get_axis_ranges(datasets, x_metric, y_metric, options)
    return RunDatasetsGrapher.get_axis_ranges(datasets, x_metric, y_metric, options)
end

function RunDatasets:draw_graph(datasets, x_metric, y_metric, layout, ranges_override, options)
    return RunDatasetsGrapher.draw_graph(
        datasets,
        x_metric,
        y_metric,
        layout,
        ranges_override,
        options
    )
end

return RunDatasets