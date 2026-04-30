local Run = require("Run")

local RunJobManager = {}
RunJobManager.__index = RunJobManager

function RunJobManager.new(config)
    local self = setmetatable({}, RunJobManager)

    self.terrain = config.terrain
    self.throttles = config.throttles or {}
    self.runner_factory = config.runner_factory

    self:reset()

    return self
end

function RunJobManager:reset()
    self.run_jobs = {}
    self.active_runs = {}
    self.results_by_throttle = {}

    for i, throttle in ipairs(self.throttles) do
        self.results_by_throttle[throttle] = {}

        local run_state = self:create_run(throttle, i)

        table.insert(self.run_jobs, run_state)
        table.insert(self.active_runs, run_state)
    end
end

function RunJobManager:create_run(throttle, throttle_index)
    -- If Run.new currently requires a max distance, see note below.
    local run = Run.new(self.terrain)
    local runner = self.runner_factory(throttle)

    run:add_runner(runner)

    return {
        run = run,
        runner = runner,
        throttle = throttle,
        throttle_index = throttle_index,
        is_finished = false,
    }
end

function RunJobManager:record_sample(run_state)
    if not run_state or run_state.is_finished then
        return
    end

    local entry = run_state.run.runners[1]
    if not entry then
        return
    end

    local throttle_results = self.results_by_throttle[run_state.throttle]

    table.insert(throttle_results, {
        time = entry.time,
        distance = entry.distance_m,
        speed = entry.runner.physics.speed_mps,
        average_speed = entry.distance_m / entry.time,
    })
end

function RunJobManager:update(dt)
    for _, run_state in ipairs(self.active_runs) do
        if not run_state.is_finished then
            run_state.run:update(.05)
            self:record_sample(run_state)

            if run_state.run:is_finished() then
                run_state.is_finished = true
            end
        end
    end
end

function RunJobManager:get_results_for_throttle(throttle)
    return self.results_by_throttle[throttle] or {}
end

function RunJobManager:get_all_results_by_throttle()
    return self.results_by_throttle
end

function RunJobManager:get_active_throttle()
    for _, run_state in ipairs(self.active_runs) do
        if not run_state.is_finished then
            return run_state.throttle
        end
    end

    return nil
end

function RunJobManager:get_active_checkpoint_distance()
    return nil
end

function RunJobManager:get_active_progress()
    if #self.throttles == 0 then
        return 0
    end

    local total_progress = 0

    for _, run_state in ipairs(self.run_jobs) do
        if run_state.is_finished then
            total_progress = total_progress + 1
        else
            total_progress = total_progress + run_state.run:get_progress()
        end
    end

    return math.min(1, total_progress / #self.throttles)
end

function RunJobManager:is_complete()
    for _, run_state in ipairs(self.active_runs) do
        if not run_state.is_finished then
            return false
        end
    end

    return true
end

return RunJobManager