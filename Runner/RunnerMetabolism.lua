local RunnerMetabolism = {}
RunnerMetabolism.__index = RunnerMetabolism

-- This class models the metabolism of a runner, including energy storage and expenditure based on speed and time. It includes properties for mass, resting power, stomach and blood energy stores, and running cost. The update method calculates metabolic power based on speed and updates energy stores accordingly.
function RunnerMetabolism.new(config)
    local self = setmetatable({}, RunnerMetabolism)
    
    -- Physical properties
    self.mass_kg = config.mass_kg or 60
    self.resting_power_w = config.resting_power_w or 80
    
    self.stomach_kcal = config.stomach_kcal or 500
    self.blood_kcal = config.blood_kcal or 100

    -- Running cost (J / kg / m)
    self.cr_j_per_kg_m = config.cr_j_per_kg_m or 1.0
    self.mechanical_efficiency = config.mechanical_efficiency or 0.25

    return self
end

-- Updates metabolism based on speed and time
function RunnerMetabolism:update(dt, speed_mps)
    -- Metabolic power estimate
    local metabolic_power_w =
        self.resting_power_w +
        self.cr_j_per_kg_m * self.mass_kg * speed_mps / self.mechanical_efficiency
    local kcal_1_s = metabolic_power_w / 4184.0
    
    -- Stomach to blood transfer (limited by stomach availability)
    local absorption_rate = 2.0  -- kcal/s max
    local stomach_transfer = math.min(self.stomach_kcal, absorption_rate * dt)
    self.stomach_kcal = self.stomach_kcal - stomach_transfer
    self.blood_kcal = self.blood_kcal + stomach_transfer
    
    -- Blood to muscles (limited by current demand)
    local muscle_demand = kcal_1_s * dt
    local muscle_draw = math.min(self.blood_kcal, muscle_demand)
    self.blood_kcal = self.blood_kcal - muscle_draw
end

return RunnerMetabolism