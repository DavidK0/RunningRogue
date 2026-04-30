-- This class represents a running event, which includes the terrain, the runners, and the logic for updating their positions and times based on their speeds and the passage of time.

local Run = {}
Run.__index = Run

-- Create a new running event with a specified terrain configuration.
-- Inputs:
--   terrain - Terrain model used to determine grade and environmental effects during the run.
-- Outputs / Returns:
--   A new Run instance with the given terrain and default parameters.
--   Use a negative distance to create an infinite run that never finishes.

function Run.new(terrain, distance)
    local self = setmetatable({}, Run)

    self.time = 0
    self.runners = {}
    self.terrain = terrain
    self.distance_m = distance or -1
    self.wind_speed_mps = 0
    self.fixed_dt_denominator = 100
    self.is_endless = self.distance_m < 0

    return self
end

-- Registers a runner in the event so they can participate in the simulation.
-- Inputs:
--   runner - Runner instance to include in the run.
function Run:add_runner(runner)
    table.insert(self.runners, {
        runner = runner,
        distance_m = 0,
        time = 0,
        top_speed_mps = 0
    })
end

-- Determines the current ordering of runners based on distance traveled in the run.
-- Inputs: None.
-- Returns: List of runner entries sorted by distance_m (meters) in descending order, with the leading runner first.
function Run:get_runners_by_position()
    local positions = {}

    -- copy entries
    for _, entry in ipairs(self.runners) do
        table.insert(positions, entry)
    end

    -- sort by distance (descending)
    table.sort(positions, function(a, b)
        return a.distance_m > b.distance_m
    end)

    return positions
end

-- Updates the positions and times of the runners based on their speeds, the terrain grade, and the passage of time.
-- Inputs:
--   dt - Time delta in seconds since the last update.
-- Side Effects:
--   Modifies the distance_m and time fields of each runner entry.
function Run:update(dt)
    local accumulator = dt

    self.time = self.time + dt

    while accumulator >= self:get_fixed_dt() do
        for _, entry in ipairs(self.runners) do

            -- If the runner has already finished the race, skip updating their position
            if self.is_endless or entry.distance_m < self.distance_m then
                
                local runner = entry.runner
                local distance = entry.distance_m

                local grade = self.terrain:get_grade(distance)

                runner:update(self:get_fixed_dt(), grade, self.wind_speed_mps)

                local speed = runner.physics.speed_mps

                entry.distance_m = distance + speed * self:get_fixed_dt()
                entry.time = entry.time + self:get_fixed_dt()
                entry.top_speed_mps = math.max(entry.top_speed_mps, speed)
            end
        end
        accumulator = accumulator - self:get_fixed_dt()
        
    end
end

-- Advances the simulation until all runners finish the race.
-- Uses a fixed timestep loop for stability, with a smaller final step to reduce overshoot.
-- Inputs: None.
-- Side Effects:
--   Calls update(dt) repeatedly, modifying run time and runner state.
--   Raises an error if max_steps is exceeded (e.g., a runner cannot finish).
function Run:finish()
    if self.is_endless then
        error("Cannot call finish() on an endless run")
    end

    local max_steps = 1000000
    local steps = 0

    local function all_finished()
        for _, entry in ipairs(self.runners) do
            if entry.distance_m < self.distance_m then
                return false
            end
        end
        return true
    end

    while not all_finished() do
        if steps >= max_steps then
            break
        end

        local dt = self:get_fixed_dt()

        for _, entry in ipairs(self.runners) do
            if entry.distance_m < self.distance_m then
                local remaining = self.distance_m - entry.distance_m
                local speed = entry.runner.physics.speed_mps

                if speed > 0 then
                    dt = math.min(dt, remaining / speed)
                end
            end
        end

        self:update(dt)
        steps = steps + 1
    end
end

-- Checks if all runners have finished the race
-- Returns: true if all runners have distance_m >= self.distance_m, false otherwise
function Run:is_finished()
    if self.is_endless then
        return false
    end

    for _, entry in ipairs(self.runners) do
        if entry.distance_m < self.distance_m then
            return false
        end
    end
    return true
end

-- Computes the progress of the run as a percentage of the total distance.
-- Returns: the distance the trailing runner has covered as a percentage of the total race distance
function Run:get_progress()
    if self.is_endless then
        return nil
    end

    local min_distance = math.huge

    for _, entry in ipairs(self.runners) do
        if entry.distance_m < min_distance then
            min_distance = entry.distance_m
        end
    end

    return math.min(1, min_distance / self.distance_m)
end

function Run:get_fixed_dt()
    return 1 / self.fixed_dt_denominator
end

return Run