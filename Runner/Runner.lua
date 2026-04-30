-- This class represents one runner.

local RunnerFatigue = require("runner/RunnerFatigue")
local RunnerPhysics = require("runner/RunnerPhysics")
local RunnerMetabolism = require("runner/RunnerMetabolism")
local RunnerPulmonary = require("runner/RunnerPulmonary")
local NameMaker = require("runner/NameMaker")
local HistoryBuffer = require("utils/HistoryBuffer")
local RunnerBrain = require("runner/RunnerBrain")

local Runner = {}
Runner.__index = Runner

Runner.bonking_sharpness = 0.5 -- define the curve of how intensely power falls off with fatigue, where 0==linear effect and closer to 1 is more severe


-- Creates and initializes a runner entity with physiological, performance,
--   and biomechanical parameters used by the simulation.
-- Inputs:
--   params (table, optional) - Overrides for runner configuration values:
--     mass_kg (kg)
--     baseline_loss_n_per_kg (J/kg/m) - cost of transport
--     mechanical_efficiency (ratio)
--     pmax_w_fresh (W)
--     w_prime_total (J)
--     critical_power_w (W)
--     resting_power_w (W)
--     stomach_kcal (kcal)
--     blood_kcal (kcal)
--     vo2_rest_mlkgmin (ml/kg/min)
--     vo2max_mlkgmin (ml/kg/min)
--     hr_rest_bpm (beats/min)
--     hr_max_bpm (beats/min)
-- Returns:
--   Runner - Initialized runner instance ready for simulation.
-- Notes:
--   - If params is not provided, default values will be used for all parameters.
function Runner.new(params)
    local self = setmetatable({}, Runner)
    params = params or {}

    self.config = {
        -- Basic properties
        mass_kg = params.mass_kg or 65,
        name = params.name or NameMaker.generateName(),
        
        -- Running economy / cost of transport
        baseline_loss_n_per_kg = params.baseline_loss_n_per_kg or 1.0,
        mechanical_efficiency = params.mechanical_efficiency or 0.25,
        
        -- Performance parameters
        pmax_w_fresh = params.pmax_w_fresh or 500,
        max_propulsive_force_n = params.max_propulsive_force_n or 600,
        w_prime_total = params.w_prime_total or 20000,
        critical_power_w = params.critical_power_w or 200,
        resting_power_w = params.resting_power_w or 80,
        
        -- Metabolic parameters
        stomach_kcal = params.stomach_kcal or 500,
        blood_kcal = params.blood_kcal or 100,
        
        -- Pulmonary/cardiovascular parameters
        vo2_rest_mlkgmin = params.vo2_rest_mlkgmin or 3.5,
        vo2max_mlkgmin   = params.vo2max_mlkgmin or 55,
        hr_rest_bpm = params.hr_rest_bpm or 70,
        hr_max_bpm  = params.hr_max_bpm or 210
    }
    
    self.play_sounds = false
    
    self:reset()
    
    return self
end

-- Restores the runner to its initial simulation state and reinitializes
--   all physiological and physics sub-models.
function Runner:reset()
    -- Sub models
    self.physics = RunnerPhysics.new(self.config) -- Controls speed and force based on power input
    self.fatigue = RunnerFatigue.new(self.config) -- A simplified 'fatigue and lactate' model
    self.metabolism = RunnerMetabolism.new(self.config) -- A simplified metabolic model
    self.pulmonary = RunnerPulmonary.new(self.config) -- A simplified pulmonary model
    self.brain = RunnerBrain.new({top_speed_mps = self.physics:get_top_speed_mps()}) -- A simplified decision-making model
    
    self.history = {
        hr = HistoryBuffer.new(),
        speed = HistoryBuffer.new(),
        power = HistoryBuffer.new(),
        vo2 = HistoryBuffer.new(),
        w_prime = HistoryBuffer.new(),
        throttle = HistoryBuffer.new(),
    }
end

-- Generates a runner with randomized physiological and performance
--   characteristics within typical human ranges for the simulation.
-- Returns:
--   Runner - Newly created runner instance with randomized parameters.
-- Notes:
--   Randomized quantities include mass (kg), running cost of transport
--   (J/kg/m), mechanical efficiency (ratio), power parameters (W, J),
--   aerobic capacity (ml/kg/min), and heart rate limits (beats/min).
function Runner.random()
    love.math.setRandomSeed(0)
    local params = {
        mass_kg = love.math.random(55, 85),
        baseline_loss_n_per_kg = love.math.random() * 0.3 + 0.85,
        mechanical_efficiency = love.math.random() * 0.1 + 0.245,

        pmax_w_fresh = love.math.random(400, 700),
        w_prime_total = love.math.random(150000, 300000),
        critical_power_w = love.math.random(180, 320),
        resting_power_w = love.math.random(70, 90),

        stomach_kcal = 700,
        blood_kcal = 120,

        vo2_rest_mlkgmin = 3.5,
        vo2max_mlkgmin = love.math.random(45, 75),

        hr_rest_bpm = love.math.random(55, 75),
        hr_max_bpm = love.math.random(190, 210)
    }

    return Runner.new(params)
end

Runner.elite_params = {
        mass_kg = 60,
        baseline_loss_n_per_kg = 1,
        mechanical_efficiency = 0.25,

        pmax_w_fresh = 2500,
        max_propulsive_force_n = 3000,
        w_prime_total = 68000,
        critical_power_w = 300,
        resting_power_w = 80,

        stomach_kcal = 700,
        blood_kcal = 120,

        vo2_rest_mlkgmin = 3.5,
        vo2max_mlkgmin = 70,

        hr_rest_bpm = 60,
        hr_max_bpm = 190
    }
function Runner.elite_sprinter(override_params)
    local params = Runner.elite_params
    
    for k, v in pairs(override_params or {}) do
        params[k] = v
    end
    
    return Runner.new(params)
end

-- Advances the runner’s physiological and mechanical state for one
--   simulation step based on throttle input and terrain conditions.
-- Inputs:
--   dt (s) - Simulation timestep.
--   grade (ratio) - Terrain slope (rise/run).
-- Notes:
--   Power output (W) is limited by the fatigue model, which determines
--   the runner’s current critical power and freshness-adjusted maximum.
function Runner:update(dt, grade, wind_mps)
    local sensors = {
        speed_mps = self.physics.speed_mps,
        heart_rate_bpm = self.pulmonary.hr_bpm,
        grade = grade,
        wind_mps = wind_mps,
    }
    local throttle = self.brain:update(dt, sensors)

    -- Use the fatigue model to determine available power
    local cp_w = self.fatigue.critical_power_w
    local modified_freshness = self.fatigue:get_freshness() ^ (1 - Runner.bonking_sharpness)

    -- Update the sub-models
    self.physics:update(dt, throttle, self.config.pmax_w_fresh, self.config.critical_power_w, modified_freshness, grade, wind_mps)
    self.fatigue:update(dt, self.physics.power_w)
    self.metabolism:update(dt, self.physics.speed_mps)
    self.pulmonary:update(dt, self.physics.speed_mps)
    
    -- Update history buffers
    self.history.hr:add(self.pulmonary.hr_bpm)
    self.history.speed:add(self.physics.speed_mps)
    self.history.power:add(self.physics.power_w)
    self.history.vo2:add(self.pulmonary.vo2_mlkgmin)
    self.history.w_prime:add(self.fatigue.W_prime_balance)
    self.history.throttle:add(throttle)
    
    if self.play_sounds then
        self.pulmonary:playHeartbeat(dt)
        self.pulmonary:playBreathing(dt)
    end
end

function Runner:draw_debug(x, y)
    local font = love.graphics.getFont()
    local line_height = font:getHeight() + 2
    
    local hr_range = self.config.hr_max_bpm - self.config.hr_rest_bpm
    local hr_percent = (self.pulmonary.hr_bpm - self.config.hr_rest_bpm) / hr_range * 100
    
    local power_range = self.config.pmax_w_fresh - self.config.critical_power_w
    local power_percent = (self.physics.power_w - self.config.critical_power_w) / power_range * 100
    
    local vo2_range = self.config.vo2max_mlkgmin - self.config.vo2_rest_mlkgmin
    local vo2_percent = (self.pulmonary.vo2_mlkgmin - self.config.vo2_rest_mlkgmin) / vo2_range * 100
    
    local info = {
        string.format("Name: %s", self.config.name),
        string.format("Speed: %.2f m/s", self.physics.speed_mps),
        string.format("Throttle: %.2f%%", self.brain.throttle * 100),
        string.format("Power: %.1f W (%.1f%%)", self.physics.power_w, power_percent),
        string.format("Critical Power: %.1f W", self.fatigue.critical_power_w),
        string.format("W' Balance: %.1f J (%.1f%%)", self.fatigue.W_prime_balance, self.fatigue:get_freshness() * 100),
        string.format("VO2: %.1f ml/kg/min (%.1f%%)", self.pulmonary.vo2_mlkgmin, vo2_percent),
        string.format("Heart Rate: %.0f bpm (%.1f%%)", self.pulmonary.hr_bpm, hr_percent)
    }

    for i, line in ipairs(info) do
        love.graphics.print(line, x, y + (i - 1) * line_height)
    end
end

return Runner