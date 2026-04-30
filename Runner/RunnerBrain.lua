local RunnerBrain = {}
RunnerBrain.__index = RunnerBrain

local PID = require("utils/PID")
local MathUtils = require("utils/MathUtils")

function RunnerBrain.new(config)
    local self = setmetatable({}, RunnerBrain)

    config = config or {}
    
    self.strategy = "fixed_throttle" -- "fixed_throttle", "target_speed", later "max_hr", etc.
    self.initial_throttle = config.initial_throttle or 0.0
    self.throttle = self.initial_throttle

    self.goals = {
        fixed_throttle = nil,
        target_speed_mps = nil,
        max_hr_bpm = nil,
        
        target_throttle = nil,
    }

    self.controllers = {
        speed = {
            pid = PID.new({
                kp = config.speed_kp or 4,
                ki = config.speed_ki or 0,
                kd = config.speed_kd or 0,
            }),
            has_reached_target_speed = false,
            prev_error = nil,
        }
    }

    return self
end

function RunnerBrain:reset()
    self.throttle = self.initial_throttle

    self.controllers.speed.has_reached_target_speed = false
    self.controllers.speed.prev_error = nil
    self.controllers.speed.pid:reset()

    if self.strategy == "fixed_throttle" then
        self.throttle = MathUtils.clamp(self.goals.fixed_throttle or self.initial_throttle, -1, 1)
    end
end

function RunnerBrain:set_fixed_throttle(throttle)
    throttle = MathUtils.clamp(throttle, -1, 1)

    self.strategy = "fixed_throttle"
    self.goals.fixed_throttle = throttle
    self.throttle = throttle

    self.controllers.speed.has_reached_target_speed = false
    self.controllers.speed.prev_error = nil
    self.controllers.speed.pid:reset()
end

function RunnerBrain:set_target_speed_mps(speed_mps)
    self.strategy = "target_speed"
    self.goals.target_speed_mps = speed_mps
    self.controllers.speed.has_reached_target_speed = false
    self.controllers.speed.prev_error = nil
    self.controllers.speed.pid:reset()
end

function RunnerBrain:get_throttle()
    return self.throttle
end

function RunnerBrain:get_strategy()
    return self.strategy
end

function RunnerBrain:update(dt, sensors)
    if self.strategy == "fixed_throttle" then
        self.throttle = MathUtils.clamp(self.goals.fixed_throttle or self.throttle, -1, 1)
        return self.throttle
    elseif self.strategy == "target_speed" then
        return self:update_target_speed(dt, sensors)
    elseif self.strategy == "max_hr" then
        error("max_hr strategy not implemented yet")
    end

    error("Unknown RunnerBrain strategy: " .. tostring(self.strategy))
end

function RunnerBrain:update_target_speed(dt, sensors)
    local target_speed = self.goals.target_speed_mps
    local speed = sensors.speed_mps
    local error = target_speed - speed
    local controller = self.controllers.speed

    if not controller.has_reached_target_speed then
        local prev_error = controller.prev_error

        local crossed = false
        if prev_error ~= nil then
            crossed = (prev_error == 0)
                or (error == 0)
                or (prev_error > 0 and error < 0)
                or (prev_error < 0 and error > 0)
        end

        controller.prev_error = error

        if crossed or error == 0 then
            controller.has_reached_target_speed = true
            controller.pid:reset()
            controller.prev_error = error
            -- fall through to PID section below
        else
            controller.prev_error = error
            if error > 0 then
                self.throttle = 1.0
            else
                self.throttle = -1.0
            end
            return self.throttle
        end

        if error > 0 then
            self.throttle = 1.0
        elseif error < 0 then
            self.throttle = -1.0
        else
            controller.has_reached_target_speed = true
            controller.pid:reset()
        end

        return self.throttle
    end

    local throttle_base = self.goals.target_throttle
    local throttle_adjust = controller.pid:update(dt, error)
    self.throttle = MathUtils.clamp(throttle_base + throttle_adjust, -1, 1)
    controller.prev_error = error
    return self.throttle
end

return RunnerBrain