local PID = {}
PID.__index = PID

local function clamp(x, lo, hi)
    return math.max(lo, math.min(hi, x))
end

function PID.new(config)
    local self = setmetatable({}, PID)

    config = config or {}

    self.kp = config.kp or 0.0
    self.ki = config.ki or 0.0
    self.kd = config.kd or 0.0

    self.integral = 0.0
    self.prev_error = nil

    self.integral_min = config.integral_min
    self.integral_max = config.integral_max

    return self
end

function PID:reset()
    self.integral = 0.0
    self.prev_error = nil
end

function PID:update(dt, error)
    assert(type(dt) == "number", "PID:update(dt, error): dt must be a number")
    assert(type(error) == "number", "PID:update(dt, error): error must be a number")
    
    if dt <= 0 then
        return 0.0
    end

    self.integral = self.integral + error * dt

    if self.integral_min ~= nil and self.integral < self.integral_min then
        self.integral = self.integral_min
    end
    if self.integral_max ~= nil and self.integral > self.integral_max then
        self.integral = self.integral_max
    end

    local derivative = 0.0
    if self.prev_error ~= nil then
        derivative = (error - self.prev_error) / dt
    end

    self.prev_error = error

    return self.kp * error + self.ki * self.integral + self.kd * derivative
end

return PID