local RunnerPulmonary = {}
RunnerPulmonary.__index = RunnerPulmonary

RunnerPulmonary.heartbeat_sound = love.audio.newSource("Assets/heartbeat.wav", "static") 

RunnerPulmonary.breathing_sound_table = {}
for i = 1, 11 do
    inhale_sound = love.audio.newSource(string.format("Assets/inhale_%d.wav", i), "static")
    exhale_sound = love.audio.newSource(string.format("Assets/exhale_%d.wav", i), "static")
    breathing_sound = {inhale = inhale_sound, exhale = exhale_sound}
    table.insert(RunnerPulmonary.breathing_sound_table, breathing_sound)
end

-- This class models the pulmonary response of a runner, including VO2 and heart rate kinetics, as well as audio feedback for heartbeat and breathing. It provides a method to update the runner's VO2 and heart rate based on the current speed and grade of the terrain, and methods to play heartbeat and breathing sounds based on the current physiological state of the runner.
function RunnerPulmonary.new(config)
    local self = setmetatable({}, RunnerPulmonary)

    self.mass_kg = config.mass_kg or 65

    -- Individual physiology
    self.vo2_rest_mlkgmin = config.vo2_rest_mlkgmin or 3.5
    self.vo2max_mlkgmin   = config.vo2max_mlkgmin or 55

    self.hr_rest_bpm = config.hr_rest_bpm or 70
    self.hr_max_bpm  = config.hr_max_bpm or 210

    -- Running economy / cost of transport
    self.cr_j_per_kg_m = config.cr_j_per_kg_m or 1.0
    self.mechanical_efficiency = config.mechanical_efficiency or 0.25

    -- Kinetics
    self.tau_vo2_up_s   = config.tau_vo2_up_s or 25
    self.tau_vo2_down_s = config.tau_vo2_down_s or 35
    self.tau_hr_up_s    = config.tau_hr_up_s or 30
    self.tau_hr_down_s  = config.tau_hr_down_s or 45

    -- State
    self.vo2_target_mlkgmin = self.vo2_rest_mlkgmin
    self.vo2_mlkgmin = self.vo2_rest_mlkgmin
    self.hr_target_bpm = self.hr_rest_bpm
    self.hr_bpm = self.hr_rest_bpm
    
    -- Audio
    self.heartbeat_timer = 0
    self.breathing_timer = 0
    self.breathing_rate_min_per_min = 12
    self.breathing_rate_max_per_min = 60

    return self
end

-- Helper function to clamp a value between a minimum and maximum
local function clamp(x, lo, hi)
    return math.max(lo, math.min(hi, x))
end

-- Helper function for first-order kinetics update, used for both VO2 and heart rate updates
local function first_order_update(x, target, dt, tau)
    local a = 1 - math.exp(-dt / math.max(tau, 1e-6))
    return x + a * (target - x)
end

-- Updates the runner's VO2 and heart rate based on the current speed and grade of the terrain, using first-order kinetics to model the physiological response. The target VO2 is calculated based on the cost of running at the current speed and grade, and the heart rate is calculated based on the VO2 as a fraction of VO2 max.
function RunnerPulmonary:update(dt, speed_mps, grade)
    grade = grade or 0
    accel_mps2 = accel_mps2 or 0

    -- Base level-running VO2 from cost of transport
    local vo2_from_speed = self.vo2_rest_mlkgmin
        + (60.0 * self.cr_j_per_kg_m * speed_mps) / 20.1 / self.mechanical_efficiency

    -- Optional hill term (metabolic)
    -- grade is rise/run, e.g. 0.05 = 5%
    local hill_term = 60.0 * 9.81 * math.max(grade, 0) * speed_mps / 20.1

    self.vo2_target_mlkgmin = vo2_from_speed + hill_term
    self.vo2_target_mlkgmin = clamp(self.vo2_target_mlkgmin,
        self.vo2_rest_mlkgmin,
        self.vo2max_mlkgmin * 1.15 -- allow supra-max demand target briefly
    )

    local tau_vo2 = (self.vo2_target_mlkgmin > self.vo2_mlkgmin)
        and self.tau_vo2_up_s or self.tau_vo2_down_s

    self.vo2_mlkgmin = first_order_update(
        self.vo2_mlkgmin,
        self.vo2_target_mlkgmin,
        dt,
        tau_vo2
    )

    local frac_vo2 = clamp(
        (self.vo2_mlkgmin - self.vo2_rest_mlkgmin) /
        (self.vo2max_mlkgmin - self.vo2_rest_mlkgmin),
        0, 1
    )

    local gamma = 0.7
    local frac_hr = frac_vo2 ^ gamma

    self.hr_target_bpm =
        self.hr_rest_bpm +
        frac_hr * (self.hr_max_bpm - self.hr_rest_bpm)

    local tau_hr = (self.hr_target_bpm > self.hr_bpm)
        and self.tau_hr_up_s or self.tau_hr_down_s

    self.hr_bpm = first_order_update(
        self.hr_bpm,
        self.hr_target_bpm,
        dt,
        tau_hr
    )
end

-- Plays the heartbeat sound based on the current heart rate, with the volume of the heartbeat sound increasing as the heart rate increases. The heartbeat is played at intervals corresponding to the current heart rate.
function RunnerPulmonary:playHeartbeat(dt)
    local hr = self.hr_bpm
    
    -- Update the heartbeat timer
    self.heartbeat_timer = self.heartbeat_timer + dt
    local interval = 60 / hr
    
    -- Play the heartbeat according to the current heart rate
    if self.heartbeat_timer >= interval then
        -- Create a linear curve from resting HR to max HR to control volume
        local rest_hr_volumne = .005
        local max_hr_volume = 1.0
        local volume = rest_hr_volumne + (max_hr_volume - rest_hr_volumne) * (hr - self.hr_rest_bpm) / (self.hr_max_bpm - self.hr_rest_bpm)
        RunnerPulmonary.heartbeat_sound:setVolume(clamp(volume, rest_hr_volumne, max_hr_volume))
        
        -- Play the heartbeat sound
        RunnerPulmonary.heartbeat_sound:play()
        self.heartbeat_timer = 0
    end
end

-- Plays the breathing sounds based on the current VO2, with the breathing rate and volume of the breathing sounds increasing as the VO2 increases. The breathing sounds are played at intervals corresponding to the current breathing rate, which is determined by the current VO2 as a fraction of VO2 max.
function RunnerPulmonary:playBreathing(dt)
    -- Linearly interoplate between the current VO2 as a fraction of VO2 max - min
    local frac_vo2 = clamp(
        (self.vo2_mlkgmin - self.vo2_rest_mlkgmin) /
        (self.vo2max_mlkgmin - self.vo2_rest_mlkgmin),
        0, 1
    )
    
    -- Determine which of the 11 breathing sounds to play based on the current VO2 fraction
    local sound_index = math.ceil(frac_vo2 * #RunnerPulmonary.breathing_sound_table)
    sound_index = clamp(sound_index, 1, #RunnerPulmonary.breathing_sound_table)
    inhale_sound = RunnerPulmonary.breathing_sound_table[sound_index].inhale
    exhale_sound = RunnerPulmonary.breathing_sound_table[sound_index].exhale
    
    -- Determine the breathing rate based on the current VO2 fraction (linearly interpolate between min and max breathing rate)
    local breathing_rate = self.breathing_rate_min_per_min + frac_vo2 * (self.breathing_rate_max_per_min - self.breathing_rate_min_per_min)
    local interval = 60 / breathing_rate
    
    -- Determine the volume of the breathing sounds based on the current VO2 fraction (linearly interpolate between 0.1 and 1.0)
    local rest_breathing_volume = 0.1
    local max_breathing_volume = 1.0
    local volume = rest_breathing_volume + (max_breathing_volume - rest_breathing_volume) * frac_vo2
    inhale_sound:setVolume(clamp(volume, rest_breathing_volume, max_breathing_volume))
    exhale_sound:setVolume(clamp(volume, rest_breathing_volume, max_breathing_volume))
    
    self.breathing_timer = self.breathing_timer + dt
    -- Play the inhale for half the interval, then the exhale for the other half
    if self.breathing_timer >= interval / 2 and self.breathing_timer < interval and not self.inhaling then
        inhale_sound:play()
        self.inhaling = true
    elseif self.breathing_timer >= interval then
        exhale_sound:play()
        self.breathing_timer = self.breathing_timer - interval
        self.inhaling = false
    end   
end

return RunnerPulmonary