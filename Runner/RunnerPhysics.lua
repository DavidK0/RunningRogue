-- This class models the physics of a runner, including mass, speed, power, cost of transport, and drag coefficient. It provides a method to update the runner's speed based on the commanded mechanical power, the grade of the terrain, and the wind speed

local RunnerPhysics = {}
RunnerPhysics.__index = RunnerPhysics

local G = 9.81
local air_density = 1.225

-- Creates and initializes the physics state for a runner, including mass, speed, power, cost of transport, and drag coefficient.
function RunnerPhysics.new(config)
    local self = setmetatable({}, RunnerPhysics)

    self.mass_kg = config.mass_kg or 60
    self.speed_mps = 0
    self.accel_mps2 = 0
    self.power_w = 0

    self.baseline_loss_n_per_kg  = config.baseline_loss_n_per_kg or 1.0
    self.cda = config.cda or 0.35

    self.max_propulsive_force_n = config.max_propulsive_force_n or 300

    return self
end

-- Updates physics using commanded effort, subject to force and power limits
-- throttle requests a fraction of max propulsive force
-- actual propulsive force may be reduced by the current power limit
-- grade = slope (rise/run, e.g. 0.05 for 5%)
-- absolute_wind_mps = wind speed in m/s (positive for tailwind, negative for headwind)
function RunnerPhysics:update(dt, throttle, pmax_w, critical_power_w, freshness, grade, wind_mps)
    if not dt or dt <= 0 then return end

    -- Clamp inputs to valid ranges
    throttle = math.max(0, math.min(throttle or 0, 1))
    critical_power_w = math.max(0, critical_power_w or 0)
    pmax_w = math.max(critical_power_w, pmax_w or 0)
    freshness = math.max(0, math.min(freshness or 1, 1))
    grade = grade or 0
    wind_mps = wind_mps or 0

    local k = 0.5 * air_density * self.cda
    local air_speed_mps = self.speed_mps - wind_mps
    local drag_force_n = k * air_speed_mps * math.abs(air_speed_mps)
    
    -- Cost of transport force: J/kg/m * kg = J/m = N
    local gravity_force_n = self.mass_kg * G * grade -- small angle approximation
    local baseline_loss_force_n = self.baseline_loss_n_per_kg  * self.mass_kg

    -- desired force from effort, with force limit
    local force_cap_force_n = self.max_propulsive_force_n * freshness

    -- power limit
    local force_cap_power_n = math.huge
    if self.speed_mps > 0 then
        local limited_power_w = critical_power_w + (pmax_w - critical_power_w) * freshness
        force_cap_power_n = limited_power_w / self.speed_mps
    end

    -- actual propulsive force
    local force_cap_n = math.min(force_cap_force_n, force_cap_power_n)
    local propulsive_force_n = throttle * force_cap_n

    local net_force_n =
    --    desired_force
        propulsive_force_n
        - baseline_loss_force_n
        - gravity_force_n
        - drag_force_n

    self.accel_mps2 = net_force_n / self.mass_kg
    self.speed_mps = math.max(0, self.speed_mps + self.accel_mps2 * dt)
    self.power_w = propulsive_force_n * self.speed_mps
end

-- Returns the estimated steady-state speed as a fraction of top speed
-- for a given throttle input in [0, 1].
--
-- The mapping is nonlinear because baseline loss consumes part of the
-- available propulsive force before the remainder can balance drag.
function RunnerPhysics:get_speed_fraction_for_throttle(throttle)
    throttle = math.max(0, math.min(throttle or 0, 1))

    local a = self.baseline_loss_n_per_kg * self.mass_kg
    local b = self.max_propulsive_force_n

    if b <= a or throttle * b <= a then
        return 0
    end

    local speed_fraction = math.sqrt((throttle * b - a) / (b - a))
    return speed_fraction
end

-- Estimates the top speed for a given power limit,
-- ignoring transient effects, flat ground, no wind.
function RunnerPhysics:get_top_speed_mps(pmax_w)
    pmax_w = math.max(0, pmax_w or 0)

    local a = self.baseline_loss_n_per_kg * self.mass_kg
    local b = self.max_propulsive_force_n
    local k = 0.5 * air_density * self.cda

    if b <= a then
        return 0
    end

    -- Solve k*v^3 + (a - b)*v - pmax_w = 0 by binary search
    local function f(v)
        return k * v^3 + (a - b) * v - pmax_w
    end

    local lo, hi = 0, 1
    while f(hi) < 0 and hi < 100 do
        hi = hi * 2
    end

    for _ = 1, 50 do
        local mid = 0.5 * (lo + hi)
        if f(mid) < 0 then
            lo = mid
        else
            hi = mid
        end
    end

    return 0.5 * (lo + hi)
end

return RunnerPhysics